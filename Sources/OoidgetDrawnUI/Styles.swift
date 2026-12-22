import CoreText
public import Foundation
public import OoidgetAppKit

public enum Axis: Int8, CaseIterable, Equatable, Hashable, RawRepresentable, Sendable {
    case horizontal = 0
    case vertical = 1
    public var description: String { self == .horizontal ? "horizontal" : "vertical" }
    public struct Set: OptionSet, Sendable {
        public typealias Element = Axis.Set
        public typealias ArrayLiteralElement = Axis.Set.Element
        public typealias RawValue = Int8
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let horizontal = Set(rawValue: 1)
        public static let vertical = Set(rawValue: 2)
    }
}

public enum ControlSize: Sendable { case mini, small, regular, large, extraLarge }

public enum TextAlignment: CaseIterable, Equatable, Hashable, Sendable { case leading, center, trailing }

public enum Edge: Int8, CaseIterable, Equatable, Hashable, RawRepresentable, Sendable {
    case top = 0
    case leading = 1
    case bottom = 2
    case trailing = 3
    public typealias RawValue = Int8
    public typealias AllCases = [Edge]
    public static var allCases: [Edge] { [.top, .leading, .bottom, .trailing] }
    public struct Set: OptionSet, Sendable {
        public typealias Element = Edge.Set
        public typealias ArrayLiteralElement = Edge.Set.Element
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1)
        public static let leading = Set(rawValue: 2)
        public static let bottom = Set(rawValue: 4)
        public static let trailing = Set(rawValue: 8)
        public static let horizontal: Set = [.leading, .trailing]
        public static let vertical: Set = [.top, .bottom]
        public static let all: Set = [.horizontal, .vertical]
    }
}

public struct UnitPoint: Sendable {
    public var x, y: CGFloat
    public init() { self.init(x: 0, y: 0) }
    public init(x: CGFloat, y: CGFloat) {
        self.x = x
        self.y = y
    }
    public static let leading = UnitPoint(x: 0, y: 0.5)
    public static let trailing = UnitPoint(x: 1, y: 0.5)
    public static let top = UnitPoint(x: 0.5, y: 0)
    public static let bottom = UnitPoint(x: 0.5, y: 1)
    public static let topLeading = UnitPoint(x: 0, y: 0)
    public static let topTrailing = UnitPoint(x: 1, y: 0)
    public static let bottomLeading = UnitPoint(x: 0, y: 1)
    public static let bottomTrailing = UnitPoint(x: 1, y: 1)
}

/// Something a view may be painted with.
public protocol ShapeStyle: Sendable {
    associatedtype Resolved = Never
    /// The colour it comes to (a gradient's first).
    var _color: Color { get }
    var _gradient: _Gradient? { get }
    /// Which material; nil for a style that paints.
    var _material: _MaterialKind? { get }
    /// For a level of the style in force, how much of that is seen.
    var _share: Double? { get }
}

extension ShapeStyle {
    public var _gradient: _Gradient? { nil }
    public var _material: _MaterialKind? { nil }
    public var _share: Double? { nil }
    public func opacity(_ value: Double) -> some ShapeStyle { AnyShapeStyle(self, opacity: value) }
}

public struct AnyShapeStyle: ShapeStyle {
    public let _color: Color
    public let _gradient: _Gradient?
    public let _material: _MaterialKind?
    public let _share: Double?
    public init<S: ShapeStyle>(_ style: S) {
        _color = style._color
        _gradient = style._gradient
        _material = style._material
        _share = style._share
    }
    /// The style seen through: every colour of a gradient; a material comes to its colour.
    init<S: ShapeStyle>(_ style: S, opacity: Double) {
        _color = style._color.opacity(opacity)
        _gradient = style._gradient?.opacity(opacity)
        _material = nil
        _share = style._share.map { $0 * opacity }
    }
    /// The style a shape is painted with where `foreground` is the one in force: a level is so much of that.
    func painted(_ foreground: AnyShapeStyle?) -> AnyShapeStyle {
        guard let _share, let foreground, foreground._share == nil, foreground._material == nil else { return self }
        return _share == 1 ? foreground : AnyShapeStyle(foreground, opacity: _share)
    }
}

/// A colour: one that comes to components in the appearance it is drawn in, or the tint of the view it paints.
public struct Color: ShapeStyle, Hashable {
    enum Source: Hashable, Sendable {
        case system(NSColor)
        case tint
    }
    let source: Source
    var alpha = 1.0
    /// Which end of its own gradient it is (`Color.gradient`), if any.
    var end: GradientEnd?
    enum GradientEnd: Hashable, Sendable { case top, bottom }

    init(_ source: Source) { self.source = source }
    public init(nsColor: NSColor) { self.init(.system(nsColor)) }
    public init(_ nsColor: NSColor) { self.init(.system(nsColor)) }
    public var _color: Color { self }
    init(_ rgba: _RGBA) { self.init(.system(NSColor(_rgba: rgba))) }
    var givesWayToSelection: Bool {
        source == .tint
            || [Color.primary, .secondary, .tertiary, .quaternary, .accentColor].contains { $0.source == source }
    }
    public func opacity(_ value: Double) -> Color {
        var copy = self
        copy.alpha *= value
        return copy
    }

    func resolve(_ appearance: NSAppearance, tint: Color?) -> _RGBA {
        var rgba: _RGBA
        switch source {
        case .system(let color): rgba = color._resolve(appearance)
        case .tint:
            rgba = (tint.flatMap { $0.source == .tint ? nil : $0 } ?? .accentColor).resolve(appearance, tint: nil)
        }
        rgba.alpha *= alpha
        return switch end {
        case nil: rgba
        case .top: ColorMix.lighter(rgba)
        case .bottom: ColorMix.base(rgba)
        }
    }

    public static let clear = Color(nsColor: .clear)
    public static let black = Color(nsColor: .black)
    public static let white = Color(nsColor: .white)
    public static let red = Color(nsColor: .systemRed)
    public static let orange = Color(nsColor: .systemOrange)
    public static let yellow = Color(nsColor: .systemYellow)
    public static let green = Color(nsColor: .systemGreen)
    public static let blue = Color(nsColor: .systemBlue)
    public static let indigo = Color(nsColor: .systemIndigo)
    public static let purple = Color(nsColor: .systemPurple)
    public static let gray = Color(nsColor: .systemGray)
    public static let mint = Color(nsColor: .systemMint)
    public static let teal = Color(nsColor: .systemTeal)
    public static let cyan = Color(nsColor: .systemCyan)
    public static let pink = Color(nsColor: .systemPink)
    public static let brown = Color(nsColor: .systemBrown)
    // (Apple's name)
    // swift-format-ignore: DontRepeatTypeInStaticProperties
    public static let accentColor = Color(nsColor: .controlAccentColor)
    public static let primary = Color(nsColor: .labelColor)
    public static let secondary = Color(nsColor: .secondaryLabelColor)
    static let tertiary = Color(nsColor: .tertiaryLabelColor)
    static let quaternary = Color(nsColor: .quaternaryLabelColor)
    static let separator = Color(nsColor: .separatorColor)
}

extension ShapeStyle where Self == Color {
    public static var clear: Color { .clear }
    public static var black: Color { .black }
    public static var white: Color { .white }
    public static var red: Color { .red }
    public static var orange: Color { .orange }
    public static var yellow: Color { .yellow }
    public static var green: Color { .green }
    public static var blue: Color { .blue }
    public static var purple: Color { .purple }
    public static var indigo: Color { .indigo }
    public static var gray: Color { .gray }
    public static var mint: Color { .mint }
    public static var teal: Color { .teal }
    public static var cyan: Color { .cyan }
    public static var pink: Color { .pink }
    public static var brown: Color { .brown }
}

public struct HierarchicalShapeStyle: ShapeStyle {
    public let _color: Color
    /// How much is seen of the style in force, of which it is a level: of red, `.secondary` is half of red.
    public let _share: Double?
}
extension ShapeStyle where Self == HierarchicalShapeStyle {
    public static var primary: HierarchicalShapeStyle { .init(_color: .primary, _share: 1) }
    public static var secondary: HierarchicalShapeStyle { .init(_color: .secondary, _share: 0.5) }
    public static var tertiary: HierarchicalShapeStyle { .init(_color: .tertiary, _share: 0.25) }
    public static var quaternary: HierarchicalShapeStyle { .init(_color: .quaternary, _share: 0.2) }
}

public struct TintShapeStyle: ShapeStyle {
    public init() {}
    public var _color: Color { Color(.tint) }
}
extension ShapeStyle where Self == TintShapeStyle {
    public static var tint: TintShapeStyle { .init() }
}

/// A material: what is under a shape filled with it shows through, blurred and tinted. Where only a color can go
/// (words, a line) it is the window's, as much of it as the material hides.
public struct Material: ShapeStyle {
    public typealias Resolved = Never
    let kind: _MaterialKind
    init(_ kind: _MaterialKind) { self.kind = kind }
    public static let regular = Material(.regular)
    public static let thick = Material(.thick)
    public static let thin = Material(.thin)
    public static let ultraThick = Material(.ultraThick)
    public static let ultraThin = Material(.ultraThin)
    public func materialActiveAppearance(_ appearance: MaterialActiveAppearance) -> Material { self }
    public var _color: Color {
        Color(nsColor: .windowBackgroundColor).opacity(1 - Backdrop.material(kind, dark: false).slope)
    }
    public var _material: _MaterialKind? { kind }
}
extension ShapeStyle where Self == Material {
    public static var bar: Material { .init(.bar) }
}

/// A text style: size, weight and design; the sizes are those of the Mac's text styles.
public struct Font: Hashable, Sendable {
    /// Where and how a font is resolved into the face it is drawn in.
    public struct Context: Equatable, Hashable, Sendable, CustomDebugStringConvertible {
        init() {}
        public var debugDescription: String { "Font.Context" }
    }
    /// How wide a face is: negative condensed, positive expanded.
    public struct Width: Hashable, Sendable {
        public var value: CGFloat
        public init(_ value: CGFloat) { self.value = value }
        public static let compressed = Width(-0.5)
        public static let condensed = Width(-0.25)
        public static let standard = Width(0)
        public static let expanded = Width(0.25)
    }
    /// How much room a face asks between lines.
    public enum Leading: Hashable, Sendable {
        case standard, tight, loose
    }
    /// A font as the text of this system resolves it: the face it is drawn in.
    public struct Resolved: Hashable, Sendable {
        public var ctFont: CTFont
        public var isBold: Bool
        public var isItalic: Bool
        public var isLowercaseSmallCaps: Bool
        public var isMonospaced: Bool
        public var isSmallCaps: Bool
        public var isUppercaseSmallCaps: Bool
        public var leading: Leading
        public var pointSize: CGFloat
        public var weight: Weight
        public var width: Width

        public static func == (a: Resolved, b: Resolved) -> Bool {
            a.pointSize == b.pointSize && a.weight == b.weight && a.width == b.width
                && a.leading == b.leading && a.isBold == b.isBold && a.isItalic == b.isItalic
                && a.isMonospaced == b.isMonospaced && a.isSmallCaps == b.isSmallCaps
                && a.isLowercaseSmallCaps == b.isLowercaseSmallCaps
                && a.isUppercaseSmallCaps == b.isUppercaseSmallCaps && a.ctFont.isEqual(b.ctFont)
        }
        public func hash(into hasher: inout Hasher) {
            hasher.combine(pointSize)
            hasher.combine(weight)
            hasher.combine(width)
            hasher.combine(leading)
            hasher.combine(isBold)
            hasher.combine(isItalic)
            hasher.combine(isMonospaced)
            hasher.combine(isSmallCaps)
            hasher.combine(isLowercaseSmallCaps)
            hasher.combine(isUppercaseSmallCaps)
            hasher.combine(ctFont.hash)
        }
    }

    public struct Weight: Hashable, Sendable {
        let value: Int
        public static let ultraLight = Weight(value: 100)
        public static let thin = Weight(value: 200)
        public static let light = Weight(value: 300)
        public static let regular = Weight(value: 400)
        public static let medium = Weight(value: 500)
        public static let semibold = Weight(value: 600)
        public static let bold = Weight(value: 700)
        public static let heavy = Weight(value: 800)
        public static let black = Weight(value: 900)
    }
    public enum Design: Sendable { case `default`, monospaced, rounded, serif }

    var size: Double
    var weight = 400
    var mono = false
    /// The family an app registered for its own faces (`Application.addFont(file:family:)`): nil, the application's.
    var family: String?
    /// Digits of one width.
    var tabular = false
    var slanted = false
    /// Inter as it is, not standing for the Mac's face: its own letters' size and widths.
    var natural = false
    /// The line of a text style, which macOS leads more than its size alone asks.
    var lines: Double?
    /// How far a text style's next line is below one, where that is more than the line's own height.
    var pitch: Double?
    /// What a text in a text style asks to be set below another text; a text in no style asks none.
    var leading = 0.0
    /// How wide the face is set: standard, condensed or expanded.
    var widthValue: CGFloat = 0
    /// The design of the face: rounded, serif or monospaced, when said.
    var design: Design = .default
    /// Small capitals: none, all, lowercase or uppercase.
    enum SmallCaps: Hashable, Sendable { case none, small, lowercase, uppercase }
    var caps: SmallCaps = .none
    /// The leading a font asks for: standard, tight or loose.
    var leadingStyle: Leading = .standard
    /// A face fixed at its size, not scaled by the dynamic type size.
    var isFixed = false

    init(
        size: Double, weight: Int = 400, mono: Bool = false, tabular: Bool = false, slanted: Bool = false,
        natural: Bool = false, lines: Double? = nil, pitch: Double? = nil, leading: Double = 0,
        widthValue: CGFloat = 0, design: Design = .default, caps: SmallCaps = .none,
        leadingStyle: Leading = .standard, isFixed: Bool = false
    ) {
        self.size = size
        self.weight = weight
        self.mono = mono
        self.tabular = tabular
        self.slanted = slanted
        self.natural = natural
        self.lines = lines
        self.pitch = pitch
        self.leading = leading
        self.widthValue = widthValue
        self.design = design
        self.caps = caps
        self.leadingStyle = leadingStyle
        self.isFixed = isFixed
    }
    public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font {
        var font = Font(size: Double(size), weight: (weight ?? .regular).value, mono: design == .monospaced)
        font.design = design ?? .default
        return font
    }
    @_disfavoredOverload public static func system(size: CGFloat, weight: Weight = .regular, design: Design = .default)
        -> Font
    {
        var font = Font(size: Double(size), weight: weight.value, mono: design == .monospaced)
        font.design = design
        return font
    }
    /// A font by its name: Inter, which is there; another is the system's, as a font that is not installed is on a Mac.
    public static func custom(_ name: String, size: CGFloat) -> Font {
        var font = Font(size: Double(size))
        // (Inter is the standing-in face of the system's; any other name is a family the app registered)
        font.natural = name == "Inter"
        font.family = name == "Inter" ? nil : name
        return font
    }
    public static func custom(_ name: String, fixedSize: CGFloat) -> Font {
        var font = custom(name, size: fixedSize)
        font.isFixed = true
        return font
    }
    public static func custom(_ name: String, size: CGFloat, relativeTo textStyle: Font.TextStyle) -> Font {
        custom(name, size: size)
    }
    /// The system font in a text style, in a design and weight.
    public static func system(_ style: Font.TextStyle, design: Design? = nil, weight: Weight? = nil) -> Font {
        var font = font(for: style)
        if let design {
            font.design = design
            font.mono = design == .monospaced
        }
        if let weight { font.weight = weight.value }
        return font
    }
    public static func system(_ style: Font.TextStyle, design: Design = .default) -> Font {
        system(style, design: Optional(design), weight: nil)
    }
    /// A font from one of the system's: its size is kept here.
    public init(_ font: CTFont) {
        self.init(size: Double(font.pointSize))
        let raw = font.weight.rawValue
        let known: [(CGFloat, Int)] = [
            (-0.8, 100), (-0.6, 200), (-0.4, 300), (0, 400), (0.23, 500), (0.3, 600), (0.4, 700), (0.56, 800),
            (0.62, 900),
        ]
        weight = known.min { abs($0.0 - raw) < abs($1.0 - raw) }?.1 ?? 400
        mono = font.isMonospaced
        tabular = font.isMonospacedDigits
        design = mono ? .monospaced : .default
    }
    static func font(for style: Font.TextStyle) -> Font {
        switch style {
        case .largeTitle: largeTitle
        case .title: title
        case .title2: title2
        case .title3: title3
        case .headline: headline
        case .subheadline: subheadline
        case .body: body
        case .callout: callout
        case .footnote: footnote
        case .caption: caption
        case .caption2: caption2
        }
    }
    public static var `default`: Font { .body }

    public func weight(_ weight: Weight) -> Font {
        var copy = self
        copy.weight = weight.value
        return copy
    }
    public func bold() -> Font { weight(.bold) }
    public func bold(_ isActive: Bool) -> Font {
        if isActive { return weight(.bold) }
        var copy = self
        if copy.weight >= 700 { copy.weight = 400 }
        return copy
    }
    public func monospaced() -> Font {
        var copy = self
        copy.mono = true
        return copy
    }
    public func monospaced(_ isActive: Bool) -> Font {
        var copy = self
        copy.mono = isActive
        if isActive { copy.design = .monospaced } else if copy.design == .monospaced { copy.design = .default }
        return copy
    }
    public func italic() -> Font {
        var copy = self
        copy.slanted = true
        return copy
    }
    public func italic(_ isActive: Bool) -> Font {
        var copy = self
        copy.slanted = isActive
        return copy
    }
    public func leading(_ leading: Font.Leading) -> Font {
        var copy = self
        copy.leadingStyle = leading
        switch leading {
        case .tight: copy.leading = 0
        case .standard: copy.leading = Font.font(for: .body).leading
        case .loose: copy.leading = size * 0.25
        }
        return copy
    }
    public func width(_ width: Font.Width) -> Font {
        var copy = self
        copy.widthValue = width.value
        return copy
    }
    public func pointSize(_ size: CGFloat) -> Font {
        var copy = self
        let factor = Double(size) / max(copy.size, 0.001)
        copy.size = Double(size)
        copy.lines = copy.lines.map { $0 * factor }
        copy.pitch = copy.pitch.map { $0 * factor }
        return copy
    }
    public func smallCaps() -> Font { smallCaps(true) }
    public func smallCaps(_ isActive: Bool) -> Font {
        var copy = self
        copy.caps = isActive ? .small : .none
        return copy
    }
    public func lowercaseSmallCaps() -> Font { lowercaseSmallCaps(true) }
    public func lowercaseSmallCaps(_ isActive: Bool) -> Font {
        var copy = self
        copy.caps = isActive ? .lowercase : .none
        return copy
    }
    public func uppercaseSmallCaps() -> Font { uppercaseSmallCaps(true) }
    public func uppercaseSmallCaps(_ isActive: Bool) -> Font {
        var copy = self
        copy.caps = isActive ? .uppercase : .none
        return copy
    }
    public func scaled(by factor: CGFloat) -> Font { scaled(Double(factor)) }
    /// The font in the face this system draws it with.
    public func resolve(in context: Font.Context) -> Font.Resolved {
        let nsWeight = NSFont.Weight(
            rawValue: {
                let known: [(Int, CGFloat)] = [
                    (100, -0.8), (200, -0.6), (300, -0.4), (400, 0), (500, 0.23), (600, 0.3), (700, 0.4),
                    (800, 0.56), (900, 0.62),
                ]
                return known.min { abs($0.0 - weight) < abs($1.0 - weight) }?.1 ?? 0
            }())
        let ns: NSFont =
            if mono {
                NSFont.monospacedSystemFont(ofSize: CGFloat(size), weight: nsWeight)
            } else if tabular {
                NSFont.monospacedDigitSystemFont(ofSize: CGFloat(size), weight: nsWeight)
            } else {
                NSFont.systemFont(ofSize: CGFloat(size), weight: nsWeight)
            }
        return Font.Resolved(
            ctFont: ns, isBold: weight >= 700, isItalic: slanted,
            isLowercaseSmallCaps: caps == .lowercase, isMonospaced: mono,
            isSmallCaps: caps != .none, isUppercaseSmallCaps: caps == .uppercase,
            leading: leadingStyle, pointSize: CGFloat(size), weight: Weight(value: weight),
            width: Width(widthValue))
    }
    public func monospacedDigit() -> Font {
        var copy = self
        copy.tabular = true
        return copy
    }

    /// The face at another size, its lines in proportion.
    func scaled(_ scale: Double) -> Font {
        var copy = self
        copy.size *= scale
        copy.lines = lines.map { $0 * scale }
        copy.pitch = pitch.map { $0 * scale }
        return copy
    }

    /// A text with no font said is in this one: the body's, which asks no room below another text.
    static let standard = Font(size: 13)

    /// A text style of the system's own: what `Font` names its sizes by.
    public enum TextStyle: String, Codable, Hashable, Sendable, CaseIterable {
        case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2
        public init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = Font.TextStyle(rawValue: raw) ?? .body
        }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(rawValue)
        }
    }

    // (the sizes and lines macOS 27 gives its text styles; title2's is the height of a SwiftUI text in it, where
    // AppKit's style says 22)
    public static let largeTitle = Font(size: 26, lines: 31, pitch: 32, leading: 1.5)
    public static let title = Font(size: 22, lines: 26, leading: 0.5)
    public static let title2 = Font(size: 17, lines: 20.5, pitch: 22, leading: 2)
    public static let title3 = Font(size: 15, lines: 19, pitch: 20, leading: 2.5)
    public static let headline = Font(size: 13, weight: 700, leading: 1)
    public static let subheadline = Font(size: 11, lines: 14, leading: 1.5)
    public static let body = Font(size: 13, leading: 1)
    /// What a mini and a small control set their words in: no text styles, so they ask no room below another text.
    static let mini = Font(size: 9)
    static let small = Font(size: 11, lines: 14)
    public static let callout = Font(size: 12, leading: 1)
    public static let footnote = Font(size: 10, lines: 13, leading: 1.5)
    public static let caption = Font(size: 10, lines: 13, leading: 1.5)
    public static let caption2 = Font(size: 10, weight: 500, lines: 13, leading: 1.5)

    /// The line of the Mac's system face at this size (13 pt makes 16), its baseline below the line's top: the face's
    /// ascender and descender, each rounded, as macOS 27 gives them.
    var line: (height: Double, baseline: Double) {
        let ascender = (0.9668 * size).rounded()
        // (at some sizes macOS gives a line a point more: measured at every half point to 40, tango's tasks/mac/text-widths)
        let isTaller =
            (7..<7.5).contains(size) || (9.5..<12).contains(size) || (14.5..<17).contains(size)
            || (19..<21.5).contains(size) || size == 64
        let height = lines ?? ascender + (0.2109 * size).rounded() + (isTaller ? 1 : 0)
        return (height, ascender + ((height - ascender - (0.2109 * size).rounded()) / 2).rounded(.down))
    }
}
