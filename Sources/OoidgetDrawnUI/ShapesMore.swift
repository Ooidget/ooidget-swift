import Foundation
import OoidgetCoreGraphics

extension Edge {
    /// A corner of a rectangle.
    public enum Corner: Int8, CaseIterable, Equatable, Hashable, RawRepresentable, Sendable {
        case topLeading = 0
        case topTrailing, bottomLeading, bottomTrailing
        public var debugDescription: String { "Edge.Corner(\(rawValue))" }
        public struct Set: OptionSet, Hashable, Sendable, CustomDebugStringConvertible {
            public typealias Element = Edge.Corner.Set
            public typealias ArrayLiteralElement = Edge.Corner.Set.Element
            public let rawValue: Int8
            public init(rawValue: Int8) { self.rawValue = rawValue }
            public init(_ corner: Edge.Corner) {
                switch corner {
                case .topLeading: self = .topLeading
                case .topTrailing: self = .topTrailing
                case .bottomLeading: self = .bottomLeading
                case .bottomTrailing: self = .bottomTrailing
                }
            }
            public static var topLeading: Set { .init(rawValue: 1 << 0) }
            public static var topTrailing: Set { .init(rawValue: 1 << 1) }
            public static var bottomLeading: Set { .init(rawValue: 1 << 2) }
            public static var bottomTrailing: Set { .init(rawValue: 1 << 3) }
            public static var all: Set { [.topLeading, .topTrailing, .bottomLeading, .bottomTrailing] }
            public static var none: Set { [] }
            public static var top: Set { [.topLeading, .topTrailing] }
            public static var bottom: Set { [.bottomLeading, .bottomTrailing] }
            public static var leading: Set { [.topLeading, .bottomLeading] }
            public static var trailing: Set { [.topTrailing, .bottomTrailing] }
            public func contains(_ corner: Edge.Corner) -> Bool { contains(Set(corner)) }
            public var debugDescription: String { "Edge.Corner.Set(\(rawValue))" }
        }
        /// The shape of a corner: a fixed radius, or concentric with the container.
        public struct Style: Animatable, Equatable, Hashable, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral,
            Sendable
        {
            public struct AnimatableData: AdditiveArithmetic, Equatable, VectorArithmetic, Sendable {
                var value: CGFloat = 0
                public init() {}
                public static var zero: AnimatableData { AnimatableData() }
                public static func + (a: AnimatableData, b: AnimatableData) -> AnimatableData {
                    AnimatableData(value: a.value + b.value)
                }
                public static func - (a: AnimatableData, b: AnimatableData) -> AnimatableData {
                    AnimatableData(value: a.value - b.value)
                }
                public mutating func scale(by rhs: Double) { value *= CGFloat(rhs) }
                public var magnitudeSquared: Double { Double(value * value) }
                init(value: CGFloat) { self.value = value }
            }
            var radius: CGFloat = 0
            var minimum: CGFloat?
            var isConcentric = false
            init(radius: CGFloat = 0, minimum: CGFloat? = nil, isConcentric: Bool = false) {
                self.radius = radius
                self.minimum = minimum
                self.isConcentric = isConcentric
            }
            public typealias FloatLiteralType = Float
            public typealias IntegerLiteralType = Int
            public var animatableData: AnimatableData {
                get { AnimatableData(value: radius) }
                set { radius = newValue.value }
            }
            public init(floatLiteral value: Edge.Corner.Style.FloatLiteralType) {
                self = .fixed(CGFloat(value))
            }
            public init(integerLiteral value: Edge.Corner.Style.IntegerLiteralType) {
                self = .fixed(CGFloat(value))
            }
            public static var concentric: Style { .init(isConcentric: true) }
            public static func concentric(minimum: Style? = nil) -> Style {
                Style(radius: minimum?.radius ?? 0, isConcentric: true)
            }
            public static func fixed(_ radius: CGFloat) -> Style { Style(radius: radius) }
        }
    }
}

/// The insets of a rectangle's four corners.
public struct RectangleCornerInsets: Equatable, Hashable, Sendable {
    public var topLeading: CGSize
    public var topTrailing: CGSize
    public var bottomLeading: CGSize
    public var bottomTrailing: CGSize
    public init() {
        self.init(topLeading: .zero, topTrailing: .zero, bottomLeading: .zero, bottomTrailing: .zero)
    }
    public init(topLeading: CGSize, topTrailing: CGSize, bottomLeading: CGSize, bottomTrailing: CGSize) {
        self.topLeading = topLeading
        self.topTrailing = topTrailing
        self.bottomLeading = bottomLeading
        self.bottomTrailing = bottomTrailing
    }
}

/// The corner styles of a rounded rectangle with rectangular corners.
public struct RoundedRectangularShapeCorners: Animatable, Equatable, Hashable, Sendable {
    public struct AnimatableData: AdditiveArithmetic, Equatable, VectorArithmetic, Sendable {
        public init() {}
        public static var zero: AnimatableData { AnimatableData() }
        public static func + (a: AnimatableData, b: AnimatableData) -> AnimatableData { a }
        public static func - (a: AnimatableData, b: AnimatableData) -> AnimatableData { a }
        public mutating func scale(by rhs: Double) {}
        public var magnitudeSquared: Double { 0 }
    }
    public var topLeading: Edge.Corner.Style
    public var topTrailing: Edge.Corner.Style
    public var bottomLeading: Edge.Corner.Style
    public var bottomTrailing: Edge.Corner.Style
    public var animatableData = AnimatableData()

    public init(all style: Edge.Corner.Style) {
        self.init(topLeading: style, topTrailing: style, bottomLeading: style, bottomTrailing: style)
    }
    public init(
        topLeading: Edge.Corner.Style = .fixed(0), topTrailing: Edge.Corner.Style = .fixed(0),
        bottomLeading: Edge.Corner.Style = .fixed(0), bottomTrailing: Edge.Corner.Style = .fixed(0)
    ) {
        self.topLeading = topLeading
        self.topTrailing = topTrailing
        self.bottomLeading = bottomLeading
        self.bottomTrailing = bottomTrailing
    }
    public static var concentric: RoundedRectangularShapeCorners { .init(all: .concentric) }
    public static func concentric(minimum: Edge.Corner.Style? = nil) -> RoundedRectangularShapeCorners {
        .init(all: .concentric(minimum: minimum))
    }
    public static func fixed(_ radius: CGFloat) -> RoundedRectangularShapeCorners {
        .init(all: .fixed(radius))
    }
    public subscript(corner: Edge.Corner) -> Edge.Corner.Style {
        get {
            switch corner {
            case .topLeading: topLeading
            case .topTrailing: topTrailing
            case .bottomLeading: bottomLeading
            case .bottomTrailing: bottomTrailing
            }
        }
        set {
            switch corner {
            case .topLeading: topLeading = newValue
            case .topTrailing: topTrailing = newValue
            case .bottomLeading: bottomLeading = newValue
            case .bottomTrailing: bottomTrailing = newValue
            }
        }
    }
    public static func == (a: RoundedRectangularShapeCorners, b: RoundedRectangularShapeCorners) -> Bool {
        a.topLeading == b.topLeading && a.topTrailing == b.topTrailing
            && a.bottomLeading == b.bottomLeading && a.bottomTrailing == b.bottomTrailing
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(topLeading)
        hasher.combine(topTrailing)
        hasher.combine(bottomLeading)
        hasher.combine(bottomTrailing)
    }
}

/// A shape with independently styled corners.
public protocol RoundedRectangularShape: InsettableShape {
    typealias Corners = RoundedRectangularShapeCorners
    func corners(in size: CGSize?) -> Corners?
}
extension RoundedRectangularShape {
    public func corners(in size: CGSize?) -> Corners? { nil }
}

/// A shape turned around an anchor.
public struct RotatedShape<Content: Shape>: Animatable, Shape, Sendable {
    public typealias AnimatableData = AnimatablePair<
        Content.AnimatableData, AnimatablePair<Angle.AnimatableData, UnitPoint.AnimatableData>
    >
    public var shape: Content
    public var angle: Angle
    public var anchor: UnitPoint
    nonisolated public var animatableData: AnimatableData {
        get { AnimatablePair(shape.animatableData, AnimatablePair(angle.animatableData, anchor.animatableData)) }
        set {
            shape.animatableData = newValue.first
            angle.animatableData = newValue.second.first
            anchor.animatableData = newValue.second.second
        }
    }
    public static var role: ShapeRole { .fill }
    public var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    public var _cornerRadius: CGFloat { -1 }
    public var _continuousCorners: Bool { false }
    public init(shape: Content, angle: Angle, anchor: UnitPoint = .center) {
        self.shape = shape
        self.angle = angle
        self.anchor = anchor
    }
    public func path(in rect: CGRect) -> Path {
        let point = CGPoint(x: rect.minX + anchor.x * rect.width, y: rect.minY + anchor.y * rect.height)
        let turn = CGAffineTransform(translationX: point.x, y: point.y)
            .concatenating(CGAffineTransform(rotationAngle: angle.radians))
            .concatenating(CGAffineTransform(translationX: -point.x, y: -point.y))
        return shape.path(in: rect).applying(turn)
    }
}
extension RotatedShape: InsettableShape where Content: InsettableShape {
    public func inset(by amount: CGFloat) -> RotatedShape<Content.InsetShape> {
        RotatedShape<Content.InsetShape>(shape: shape.inset(by: amount), angle: angle, anchor: anchor)
    }
    public typealias InsetShape = RotatedShape<Content.InsetShape>
}

/// A shape moved by an offset.
public struct OffsetShape<Content: Shape>: Animatable, Shape, Sendable {
    public typealias AnimatableData = AnimatablePair<Content.AnimatableData, CGSize.AnimatableData>
    public var shape: Content
    public var offset: CGSize
    nonisolated public var animatableData: AnimatableData {
        get { AnimatablePair(shape.animatableData, offset.animatableData) }
        set {
            shape.animatableData = newValue.first
            offset.animatableData = newValue.second
        }
    }
    public static var role: ShapeRole { .fill }
    public var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    public var _cornerRadius: CGFloat { -1 }
    public var _continuousCorners: Bool { false }
    public init(shape: Content, offset: CGSize) {
        self.shape = shape
        self.offset = offset
    }
    public func path(in rect: CGRect) -> Path {
        shape.path(in: rect).applying(CGAffineTransform(translationX: offset.width, y: offset.height))
    }
}
extension OffsetShape: InsettableShape where Content: InsettableShape {
    public func inset(by amount: CGFloat) -> OffsetShape<Content.InsetShape> {
        OffsetShape<Content.InsetShape>(shape: shape.inset(by: amount), offset: offset)
    }
    public typealias InsetShape = OffsetShape<Content.InsetShape>
}

/// A shape scaled about an anchor.
public struct ScaledShape<Content: Shape>: Animatable, Shape, Sendable {
    public typealias AnimatableData = AnimatablePair<
        Content.AnimatableData, AnimatablePair<CGSize.AnimatableData, UnitPoint.AnimatableData>
    >
    public var shape: Content
    public var scale: CGSize
    public var anchor: UnitPoint
    nonisolated public var animatableData: AnimatableData {
        get {
            AnimatablePair(
                shape.animatableData, AnimatablePair(scale.animatableData, anchor.animatableData))
        }
        set {
            shape.animatableData = newValue.first
            scale.animatableData = newValue.second.first
            anchor.animatableData = newValue.second.second
        }
    }
    public static var role: ShapeRole { .fill }
    public var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    public var _cornerRadius: CGFloat { -1 }
    public var _continuousCorners: Bool { false }
    public init(shape: Content, scale: CGSize, anchor: UnitPoint = .center) {
        self.shape = shape
        self.scale = scale
        self.anchor = anchor
    }
    public func path(in rect: CGRect) -> Path {
        let point = CGPoint(x: rect.minX + anchor.x * rect.width, y: rect.minY + anchor.y * rect.height)
        let turn = CGAffineTransform(translationX: point.x, y: point.y)
            .concatenating(CGAffineTransform(scaleX: scale.width, y: scale.height))
            .concatenating(CGAffineTransform(translationX: -point.x, y: -point.y))
        return shape.path(in: rect).applying(turn)
    }
}

/// A shape transformed by an affine transform.
public struct TransformedShape<Content: Shape>: Animatable, Shape, Sendable {
    public typealias AnimatableData = Content.AnimatableData
    public var shape: Content
    public var transform: CGAffineTransform
    nonisolated public var animatableData: AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }
    public static var role: ShapeRole { .fill }
    public var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    public var _cornerRadius: CGFloat { -1 }
    public var _continuousCorners: Bool { false }
    public init(shape: Content, transform: CGAffineTransform) {
        self.shape = shape
        self.transform = transform
    }
    public func path(in rect: CGRect) -> Path { shape.path(in: rect).applying(transform) }
}

/// A type-erased shape.
public struct AnyShape: Animatable, Shape, Sendable {
    public typealias AnimatableData = _AnyAnimatableData
    let pathBuilder: @Sendable (CGRect) -> Path
    nonisolated public var animatableData: AnimatableData {
        get { _AnyAnimatableData() }
        set {}
    }
    public var _cornerRadius: CGFloat { -1 }
    public var _continuousCorners: Bool { false }
    public init<S: Shape>(_ shape: S) { pathBuilder = { shape.path(in: $0) } }
    public func path(in rect: CGRect) -> Path { pathBuilder(rect) }
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
}

/// A rounded rectangle whose corner styles are independent.
public struct ConcentricRectangle: Animatable, Shape, Sendable {
    public struct AnimatableData: AdditiveArithmetic, Equatable, VectorArithmetic, Sendable {
        public init() {}
        public static var zero: AnimatableData { AnimatableData() }
        public static func + (a: AnimatableData, b: AnimatableData) -> AnimatableData { a }
        public static func - (a: AnimatableData, b: AnimatableData) -> AnimatableData { a }
        public mutating func scale(by rhs: Double) {}
        public var magnitudeSquared: Double { 0 }
    }
    public var corners: RoundedRectangularShapeCorners
    public var animatableData = AnimatableData()
    public var _cornerRadius: CGFloat { corners.topLeading.radius }
    public var _continuousCorners: Bool { true }
    public init() { corners = .concentric }
    public init(corners: Edge.Corner.Style, isUniform: Bool = true) {
        self.corners = .init(all: corners)
    }
    public init(
        topLeadingCorner: Edge.Corner.Style = .fixed(0), topTrailingCorner: Edge.Corner.Style = .fixed(0),
        bottomLeadingCorner: Edge.Corner.Style = .fixed(0), bottomTrailingCorner: Edge.Corner.Style = .fixed(0)
    ) {
        corners = .init(
            topLeading: topLeadingCorner, topTrailing: topTrailingCorner, bottomLeading: bottomLeadingCorner,
            bottomTrailing: bottomTrailingCorner)
    }
    public init(
        uniformBottomCorners: Edge.Corner.Style = .fixed(0), topLeadingCorner: Edge.Corner.Style = .fixed(0),
        topTrailingCorner: Edge.Corner.Style = .fixed(0)
    ) {
        corners = .init(
            topLeading: topLeadingCorner, topTrailing: topTrailingCorner, bottomLeading: uniformBottomCorners,
            bottomTrailing: uniformBottomCorners)
    }
    public init(
        uniformLeadingCorners: Edge.Corner.Style = .fixed(0), topTrailingCorner: Edge.Corner.Style = .fixed(0),
        bottomTrailingCorner: Edge.Corner.Style = .fixed(0)
    ) {
        corners = .init(
            topLeading: uniformLeadingCorners, topTrailing: topTrailingCorner, bottomLeading: uniformLeadingCorners,
            bottomTrailing: bottomTrailingCorner)
    }
    public init(
        uniformTrailingCorners: Edge.Corner.Style = .fixed(0), topLeadingCorner: Edge.Corner.Style = .fixed(0),
        bottomLeadingCorner: Edge.Corner.Style = .fixed(0)
    ) {
        corners = .init(
            topLeading: topLeadingCorner, topTrailing: uniformTrailingCorners, bottomLeading: bottomLeadingCorner,
            bottomTrailing: uniformTrailingCorners)
    }
    public init(
        uniformLeadingCorners: Edge.Corner.Style = .fixed(0), uniformTrailingCorners: Edge.Corner.Style = .fixed(0)
    ) {
        corners = .init(
            topLeading: uniformLeadingCorners, topTrailing: uniformTrailingCorners,
            bottomLeading: uniformLeadingCorners,
            bottomTrailing: uniformTrailingCorners)
    }
    public init(
        uniformTopCorners: Edge.Corner.Style = .fixed(0), uniformBottomCorners: Edge.Corner.Style = .fixed(0)
    ) {
        corners = .init(
            topLeading: uniformTopCorners, topTrailing: uniformTopCorners, bottomLeading: uniformBottomCorners,
            bottomTrailing: uniformBottomCorners)
    }
    public init(
        uniformTopCorners: Edge.Corner.Style = .fixed(0), bottomLeadingCorner: Edge.Corner.Style = .fixed(0),
        bottomTrailingCorner: Edge.Corner.Style = .fixed(0)
    ) {
        corners = .init(
            topLeading: uniformTopCorners, topTrailing: uniformTopCorners, bottomLeading: bottomLeadingCorner,
            bottomTrailing: bottomTrailingCorner)
    }
    public func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: max(0, corners.topLeading.radius)).path(in: rect)
    }
}

/// A shape that matches the rounded corner of its container.
public struct ContainerRelativeShape: Animatable, InsettableShape, Sendable {
    public typealias AnimatableData = EmptyAnimatableData
    public var animatableData = EmptyAnimatableData()
    public var _cornerRadius: CGFloat { 8 }
    public var _continuousCorners: Bool { true }
    public init() {}
    public func path(in rect: CGRect) -> Path { RoundedRectangle(cornerRadius: 8).path(in: rect) }
    public func inset(by amount: CGFloat) -> some InsettableShape { self }
}

/// How a shape paints.
public enum ShapeRole: Equatable, Hashable, Sendable { case fill, stroke, separator }
