import CoreTransferable
import DeveloperToolsSupport
import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

extension Angle: Codable, Animatable {
    public typealias AnimatableData = Double
    public var animatableData: Double {
        get { radians }
        set { radians = newValue }
    }
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        radians = try container.decode(Double.self)
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(radians)
    }
}
extension CGSize: Animatable {
    public typealias AnimatableData = AnimatablePair<CGFloat, CGFloat>
    public var animatableData: AnimatableData {
        get { AnimatablePair(width, height) }
        set {
            width = newValue.first
            height = newValue.second
        }
    }
}
extension StrokeStyle: Animatable {
    public typealias AnimatableData = AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>
    public var animatableData: AnimatableData {
        get { AnimatablePair(lineWidth, AnimatablePair(miterLimit, dashPhase)) }
        set {
            lineWidth = newValue.first
            miterLimit = newValue.second.first
            dashPhase = newValue.second.second
        }
    }
}
extension RectangleCornerRadii: Animatable {
    public typealias AnimatableData = AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>>
    public var animatableData: AnimatableData {
        get { AnimatablePair(AnimatablePair(topLeading, bottomLeading), AnimatablePair(bottomTrailing, topTrailing)) }
        set {
            topLeading = newValue.first.first
            bottomLeading = newValue.first.second
            bottomTrailing = newValue.second.first
            topTrailing = newValue.second.second
        }
    }
    public subscript(corner: Edge.Corner) -> CGFloat {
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
}
extension RoundedRectangle: Animatable {
    public typealias AnimatableData = CGSize.AnimatableData
    nonisolated public var animatableData: AnimatableData {
        get { cornerSize.animatableData }
        set {
            self = RoundedRectangle(cornerSize: CGSize(width: newValue.first, height: newValue.second), style: style)
        }
    }
}
extension UnevenRoundedRectangle: Animatable {
    public typealias AnimatableData = RectangleCornerRadii.AnimatableData
    nonisolated public var animatableData: AnimatableData {
        get { cornerRadii.animatableData }
        set {
            var radii = cornerRadii
            radii.animatableData = newValue
            cornerRadii = radii
        }
    }
}

extension Capsule {
    public struct Corners: Equatable, Hashable, Sendable { public init() {} }
    public typealias InsetShape = Capsule
    public typealias AnimatableData = EmptyAnimatableData
    public func corners(in size: CGSize?) -> Corners? { nil }
    public func inset(by amount: CGFloat) -> Capsule { self }
}
extension Circle {
    public struct Corners: Equatable, Hashable, Sendable { public init() {} }
    public typealias InsetShape = Circle
    public typealias AnimatableData = EmptyAnimatableData
    public func corners(in size: CGSize?) -> Corners? { nil }
    public func inset(by amount: CGFloat) -> Circle { self }
}
extension Ellipse {
    public typealias InsetShape = Ellipse
    public typealias AnimatableData = EmptyAnimatableData
    public func inset(by amount: CGFloat) -> Ellipse { self }
}
extension Rectangle {
    public struct Corners: Equatable, Hashable, Sendable { public init() {} }
    public typealias InsetShape = Rectangle
    public typealias AnimatableData = EmptyAnimatableData
    public func corners(in size: CGSize?) -> Corners? { nil }
    public func inset(by amount: CGFloat) -> Rectangle { self }
}
extension RoundedRectangle {
    public struct Corners: Equatable, Hashable, Sendable { public init() {} }
    public typealias InsetShape = RoundedRectangle
    public func corners(in size: CGSize?) -> Corners? { nil }
    public func inset(by amount: CGFloat) -> RoundedRectangle { self }
}
extension UnevenRoundedRectangle {
    public struct Corners: Equatable, Hashable, Sendable { public init() {} }
    public typealias InsetShape = UnevenRoundedRectangle
    public func corners(in size: CGSize?) -> Corners? { nil }
    public func inset(by amount: CGFloat) -> UnevenRoundedRectangle { self }
}

extension ShapeStyle {
    public func resolve(in environment: EnvironmentValues) -> Resolved { fatalError("no resolved shape style") }
}
extension ShapeStyle where Self.Resolved == Never {
    public func resolve(in environment: EnvironmentValues) -> Never { fatalError("no resolved shape style") }
}
extension RadialGradient { public typealias Resolved = Never }
extension AngularGradient { public typealias Resolved = Never }
extension EllipticalGradient { public typealias Resolved = Never }
extension Gradient { public typealias Resolved = Never }
extension AnyGradient { public typealias Resolved = Never }
extension AnyShapeStyle { public typealias Resolved = Never }
extension HierarchicalShapeStyle { public typealias Resolved = Never }
public struct HierarchicalShapeStyleModifier<Base: ShapeStyle>: ShapeStyle {
    public typealias Resolved = Never
    let base: Base
    public init(_ base: Base) { self.base = base }
    public var _color: Color { base._color }
    public var _gradient: _Gradient? { base._gradient }
    public var _material: _MaterialKind? { base._material }
    public var _share: Double? { base._share }
}

extension Group {
    public init<T: View, U: View>(
        _ subviews: T, transform: @escaping (SubviewsCollection) -> U
    ) where Content == GroupElementsOfContent<T, U> {
        _ = transform(SubviewsCollection())
        self.init(content: { GroupElementsOfContent<T, U>() })
    }
    public init<T: View, U: View>(
        subviews view: T, @ViewBuilder transform: @escaping (SubviewsCollection) -> U
    ) where Content == GroupElementsOfContent<T, U> {
        _ = view
        _ = transform(SubviewsCollection())
        self.init(content: { GroupElementsOfContent<T, U>() })
    }
}
public struct _IgnoredByLayoutEffect<Content: GeometryEffect>: GeometryEffect {
    public typealias AnimatableData = Content.AnimatableData
    public var content: Content
    public var animatableData: Content.AnimatableData {
        get { content.animatableData }
        set { content.animatableData = newValue }
    }
    public init(_ content: Content) { self.content = content }
}
extension GeometryEffect {
    public func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform() }
    public func ignoredByLayout() -> _IgnoredByLayoutEffect<Self> { _IgnoredByLayoutEffect(self) }
}

extension HorizontalEdge.Set {
    public init(_ edge: HorizontalEdge) {
        switch edge {
        case .leading: self = .leading
        case .trailing: self = .trailing
        }
    }
}
extension VerticalEdge.Set {
    public init(_ edge: VerticalEdge) {
        switch edge {
        case .top: self = .top
        case .bottom: self = .bottom
        }
    }
}

public struct _ColorTransferRepresentation: TransferRepresentation { public init() {} }
public struct _ImageTransferRepresentation: TransferRepresentation { public init() {} }
extension Color: Transferable {
    public typealias Representation = _ColorTransferRepresentation
    public static var transferRepresentation: some TransferRepresentation { _ColorTransferRepresentation() }
}
extension Image: Transferable {
    public typealias Representation = _ImageTransferRepresentation
    public static var transferRepresentation: some TransferRepresentation { _ImageTransferRepresentation() }
}
extension Image {
    public init(_ resource: ImageResource) { self.init(systemName: resource.name) }
    public init(decorative name: String, variableValue: Double?, bundle: Bundle? = nil) {
        self.init(systemName: name)
    }
}

extension ColorScheme: CaseIterable {
    public typealias AllCases = [ColorScheme]
    public static var allCases: [ColorScheme] { [.light, .dark] }
}

extension SymbolVariants {
    public var fill: SymbolVariants { self }
    public var circle: SymbolVariants { self }
    public var square: SymbolVariants { self }
    public var rectangle: SymbolVariants { self }
    public var slash: SymbolVariants { self }
}

extension OverlayArrangementViewStyle {
    public func axes(_ axes: Axis.Set) -> OverlayArrangementViewStyle { self }
}

public struct PreferredColorSchemeKey: PreferenceKey {
    public typealias Value = ColorScheme?
    public static var defaultValue: ColorScheme? { nil }
    public static func reduce(value: inout ColorScheme?, nextValue: () -> ColorScheme?) {
        if let next = nextValue() { value = next }
    }
}

@propertyWrapper @MainActor public struct ScaledMetric<Value: BinaryFloatingPoint>: _LinkedDynamicProperty {
    public var wrappedValue: Value
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(wrappedValue: Value, relativeTo textStyle: Font.TextStyle) { self.wrappedValue = wrappedValue }
    func link(_ context: Context, name: String) {}
}

extension Scene {
    public func persistentSystemOverlays(_ visibility: Visibility) -> some Scene { self }
    public func transformEnvironment<T>(
        _ keyPath: WritableKeyPath<EnvironmentValues, T>, transform: @escaping (inout T) -> Void
    ) -> some Scene {
        self
    }
}
