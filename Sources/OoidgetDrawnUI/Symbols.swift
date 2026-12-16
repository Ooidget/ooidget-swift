public import Foundation
import OoidgetAppKit

/// One drawing for a symbol's name: path data (SVG's M, L, H, V, C, A, Z) on a square `side` units wide, stroked
/// `lineWidth` units wide, `filled` parts filled whole.
public struct SymbolDrawing: Sendable {
    public var side: Double
    public var stroked: String
    public var filled: String
    public var lineWidth: Double
    /// The room the symbol takes in a layout at each point size it was measured at (where it was: the real symbol,
    /// on a Mac); at another size, the nearest of them scaled; with none, a square.
    public var sizes: [Double: CGSize]
    public init(
        side: Double, stroked: String = "", filled: String = "", lineWidth: Double, sizes: [Double: CGSize] = [:]
    ) {
        self.side = side
        self.stroked = stroked
        self.filled = filled
        self.lineWidth = lineWidth
        self.sizes = sizes
    }
}

/// SF Symbols may not be shipped, so names are drawn with stand-ins: the app's own (`provider`), else a few strokes of
/// ours. A name with none is a crossed box, and is listed in the scene's `missingSymbols`.
@MainActor public enum Symbols {
    public static var provider: (String) -> SymbolDrawing? = { bundled[$0] }

    /// Stand-ins an app ships beside its program or as its resource (`ShippedFiles`), or names in `OOIDGET_SYMBOLS`:
    /// `ooidget-symbols.json`, a JSON object from symbol name to
    /// `{"side": 24, "width": 2, "stroked": "<path data>", "filled": "<path data>"}`, and, where the symbol was
    /// measured, `"sizes": [[<point size>, <width>, <height>], ...]` (`SymbolDrawing.sizes`).
    private static let bundled: [String: SymbolDrawing] = {
        let named = ProcessInfo.processInfo.environment["OOIDGET_SYMBOLS"]
        let beside = Bundle.main.executableURL?.deletingLastPathComponent()
            .appendingPathComponent("ooidget-symbols.json").path
        let placed = beside.flatMap { FileManager.default.fileExists(atPath: $0) ? $0 : nil }
        guard let path = named ?? placed ?? ShippedFiles.url(of: "ooidget-symbols.json")?.path,
            let data = FileManager.default.contents(atPath: path)
        else { return [:] }
        guard let table = table(data) else {
            _Desktop._report("\(path) is not a table of symbols")
            return [:]
        }
        return table
    }()

    /// The drawings of a table as `bundled` describes it; nil for data that is no table.
    static func table(_ data: Data) -> [String: SymbolDrawing]? {
        guard let all = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]] else { return nil }
        return all.compactMapValues { entry in
            guard let side = (entry["side"] as? NSNumber)?.doubleValue, side > 0 else { return nil }
            var sizes: [Double: CGSize] = [:]
            for row in entry["sizes"] as? [[Any]] ?? [] {
                let numbers = row.compactMap { ($0 as? NSNumber)?.doubleValue }
                guard numbers.count == 3, numbers[0] > 0 else { continue }
                sizes[numbers[0]] = CGSize(width: numbers[1], height: numbers[2])
            }
            return SymbolDrawing(
                side: side, stroked: entry["stroked"] as? String ?? "", filled: entry["filled"] as? String ?? "",
                lineWidth: (entry["width"] as? NSNumber)?.doubleValue ?? 1, sizes: sizes)
        }
    }

    private static let circle = "M8 1.5A6.5 6.5 0 1 0 8 14.5A6.5 6.5 0 1 0 8 1.5"
    private static let own: [String: String] = [
        "magnifyingglass": "M7 2.5A4.5 4.5 0 1 0 7 11.5A4.5 4.5 0 1 0 7 2.5M10.3 10.3L14 14",
        "checkmark": "M2.5 8.5L6.5 12.5L13.5 4",
        // (an alert shows the app's icon: a window with a mark)
        "app.badge": "M3 3H13V13H3ZM3 6H13",
        "xmark.circle.fill": circle + "M5.5 5.5L10.5 10.5M10.5 5.5L5.5 10.5",
        "checkmark.circle": circle + "M5 8.2L7 10.2L11 6",
        "exclamationmark.triangle": "M8 2L15 14H1ZM8 6.5V10M8 11.8V12.2",
    ]
    static let missing = "M2.5 2.5H13.5V13.5H2.5ZM2.5 2.5L13.5 13.5M13.5 2.5L2.5 13.5"

    /// AppKit's symbol images (`NSImage(systemSymbolName:)`) drawn with the same stand-ins as SwiftUI's.
    static func install() {
        _Desktop.symbol = { name in
            guard let drawing = drawing(name) else { return nil }
            return { context, rect, color in draw(drawing, in: context, rect, color) }
        }
    }

    private static func draw(_ drawing: SymbolDrawing, in context: CGContext, _ rect: CGRect, _ color: CGColor) {
        let scale = Double(min(rect.width, rect.height)) / drawing.side
        // (the stand-in's y goes down: turned over where the context's goes up)
        let down = context._yGoesDown
        let left = Double(rect.midX) - drawing.side * scale / 2
        let top = Double(rect.midY) + (down ? -1 : 1) * drawing.side * scale / 2
        func path(_ data: String) -> CGPath {
            let made = CGMutablePath()
            func at(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: left + x * scale, y: top + (down ? 1 : -1) * y * scale)
            }
            for verb in SVGPath.parse(data, scale: 1, origin: .zero).verbs {
                switch verb {
                case .move(let x, let y): made.move(to: at(x, y))
                case .line(let x, let y): made.addLine(to: at(x, y))
                case .cubic(let ax, let ay, let bx, let by, let x, let y):
                    made.addCurve(to: at(x, y), control1: at(ax, ay), control2: at(bx, by))
                case .close: made.closeSubpath()
                }
            }
            return made
        }
        if !drawing.filled.isEmpty {
            context.setFillColor(color)
            context.addPath(path(drawing.filled))
            context.fillPath()
        }
        if !drawing.stroked.isEmpty {
            context.setStrokeColor(color)
            context.setLineWidth(drawing.lineWidth * scale)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.setLineDash(phase: 0, lengths: [])
            context.addPath(path(drawing.stroked))
            context.strokePath()
        }
    }

    static func drawing(_ name: String) -> SymbolDrawing? {
        provider(name) ?? own[name].map { SymbolDrawing(side: 16, stroked: $0, lineWidth: 1.3) }
    }
}

extension PaintCanvas {
    mutating func symbol(_ name: String, _ rect: CGRect, _ color: _RGBA) {
        guard visible.intersects(rect) else { return }
        let drawing = Symbols.drawing(name) ?? SymbolDrawing(side: 16, stroked: Symbols.missing, lineWidth: 1)
        if Symbols.drawing(name) == nil { missingSymbols.append(name) }
        let scale = Double(min(rect.width, rect.height)) / drawing.side
        let origin = CGPoint(
            x: Double(rect.midX) - drawing.side * scale / 2, y: Double(rect.midY) - drawing.side * scale / 2)
        func place(_ data: String) -> ListPath { SVGPath.parse(data, scale: scale, origin: origin) }
        if !drawing.filled.isEmpty { painter.fill(place(drawing.filled), color) }
        if !drawing.stroked.isEmpty { painter.stroke(place(drawing.stroked), color, width: drawing.lineWidth * scale) }
    }
}
