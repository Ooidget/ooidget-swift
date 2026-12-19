public import Foundation
package import OoidgetCoreGraphics

/// A face a text layer can be given in `font` (AppKit's `NSFont` is one): what it is drawn in, at a point size.
public protocol _CATextFont {
    /// The family the host draws it with ("" for the application's own).
    var _family: String { get }
    var _weight: Int { get }
    var _italic: Bool { get }
    /// The size the substitute face is drawn at for this point size.
    func _drawnSize(_ pointSize: CGFloat) -> Double
    /// How wide a Mac sets a line at this point size, where that is known: the substitute is then fitted to it.
    func _macWidth(_ text: String, _ pointSize: CGFloat) -> Double?
    /// Whether its digits are of one width.
    var _tabular: Bool { get }
}

extension _CATextFont {
    public func _macWidth(_ text: String, _ pointSize: CGFloat) -> Double? { nil }
    public var _tabular: Bool { false }

    private func natural(_ text: String, _ pointSize: CGFloat) -> Double? {
        _CGText.width(text, family: _family, size: _drawnSize(pointSize), weight: _weight, italic: _italic)
    }

    /// A line's width: the Mac's, or the host's in the substitute face.
    package func _width(_ text: String, _ pointSize: CGFloat) -> Double? {
        _macWidth(text, pointSize) ?? natural(text, pointSize)
    }

    /// Where the letter after `start` stands in a line as it is drawn.
    package func _offset(after start: String, in line: String, _ pointSize: CGFloat) -> Double? {
        guard let width = _width(line, pointSize) else { return nil }
        return _SystemFace.offset(after: start, in: line, width: width, tabular: _tabular) { natural($0, pointSize) }
            ?? _width(start, pointSize)
    }
}

extension CGContext {
    /// A line of text from a point on its baseline, as wide as `_width` says.
    package func drawText(
        _ text: String, at point: CGPoint, font: any _CATextFont, pointSize: CGFloat, _ color: _RGBA
    ) {
        let width = font._macWidth(text, pointSize)
        drawText(
            text, at: point,
            size: font._drawnSize(pointSize),
            weight: font._weight, family: font._family, italic: font._italic,
            fitted: width.map { ($0, font._tabular) }, color)
    }
}

public struct CATextLayerAlignmentMode: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let natural = Self(rawValue: "natural")
    public static let left = Self(rawValue: "left")
    public static let right = Self(rawValue: "right")
    public static let center = Self(rawValue: "center")
    public static let justified = Self(rawValue: "justified")
}

public struct CATextLayerTruncationMode: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let none = Self(rawValue: "none")
    public static let start = Self(rawValue: "start")
    public static let middle = Self(rawValue: "middle")
    public static let end = Self(rawValue: "end")
}

/// Words in the layer's bounds, from its top, upright whichever way its space goes. Lines are measured and drawn by
/// the host (`_CGText`); attributes of an attributed string are not followed (its text is drawn in `font`).
/// Not as Core Animation: justified text is drawn as natural.
open class CATextLayer: CALayer {
    public override init() { super.init() }
    public override init(layer: Any) {
        super.init(layer: layer)
        guard let other = layer as? CATextLayer else { return }
        (string, font, fontSize, foregroundColor, isWrapped, truncationMode, alignmentMode) =
            (
                other.string, other.font, other.fontSize, other.foregroundColor, other.isWrapped, other.truncationMode,
                other.alignmentMode
            )
    }

    /// A `String` or an `NSAttributedString`.
    open var string: Any? { didSet { changed() } }
    /// A `_CATextFont` (an `NSFont`), or a family's name; else the application's face.
    open var font: Any? { didSet { changed() } }
    open var fontSize: CGFloat = 36 { didSet { changed() } }
    open var foregroundColor: CGColor? = CGColor(gray: 1, alpha: 1) { didSet { changed() } }
    open var isWrapped = false { didSet { changed() } }
    open var truncationMode = CATextLayerTruncationMode.none { didSet { changed() } }
    open var alignmentMode = CATextLayerAlignmentMode.natural { didSet { changed() } }
    open var allowsFontSubpixelQuantization = false

    private var text: String {
        if let string = string as? String { return string }
        if let attributed = string as? NSAttributedString { return attributed.string }
        return ""
    }

    private var face: (family: String, size: Double, weight: Int, italic: Bool) {
        if let font = font as? _CATextFont {
            return (font._family, font._drawnSize(fontSize), font._weight, font._italic)
        }
        return (font as? String ?? "", Double(fontSize), 400, false)
    }

    private func width(_ words: String) -> Double {
        let face = face
        if let font = font as? _CATextFont {
            return font._width(words, fontSize) ?? Double(words.count) * face.size * 0.55
        }
        return _CGText.width(words, family: face.family, size: face.size, weight: face.weight, italic: face.italic)
            ?? Double(words.count) * face.size * 0.55
    }

    /// The lines drawn: broken at spaces to the bounds when wrapped, cut with "…" as `truncationMode` says when not.
    package func lines() -> [String] {
        // (a box made to a line's width by other sums may be short of it by a rounding)
        let room = Double(bounds.width) + 0.01
        var lines: [String] = []
        for paragraph in text.components(separatedBy: "\n") {
            guard isWrapped else {
                lines.append(paragraph)
                continue
            }
            var line = ""
            for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
                let longer = line.isEmpty ? String(word) : line + " " + word
                if !line.isEmpty && width(longer) > room {
                    lines.append(line)
                    line = String(word)
                } else {
                    line = longer
                }
            }
            lines.append(line)
        }
        guard !isWrapped, truncationMode != .none else { return lines }
        return lines.map { truncated($0, room: room) }
    }

    private func truncated(_ line: String, room: Double) -> String {
        guard width(line) > room else { return line }
        let characters = Array(line)
        // (as on the Mac, the white space beside the ellipsis is dropped: "one two…", not "one two …")
        func trimmedEnd(_ s: String) -> String { String(s.reversed().drop { $0 == " " }.reversed()) }
        func trimmedStart(_ s: String) -> String { String(s.drop { $0 == " " }) }
        func cut(_ keep: Int) -> String {
            switch truncationMode {
            case .start: "…" + trimmedStart(String(characters.suffix(keep)))
            case .middle:
                trimmedEnd(String(characters.prefix((keep + 1) / 2))) + "…"
                    + trimmedStart(String(characters.suffix(keep / 2)))
            default: trimmedEnd(String(characters.prefix(keep))) + "…"
            }
        }
        // (the most characters kept that fit: found by halves, each a measure of the host's)
        var (low, high) = (0, characters.count - 1)
        while low < high {
            let middle = (low + high + 1) / 2
            if width(cut(middle)) <= room { low = middle } else { high = middle - 1 }
        }
        return low == 0 && width(cut(0)) > room ? "…" : cut(low)
    }

    open override func _drawContent(in ctx: CGContext) {
        guard let color = foregroundColor, color.alpha > 0, !text.isEmpty else { return }
        let face = face
        let line =
            _CGText.line(family: face.family, size: face.size, weight: face.weight, italic: face.italic)
            ?? (face.size * 0.95, face.size * 1.2)
        // (from the top of the bounds as shown: maxY where y goes up on the screen, and lines go down from there)
        let up = !ctx._yGoesDown
        var top = up ? Double(bounds.maxY) : Double(bounds.minY)
        for words in lines() {
            let measured = width(words)
            let x: Double
            switch alignmentMode {
            case .right: x = Double(bounds.maxX) - measured
            case .center: x = Double(bounds.midX) - measured / 2
            default: x = Double(bounds.minX)
            }
            let baseline = up ? top - line.baseline : top + line.baseline
            let start = CGPoint(x: x, y: baseline)
            if let font = font as? _CATextFont {
                ctx.drawText(words, at: start, font: font, pointSize: fontSize, color._rgba)
            } else {
                ctx.drawText(
                    words, at: start, size: face.size, weight: face.weight, family: face.family, italic: face.italic,
                    color._rgba)
            }
            top = up ? top - line.height : top + line.height
        }
    }
}
