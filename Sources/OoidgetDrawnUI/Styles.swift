public import Foundation
public import OoidgetAppKit

public enum Axis: Sendable {
    case horizontal, vertical
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let horizontal = Set(rawValue: 1)
        public static let vertical = Set(rawValue: 2)
    }
}

public enum ControlSize: Sendable { case mini, small, regular, large, extraLarge }

public enum TextAlignment: Sendable { case leading, center, trailing }

public struct Edge: Sendable, Equatable {
    let raw: Int
    public static let top = Edge(raw: 1)
    public static let leading = Edge(raw: 2)
    public static let bottom = Edge(raw: 4)
    public static let trailing = Edge(raw: 8)
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1)
        public static let leading = Set(rawValue: 2)
        public static let bottom = Set(rawValue: 4)
        public static let trailing = Set(rawValue: 8)
        public static let horizontal: Set = [.leading, .trailing]
        public static let vertical: Set = [.top, .bottom]
        public static let all: Set = [.horizontal, .vertical]
    }
}

public enum HorizontalAlignment: Sendable { case leading, center, trailing }
public enum VerticalAlignment: Sendable { case top, center, bottom, firstTextBaseline }

public struct Alignment: Sendable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {
        self.horizontal = horizontal
        self.vertical = vertical
    }
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)

    /// Where in the free space a part goes: 0 at the start, 1 at the end.
    var unit: (x: Double, y: Double) {
        (
            horizontal == .leading ? 0 : horizontal == .trailing ? 1 : 0.5,
            vertical == .top ? 0 : vertical == .bottom ? 1 : 0.5
        )
    }
}

public struct UnitPoint: Sendable {
    public var x, y: Double
    public init() { self.init(x: 0, y: 0) }
    public init(x: CGFloat, y: CGFloat) {
        self.x = Double(x)
        self.y = Double(y)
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
    public func opacity(_ value: Double) -> AnyShapeStyle { AnyShapeStyle(self, opacity: value) }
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
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.init(.system(NSColor(_rgba: _RGBA(red, green, blue, opacity))))
    }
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
    public var _color: Color { Color(.tint) }
}
extension ShapeStyle where Self == TintShapeStyle {
    public static var tint: TintShapeStyle { .init() }
}

/// A material: what is under a shape filled with it shows through, blurred and tinted. Where only a color can go
/// (words, a line) it is the window's, as much of it as the material hides.
public struct Material: ShapeStyle {
    let kind: _MaterialKind
    init(_ kind: _MaterialKind) { self.kind = kind }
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
    /// Digits of one width.
    var tabular = false
    var slanted = false
    /// The line of a text style, which macOS leads more than its size alone asks.
    var lines: Double?
    /// How far a text style's next line is below one, where that is more than the line's own height.
    var pitch: Double?
    /// What a text in a text style asks to be set below another text; a text in no style asks none.
    var leading = 0.0

    public static func system(size: CGFloat, weight: Weight = .regular, design: Design = .default) -> Font {
        Font(size: Double(size), weight: weight.value, mono: design == .monospaced)
    }
    public func weight(_ weight: Weight) -> Font {
        var copy = self
        copy.weight = weight.value
        return copy
    }
    public func bold() -> Font { weight(.bold) }
    public func monospaced() -> Font {
        var copy = self
        copy.mono = true
        return copy
    }
    public func italic() -> Font {
        var copy = self
        copy.slanted = true
        return copy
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
