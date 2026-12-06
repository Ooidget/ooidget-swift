public import Foundation

/// How much larger or smaller the substitute faces are set, so that lines come out as wide as in the Mac's: fitted to the
/// advances macOS 27 gives some hundreds of an app's labels, SF Pro against Inter and SF Mono against JetBrains Mono (a
/// line is then half a point off at the median; shapes still differ). Applied also where a substitute is not installed and
/// the host's own face stands in, which it was not fitted to.
package enum _SubstituteFit {
    private static let sizes: [Double] = [10, 11, 12, 13, 15, 17, 22, 26]
    private static let proportional: [(weight: Double, scales: [Double])] = [
        (400, [1.0191, 1.0072, 0.9953, 0.9834, 0.9635, 0.9436, 0.9065, 0.9002]),
        (600, [1.0386, 1.0269, 1.0152, 1.0035, 0.9841, 0.9646, 0.9324, 0.9293]),
        (700, [1.0512, 1.0397, 1.0281, 1.0165, 0.9973, 0.978, 0.9485, 0.9471]),
    ]
    private static let monospaced = 1.0303

    /// The size a substitute is set at to stand for the Mac's face at `size` and `weight` (CSS: 100 to 900).
    package static func size(_ size: Double, weight: Double, mono: Bool) -> Double {
        guard !mono else { return size * monospaced }
        let byWeight = proportional.map { ($0.weight, between(size, Array(zip(sizes, $0.scales)))) }
        return size * between(weight, byWeight)
    }

    /// The value at `x` on the lines through `points` (in order of their x), level beyond the ends.
    private static func between(_ x: Double, _ points: [(Double, Double)]) -> Double {
        guard let after = points.firstIndex(where: { $0.0 >= x }) else { return points[points.count - 1].1 }
        guard after > 0 else { return points[0].1 }
        let (low, high) = (points[after - 1], points[after])
        return low.1 + (high.1 - low.1) * (x - low.0) / (high.0 - low.0)
    }
}

/// A typeface at a size: the Mac's system faces, whose metrics are the Mac's (SF Pro's, measured: tasks/mac/r6/fonts.json,
/// where they are linear in the size: ascender 0.9668, descender 0.2109, cap height 0.7046, x height 0.5264, and a line
/// is their sum rounded up to a whole point). What is drawn is a substitute, set at a fitted size (`_SubstituteFit`).
public final class NSFont: NSObject, _CATextFont, @unchecked Sendable {
    /// How heavy a face is: AppKit's scale from -1 to 1.
    public struct Weight: RawRepresentable, Hashable, Sendable {
        public let rawValue: CGFloat
        public init(rawValue: CGFloat) { self.rawValue = rawValue }
        public static let ultraLight = Weight(rawValue: -0.8)
        public static let thin = Weight(rawValue: -0.6)
        public static let light = Weight(rawValue: -0.4)
        public static let regular = Weight(rawValue: 0)
        public static let medium = Weight(rawValue: 0.23)
        public static let semibold = Weight(rawValue: 0.3)
        public static let bold = Weight(rawValue: 0.4)
        public static let heavy = Weight(rawValue: 0.56)
        public static let black = Weight(rawValue: 0.62)

        /// The CSS weight (100 to 900) the host's faces are asked for.
        var css: Int {
            let known: [(CGFloat, Int)] = [
                (-0.8, 100), (-0.6, 200), (-0.4, 300), (0, 400), (0.23, 500), (0.3, 600), (0.4, 700), (0.56, 800),
                (0.62, 900),
            ]
            return known.min { abs($0.0 - rawValue) < abs($1.0 - rawValue) }!.1
        }
    }

    public let pointSize: CGFloat
    public let weight: Weight
    public let isMonospaced: Bool
    public let isMonospacedDigits: Bool

    private init(size: CGFloat, weight: Weight, monospaced: Bool, digits: Bool = false) {
        pointSize = size
        self.weight = weight
        isMonospaced = monospaced
        isMonospacedDigits = digits
        super.init()
    }

    public static var systemFontSize: CGFloat { 13 }
    public static var smallSystemFontSize: CGFloat { 11 }
    public static var labelFontSize: CGFloat { 10 }

    public static func systemFontSize(for controlSize: NSControl.ControlSize) -> CGFloat {
        switch controlSize {
        case .regular: 13
        case .small: 11
        case .mini: 9
        case .large: 15
        }
    }

    public class func systemFont(ofSize size: CGFloat) -> NSFont {
        NSFont(size: size, weight: .regular, monospaced: false)
    }
    public class func systemFont(ofSize size: CGFloat, weight: Weight) -> NSFont {
        NSFont(size: size, weight: weight, monospaced: false)
    }
    public class func boldSystemFont(ofSize size: CGFloat) -> NSFont {
        NSFont(size: size, weight: .bold, monospaced: false)
    }
    public class func monospacedSystemFont(ofSize size: CGFloat, weight: Weight) -> NSFont {
        NSFont(size: size, weight: weight, monospaced: true)
    }
    public class func monospacedDigitSystemFont(ofSize size: CGFloat, weight: Weight) -> NSFont {
        NSFont(size: size, weight: weight, monospaced: false, digits: true)
    }
    public class func labelFont(ofSize size: CGFloat) -> NSFont { systemFont(ofSize: size) }
    public class func menuFont(ofSize size: CGFloat) -> NSFont { systemFont(ofSize: size) }
    public class func messageFont(ofSize size: CGFloat) -> NSFont { systemFont(ofSize: size) }
    public class func userFont(ofSize size: CGFloat) -> NSFont { systemFont(ofSize: size) }
    public class func userFixedPitchFont(ofSize size: CGFloat) -> NSFont {
        monospacedSystemFont(ofSize: size, weight: .regular)
    }

    // Metrics (SF Pro's; SF Mono's differ a little and are not told apart).
    public var ascender: CGFloat { pointSize * 0.9668 }
    public var descender: CGFloat { -pointSize * 0.2109 }
    public var leading: CGFloat { 0 }
    public var capHeight: CGFloat { pointSize * 0.7046 }
    public var xHeight: CGFloat { pointSize * 0.5264 }
    public var italicAngle: CGFloat { 0 }
    /// What a line of this face takes: ascender and descender, to a whole point.
    public var defaultLineHeight: CGFloat { (ascender - descender + leading).rounded(.up) }
    public var fontName: String { isMonospaced ? "SFMono-Regular" : ".SFNS-Regular" }
    public var familyName: String? { isMonospaced ? "SF Mono" : ".AppleSystemUIFont" }
    public var displayName: String? { familyName }

    public func withSize(_ size: CGFloat) -> NSFont {
        NSFont(size: size, weight: weight, monospaced: isMonospaced, digits: isMonospacedDigits)
    }

    // What the text layer draws it with.
    public var _family: String { isMonospaced ? "ooidget-adapter-mono" : "" }
    public var _weight: Int { weight.css }
    public var _italic: Bool { false }
    public func _drawnSize(_ size: CGFloat) -> Double {
        _SubstituteFit.size(Double(size), weight: Double(weight.css), mono: isMonospaced)
    }

    public static func == (a: NSFont, b: NSFont) -> Bool {
        a.pointSize == b.pointSize && a.weight == b.weight && a.isMonospaced == b.isMonospaced
            && a.isMonospacedDigits == b.isMonospacedDigits
    }
    public override func isEqual(_ object: Any?) -> Bool { (object as? NSFont).map { $0 == self } ?? false }
    public override var hash: Int {
        var hasher = Hasher()
        hasher.combine(pointSize)
        hasher.combine(weight)
        hasher.combine(isMonospaced)
        return hasher.finalize()
    }
}

extension NSControl {
    public enum ControlSize: UInt, Sendable {
        case regular = 0
        case small = 1
        case mini = 2
        case large = 3
    }
}

// MARK: Attributes

extension NSAttributedString.Key {
    public static let font = NSAttributedString.Key("NSFont")
    public static let foregroundColor = NSAttributedString.Key("NSColor")
    public static let backgroundColor = NSAttributedString.Key("NSBackgroundColor")
    public static let paragraphStyle = NSAttributedString.Key("NSParagraphStyle")
    public static let kern = NSAttributedString.Key("NSKern")
    public static let underlineStyle = NSAttributedString.Key("NSUnderline")
    public static let strikethroughStyle = NSAttributedString.Key("NSStrikethrough")
    public static let baselineOffset = NSAttributedString.Key("NSBaselineOffset")
    public static let link = NSAttributedString.Key("NSLink")
    public static let shadow = NSAttributedString.Key("NSShadow")
}

/// How a paragraph's lines are broken and aligned.
@MainActor open class NSParagraphStyle: NSObject {
    public enum LineBreakMode: Int, Sendable {
        case byWordWrapping = 0
        case byCharWrapping, byClipping, byTruncatingHead, byTruncatingTail, byTruncatingMiddle
    }
    open var alignment = NSTextAlignment.natural
    open var lineBreakMode = LineBreakMode.byWordWrapping
    open var lineSpacing: CGFloat = 0
    open var paragraphSpacing: CGFloat = 0
    open var minimumLineHeight: CGFloat = 0
    open var maximumLineHeight: CGFloat = 0
    open var lineHeightMultiple: CGFloat = 0
    open var firstLineHeadIndent: CGFloat = 0
    open var headIndent: CGFloat = 0
    open var tailIndent: CGFloat = 0
    public static var `default`: NSParagraphStyle { NSParagraphStyle() }
}

@MainActor open class NSMutableParagraphStyle: NSParagraphStyle {}

public enum NSTextAlignment: Int, Sendable {
    case left = 0
    case right, center, justified, natural
}

extension NSString {
    /// The box the text takes in one line (or as its attributes ask), in the font it names: measured as the host sets text.
    @MainActor public func size(withAttributes attributes: [NSAttributedString.Key: Any]? = nil) -> CGSize {
        (self as String)._measured(attributes)
    }
}

extension String {
    @MainActor public func size(withAttributes attributes: [NSAttributedString.Key: Any]? = nil) -> CGSize {
        _measured(attributes)
    }

    @MainActor fileprivate func _measured(_ attributes: [NSAttributedString.Key: Any]?) -> CGSize {
        let font = (attributes?[.font] as? NSFont) ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        var widest: CGFloat = 0
        for line in components(separatedBy: "\n") {
            let width =
                _CGText.width(
                    line, family: font._family, size: font._drawnSize(font.pointSize), weight: font._weight,
                    italic: false)
                ?? Double(line.count) * Double(font.pointSize) * 0.55
            widest = max(widest, CGFloat(width))
        }
        let lines = components(separatedBy: "\n").count
        return CGSize(width: widest, height: font.defaultLineHeight * CGFloat(lines))
    }
}

extension NSAttributedString {
    /// The box the text takes, in the font of its first run (as one line per paragraph).
    @MainActor public func size() -> CGSize {
        let font = length > 0 ? attributes(at: 0, effectiveRange: nil)[.font] as? NSFont : nil
        return string._measured(font.map { [.font: $0] })
    }
}
