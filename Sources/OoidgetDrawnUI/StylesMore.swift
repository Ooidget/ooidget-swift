import Foundation
import OoidgetAppKit

/// A shadow style for a shape style or fill.
public struct ShadowStyle: Equatable, Sendable {
    public var color: Color
    public var radius: CGFloat
    public var x: CGFloat
    public var y: CGFloat
    public var isInner: Bool
    public init(color: Color = .black, radius: CGFloat = 0, x: CGFloat = 0, y: CGFloat = 0, isInner: Bool = false) {
        self.color = color
        self.radius = radius
        self.x = x
        self.y = y
        self.isInner = isInner
    }
    public static func drop(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> ShadowStyle {
        ShadowStyle(color: color, radius: radius, x: x, y: y)
    }
    public static func inner(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> ShadowStyle {
        ShadowStyle(color: color, radius: radius, x: x, y: y, isInner: true)
    }
}

/// A background style that paints the backdrop behind a view.
public struct BackgroundStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { Color(nsColor: .windowBackgroundColor) }
}

/// The fill colour of a shape at the current level.
public struct FillShapeStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { Color(nsColor: .tertiarySystemFill) }
}

/// A separator's colour.
public struct SeparatorShapeStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { Color(nsColor: .separatorColor) }
}

/// The foreground style in force.
public struct ForegroundStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { .primary }
}

/// The link colour.
public struct LinkShapeStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { .blue }
}

/// The selection colour.
public struct SelectionShapeStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { .accentColor }
}

/// The window's background colour.
public struct WindowBackgroundShapeStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { Color(nsColor: .windowBackgroundColor) }
}

/// An image tiled as a shape style.
public struct ImagePaint: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public var image: Image
    public var sourceRect: CGRect
    public var scale: CGFloat
    public init(image: Image, sourceRect: CGRect = .zero, scale: CGFloat = 1) {
        self.image = image
        self.sourceRect = sourceRect
        self.scale = scale
    }
    public var _color: Color { .clear }
}

extension ShapeStyle where Self == BackgroundStyle {
    public static var background: BackgroundStyle { .init() }
}
extension ShapeStyle where Self == FillShapeStyle {
    public static var fill: FillShapeStyle { .init() }
}
extension ShapeStyle where Self == SeparatorShapeStyle {
    public static var separator: SeparatorShapeStyle { .init() }
}
extension ShapeStyle where Self == ForegroundStyle {
    public static var foreground: ForegroundStyle { .init() }
}
extension ShapeStyle where Self == LinkShapeStyle {
    public static var link: LinkShapeStyle { .init() }
}
extension ShapeStyle where Self == SelectionShapeStyle {
    public static var selection: SelectionShapeStyle { .init() }
}
extension ShapeStyle where Self == WindowBackgroundShapeStyle {
    public static var windowBackground: WindowBackgroundShapeStyle { .init() }
}
extension ShapeStyle where Self == PlaceholderTextShapeStyle {
    public static var placeholder: PlaceholderTextShapeStyle { .init() }
}
extension ShapeStyle where Self == ImagePaint {
    public static func image(_ image: Image, sourceRect: CGRect = .zero, scale: CGFloat = 1) -> ImagePaint {
        ImagePaint(image: image, sourceRect: sourceRect, scale: scale)
    }
}
extension ShapeStyle {
    public func blendMode(_ mode: BlendMode) -> some ShapeStyle { AnyShapeStyle(self) }
    public func `in`(_ rect: CGRect) -> some ShapeStyle { AnyShapeStyle(self) }
    public func materialActiveAppearance(_ appearance: MaterialActiveAppearance) -> some ShapeStyle {
        AnyShapeStyle(self)
    }
    public func shadow(_ style: ShadowStyle) -> some ShapeStyle { AnyShapeStyle(self) }
    public var secondary: some ShapeStyle { AnyShapeStyle(self) }
    public var tertiary: some ShapeStyle { AnyShapeStyle(self) }
    public var quaternary: some ShapeStyle { AnyShapeStyle(self) }
    public var quinary: some ShapeStyle { AnyShapeStyle(self) }
}
extension ShapeStyle where Self == AnyShapeStyle {
    public static func blendMode(_ mode: BlendMode) -> some ShapeStyle { AnyShapeStyle(Color.clear) }
    public static func opacity(_ opacity: Double) -> some ShapeStyle { AnyShapeStyle(Color.clear) }
    public static func shadow(_ style: ShadowStyle) -> some ShapeStyle { AnyShapeStyle(Color.clear) }
}
extension ShapeStyle where Self == HierarchicalShapeStyle {
    public static var quinary: HierarchicalShapeStyle { .init(_color: .quaternary, _share: 0.1) }
}

extension UnitPoint: Animatable, Codable, Equatable, Hashable {
    public typealias AnimatableData = AnimatablePair<CGFloat, CGFloat>
    public var animatableData: AnimatableData {
        get { AnimatablePair(CGFloat(x), CGFloat(y)) }
        set {
            x = Double(newValue.first)
            y = Double(newValue.second)
        }
    }
    public static func == (a: UnitPoint, b: UnitPoint) -> Bool { a.x == b.x && a.y == b.y }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(x)
        hasher.combine(y)
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(x, forKey: .x)
        try container.encode(y, forKey: .y)
    }
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(x: try container.decode(CGFloat.self, forKey: .x), y: try container.decode(CGFloat.self, forKey: .y))
    }
    enum CodingKeys: String, CodingKey { case x, y }
}

extension ShapeRole {}
