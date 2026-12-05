public enum Axis: Sendable { case horizontal, vertical }

public enum ControlSize: Sendable { case mini, small, regular, large, extraLarge }

public struct Edge: Sendable {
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
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)
}

/// Something a view may be painted with.
public protocol ShapeStyle: Sendable {
    /// The colour it comes to.
    var _color: Color { get }
}

extension ShapeStyle {
    public func opacity(_ value: Double) -> AnyShapeStyle {
        var color = _color
        color.alpha *= value
        return AnyShapeStyle(color)
    }
}

public struct AnyShapeStyle: ShapeStyle {
    public let _color: Color
    public init<S: ShapeStyle>(_ style: S) { _color = style._color }
}

/// A colour in sRGB. The semantic ones are the light appearance's.
public struct Color: ShapeStyle, Hashable {
    public var red, green, blue, alpha: Double
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        alpha = opacity
    }
    private init(_ rgb: UInt32, _ alpha: Double = 1) {
        self.init(
            red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255,
            opacity: alpha)
    }
    public var _color: Color { self }
    public static let clear = Color(0, 0)
    public static let black = Color(0x000000)
    public static let white = Color(0xffffff)
    public static let green = Color(0x28a745)
    // (Apple's name)
    // swift-format-ignore: DontRepeatTypeInStaticProperties
    public static let accentColor = Color(0x0a7aff)
    static let label = Color(0x000000, 0.85)
    static let secondaryLabel = Color(0x000000, 0.5)
    static let tertiaryLabel = Color(0x000000, 0.28)
    static let quaternaryLabel = Color(0x000000, 0.1)
    public static let windowBackground = Color(0xf6f6f6)
    static let controlBackground = Color(0xffffff)
    static let separator = Color(0x000000, 0.12)
    static let alternateRow = Color(0x000000, 0.035)

    var css: String {
        func part(_ value: Double) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        return "rgba(\(part(red)),\(part(green)),\(part(blue)),\((min(max(alpha, 0), 1) * 1000).rounded() / 1000))"
    }
}

public struct HierarchicalShapeStyle: ShapeStyle {
    public let _color: Color
}

extension ShapeStyle where Self == HierarchicalShapeStyle {
    public static var primary: HierarchicalShapeStyle { .init(_color: .label) }
    public static var secondary: HierarchicalShapeStyle { .init(_color: .secondaryLabel) }
    public static var tertiary: HierarchicalShapeStyle { .init(_color: .tertiaryLabel) }
    public static var quaternary: HierarchicalShapeStyle { .init(_color: .quaternaryLabel) }
}

extension ShapeStyle where Self == Color {
    public static var green: Color { .green }
    public static var white: Color { .white }
    public static var black: Color { .black }
}

/// An outline; the adapter draws rounded rectangles only, so far.
public protocol Shape: Sendable {
    var _cornerRadius: CGFloat { get }
}

public struct Rectangle: Shape {
    public init() {}
    public var _cornerRadius: CGFloat { 0 }
}

public struct RoundedRectangle: Shape {
    public let _cornerRadius: CGFloat
    public init(cornerRadius: CGFloat) { _cornerRadius = cornerRadius }
}

extension Shape where Self == Rectangle {
    public static var rect: Rectangle { Rectangle() }
}

extension Shape where Self == RoundedRectangle {
    public static func rect(cornerRadius: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius) }
}

/// A text style: its size and weight, those of the Mac's system font.
public struct Font: Hashable, Sendable {
    var size: Double
    var weight: Int
    public static let headline = Font(size: 13, weight: 700)
    public static let body = Font(size: 13, weight: 400)
    public static let callout = Font(size: 12, weight: 400)
    public static let caption = Font(size: 10, weight: 400)
}
