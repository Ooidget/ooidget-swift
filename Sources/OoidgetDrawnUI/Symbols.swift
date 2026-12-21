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
    /// The box of the stroked shapes' centrelines and the box of the filled shapes, on the drawing's grid (stroke not
    /// counted: its width depends on the size). With `inks`, the drawing is scaled to the real symbol's ink.
    public var strokedBox: CGRect?
    public var filledBox: CGRect?
    /// What the real symbol's ink is at each point size it was measured at, by size.
    public var inks: [SymbolInk]
    public init(
        side: Double, stroked: String = "", filled: String = "", lineWidth: Double, sizes: [Double: CGSize] = [:],
        strokedBox: CGRect? = nil, filledBox: CGRect? = nil, inks: [SymbolInk] = []
    ) {
        self.side = side
        self.stroked = stroked
        self.filled = filled
        self.lineWidth = lineWidth
        self.sizes = sizes
        self.strokedBox = strokedBox
        self.filledBox = filledBox
        self.inks = inks.filter { $0.box.width > 0 && $0.box.height > 0 && $0.size > 0 }.sorted { $0.size < $1.size }
    }
}

/// Where a measured symbol's ink was at a point size: the image's size, the ink's box from the image's top left, and
/// the alignment rect's x and width in the image (SwiftUI lays a symbol out by it, so an image wider than it overhangs).
public struct SymbolInk: Sendable {
    public var size: Double
    public var image: CGSize
    public var box: CGRect
    public var alignX: Double
    public var alignWidth: Double
    public init(size: Double, image: CGSize, box: CGRect, alignX: Double = 0, alignWidth: Double = 0) {
        self.size = size
        self.image = image
        self.box = box
        self.alignX = alignX
        self.alignWidth = alignWidth > 0 ? alignWidth : image.width
    }
}

/// Where a drawing goes in a box: `scale` is points to a unit of the grid; the grid's origin lands at the box's center
/// plus `shift` (points, y downward) minus `origin` (points). `line` is the width of its strokes in points.
struct SymbolPlacement {
    var scale: Double
    var origin: CGPoint
    var shift: CGPoint
    var line: Double

    /// A point of the grid in a box's coordinates; `down` is whether y goes down there.
    func point(_ x: Double, _ y: Double, in box: CGRect, down: Bool = true) -> CGPoint {
        CGPoint(
            x: Double(box.midX) + Double(shift.x) + x * scale - Double(origin.x),
            y: Double(box.midY) + (down ? 1 : -1) * (Double(shift.y) + y * scale - Double(origin.y)))
    }
}

/// The stroke of a regular symbol, measured on the Mac: 1.1 points at 12 and 13 points, 3.2 at 36: 0.09 of the size.
private let regularStroke = 0.09

extension SymbolDrawing {
    /// The real symbol's measure nearest to a size, by `key` (what each is compared by), and the factor from it.
    private func nearest(_ size: Double, key: (SymbolInk) -> Double) -> (SymbolInk, Double)? {
        var found: (SymbolInk, Double)?
        for row in inks {
            let own = key(row)
            guard own > 0 else { continue }
            if found == nil || abs(own - size) < abs(key(found!.0) - size) { found = (row, size / own) }
        }
        return found
    }

    /// The drawing's ink at a scale, in points from the grid's origin: the stroked shapes' centrelines grown by half
    /// the line, and the filled shapes as they are.
    private func inkBox(at scale: Double, line: Double) -> (min: CGPoint, max: CGPoint)? {
        var box: (min: CGPoint, max: CGPoint)?
        func add(_ low: CGPoint, _ high: CGPoint) {
            box =
                box.map {
                    (
                        CGPoint(x: min($0.min.x, low.x), y: min($0.min.y, low.y)),
                        CGPoint(x: max($0.max.x, high.x), y: max($0.max.y, high.y))
                    )
                }
                ?? (low, high)
        }
        if let b = strokedBox {
            add(
                CGPoint(x: b.minX * scale - line / 2, y: b.minY * scale - line / 2),
                CGPoint(x: b.maxX * scale + line / 2, y: b.maxY * scale + line / 2))
        }
        if let b = filledBox {
            add(CGPoint(x: b.minX * scale, y: b.minY * scale), CGPoint(x: b.maxX * scale, y: b.maxY * scale))
        }
        return box
    }

    /// The drawing made the size of the measured ink, and put where that was, so that a stand-in's ink is as big as the
    /// real symbol's (Lucide's grid keeps a margin that SF's images do not). The measure is scaled by `k`. The stroke is
    /// a regular symbol's, and the scale is the one that gives the same ink area as the measure, stroke included (each
    /// direction as much as it is on average: the stand-in is not the real shape, and an exact fit in one direction
    /// would be off in the other). With `alignment`, the ink's x is given from the alignment rect (SwiftUI lays out a
    /// symbol by it); without, from the image. Without a measure, the grid fills `side`.
    private func placement(_ measure: (SymbolInk, Double)?, side: Double, alignment: Bool) -> SymbolPlacement {
        guard strokedBox != nil || filledBox != nil, let (near, k) = measure else {
            let scale = side / self.side
            return SymbolPlacement(
                scale: scale, origin: CGPoint(x: side / 2, y: side / 2), shift: .zero, line: lineWidth * scale)
        }
        let line = lineWidth / 2 * regularStroke * near.size * k
        let want = (near.box.width * near.box.height * k * k).squareRoot()
        func area(_ scale: Double) -> Double {
            guard let b = inkBox(at: scale, line: line) else { return 0 }
            return ((b.max.x - b.min.x) * (b.max.y - b.min.y)).squareRoot()
        }
        var (low, high) = (0.0, 1000.0)
        for _ in 0..<60 {
            let middle = (low + high) / 2
            if area(middle) < want { low = middle } else { high = middle }
        }
        let scale = (low + high) / 2
        let b = inkBox(at: scale, line: line)!
        let inImage = alignment ? near.alignX + near.alignWidth / 2 : near.image.width / 2
        return SymbolPlacement(
            scale: scale, origin: CGPoint(x: (b.min.x + b.max.x) / 2, y: (b.min.y + b.max.y) / 2),
            shift: CGPoint(x: (near.box.midX - inImage) * k, y: (near.box.midY - near.image.height / 2) * k), line: line
        )
    }

    /// For a square a SwiftUI symbol is drawn in (a line of text's height, 1.2 times the point size, rounded, centered
    /// in the room the symbol takes): the measured size whose square is nearest it, scaled by their ratio.
    func placement(inSquare rect: CGRect) -> SymbolPlacement {
        let side = Double(min(rect.width, rect.height))
        return placement(nearest(side) { ($0.size * 1.2).rounded() }, side: side, alignment: true)
    }

    /// For an image (AppKit's symbol image): the measured size whose image is the height nearest.
    func placement(inImage rect: CGRect) -> SymbolPlacement {
        placement(
            nearest(Double(rect.height)) { $0.image.height }, side: Double(min(rect.width, rect.height)),
            alignment: false)
    }
}

/// SF Symbols may not be shipped, so names are drawn with stand-ins: the app's own (`provider`), else a few strokes of
/// ours. A name with none is a crossed box, and is listed in the scene's `missingSymbols`.
@MainActor public enum Symbols {
    public static var provider: (String) -> SymbolDrawing? = { bundled[$0] }

    /// Stand-ins an app ships beside its program or as its resource (`ShippedFiles`), or names in `OOIDGET_SYMBOLS`:
    /// `ooidget-symbols.json`, a JSON object from symbol name to
    /// `{"side": 24, "width": 2, "stroked": "<path data>", "filled": "<path data>"}`, and, where the symbol was
    /// measured, `"sizes": [[<point size>, <width>, <height>], ...]` (`SymbolDrawing.sizes`) and the ink's
    /// `"strokedBox"`, `"filledBox"` and `"inks"` (`SymbolDrawing`'s boxes and `inks`).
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
        return all.compactMapValues { (entry: [String: Any]) -> SymbolDrawing? in
            guard let side = (entry["side"] as? NSNumber)?.doubleValue, side > 0 else { return nil }
            var sizes: [Double: CGSize] = [:]
            for row in entry["sizes"] as? [[Any]] ?? [] {
                let numbers = row.compactMap { ($0 as? NSNumber)?.doubleValue }
                guard numbers.count == 3, numbers[0] > 0 else { continue }
                sizes[numbers[0]] = CGSize(width: numbers[1], height: numbers[2])
            }
            // "strokedBox" and "filledBox": [x0, y0, x1, y1] on the drawing's grid; "inks": [[point size, image
            // width, image height, ink x, y, width, height, alignment x, width], ...] of the real symbol.
            func box(_ key: String) -> CGRect? {
                let n = (entry[key] as? [Any])?.compactMap { ($0 as? NSNumber)?.doubleValue } ?? []
                return n.count == 4 ? CGRect(x: n[0], y: n[1], width: n[2] - n[0], height: n[3] - n[1]) : nil
            }
            var measured: [SymbolInk] = []
            for row in entry["inks"] as? [[Any]] ?? [] {
                let n = row.compactMap { ($0 as? NSNumber)?.doubleValue }
                guard n.count == 9 else { continue }
                measured.append(
                    SymbolInk(
                        size: n[0], image: CGSize(width: n[1], height: n[2]),
                        box: CGRect(x: n[3], y: n[4], width: n[5], height: n[6]), alignX: n[7], alignWidth: n[8]))
            }
            return SymbolDrawing(
                side: side, stroked: entry["stroked"] as? String ?? "", filled: entry["filled"] as? String ?? "",
                lineWidth: (entry["width"] as? NSNumber)?.doubleValue ?? 1, sizes: sizes,
                strokedBox: box("strokedBox"), filledBox: box("filledBox"), inks: measured)
        }
    }

    private static let circle = "M8 1.5A6.5 6.5 0 1 0 8 14.5A6.5 6.5 0 1 0 8 1.5"
    private static let own: [String: String] = [
        "magnifyingglass": "M7 2.5A4.5 4.5 0 1 0 7 11.5A4.5 4.5 0 1 0 7 2.5M10.3 10.3L14 14",
        "checkmark": "M2.5 8.5L6.5 12.5L13.5 4",
        "xmark": "M3.5 3.5L12.5 12.5M12.5 3.5L3.5 12.5",
        "plus": "M8 2.5V13.5M2.5 8H13.5",
        "chevron.left": "M10.5 2.5L5 8L10.5 13.5",
        "chevron.right": "M5.5 2.5L11 8L5.5 13.5",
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
        let placed = drawing.placement(inImage: rect)
        // (the stand-in's y goes down: turned over where the context's goes up)
        let down = context._yGoesDown
        func path(_ data: String) -> CGPath {
            let made = CGMutablePath()
            func at(_ x: Double, _ y: Double) -> CGPoint { placed.point(x, y, in: rect, down: down) }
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
            context.setLineWidth(placed.line)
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
    mutating func symbol(_ name: String, _ rect: CGRect, _ color: _RGBA) { symbol(name, rect, .solid(color)) }
    mutating func symbol(_ name: String, _ rect: CGRect, _ paint: Painter.Paint) {
        let reach = painter.castReach
        guard visible.insetBy(dx: -reach, dy: -reach).intersects(rect) else { return }
        let drawing = Symbols.drawing(name) ?? SymbolDrawing(side: 16, stroked: Symbols.missing, lineWidth: 1)
        if Symbols.drawing(name) == nil { missingSymbols.append(name) }
        let placed = drawing.placement(inSquare: rect)
        let scale = placed.scale
        let origin = placed.point(0, 0, in: rect)
        func place(_ data: String) -> ListPath { SVGPath.parse(data, scale: scale, origin: origin) }
        painter.beginItem(apart: drawing.filled.isEmpty || drawing.stroked.isEmpty)
        defer { painter.endItem() }
        if !drawing.filled.isEmpty { painter.fill(place(drawing.filled), paint) }
        if !drawing.stroked.isEmpty { painter.stroke(place(drawing.stroked), paint, width: placed.line) }
    }
}

extension Symbols {
    nonisolated public protocol SymbolEffect {}
    nonisolated public protocol TransitionSymbolEffect {}
    nonisolated public protocol ContentTransitionSymbolEffect {}
    nonisolated public protocol IndefiniteSymbolEffect {}
    nonisolated public protocol DiscreteSymbolEffect {}
    nonisolated public struct SymbolEffectOptions: Sendable {
        public init() {}
        public static let `default` = SymbolEffectOptions()
        public static let nonRepeating = SymbolEffectOptions()
        public static func `repeat`(_ count: Int) -> SymbolEffectOptions { SymbolEffectOptions() }
        public static var repeating: SymbolEffectOptions { SymbolEffectOptions() }
        public func speed(_ speed: Double) -> SymbolEffectOptions { self }
    }
    public struct WiggleSymbolEffect: Symbols.SymbolEffect, Symbols.TransitionSymbolEffect,
        Symbols.ContentTransitionSymbolEffect, Symbols.IndefiniteSymbolEffect, Symbols.DiscreteSymbolEffect
    {
        public init() {}
        public func custom(angle: Angle) -> WiggleSymbolEffect { self }
    }
}
extension SymbolEffect: Symbols.SymbolEffect, Symbols.TransitionSymbolEffect, Symbols.ContentTransitionSymbolEffect,
    Symbols.IndefiniteSymbolEffect, Symbols.DiscreteSymbolEffect
{}
extension Symbols.SymbolEffect where Self == SymbolEffect {
    public static var variableColor: SymbolEffect { SymbolEffect() }
    public static var pulse: SymbolEffect { SymbolEffect() }
    public static var bounce: SymbolEffect { SymbolEffect() }
    public static var scale: SymbolEffect { SymbolEffect() }
    public static var appear: SymbolEffect { SymbolEffect() }
    public static var disappear: SymbolEffect { SymbolEffect() }
    public static var rotate: SymbolEffect { SymbolEffect() }
    public static var wiggle: SymbolEffect { SymbolEffect() }
    public static var breathe: SymbolEffect { SymbolEffect() }
}
public typealias WiggleSymbolEffect = Symbols.WiggleSymbolEffect
public typealias SymbolEffectOptions = Symbols.SymbolEffectOptions
