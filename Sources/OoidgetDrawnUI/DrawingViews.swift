import Foundation
import OoidgetCoreGraphics

/// A visual effect applied to a view.
public protocol VisualEffect: Animatable {}
/// A visual effect that changes nothing.
public struct EmptyVisualEffect: VisualEffect, Sendable {
    public typealias AnimatableData = EmptyAnimatableData
    public var animatableData = EmptyAnimatableData()
    public init() {}
}
/// An effect that transforms how a view is drawn.
nonisolated public protocol GeometryEffect: Animatable, ViewModifier where Self.Body == Never {}

extension View {
    public func allowedDynamicRange(_ range: Image.DynamicRange?) -> some View { environment(changing: { _ in }) }
    @_disfavoredOverload public func background<B: View>(_ background: B, alignment: Alignment = .center)
        -> some View
    {
        wrapped { node, context in
            LayeredNode(
                node, layer(context.child("background").resolve(background)), above: false,
                alignment: alignment)
        }
    }
    public func background(ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View {
        background(Color.clear, ignoresSafeAreaEdges: edges)
    }
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View {
        background(style)
    }
    public func background<S: Shape>(in shape: S, fillStyle: FillStyle = FillStyle()) -> some View {
        background(Color.clear, in: shape, fillStyle: fillStyle)
    }
    public func background<S: InsettableShape>(in shape: S, fillStyle: FillStyle = FillStyle()) -> some View {
        background(Color.clear, in: shape, fillStyle: fillStyle)
    }
    public func background<S: ShapeStyle, T: InsettableShape>(
        _ style: S, in shape: T, fillStyle: FillStyle = FillStyle()
    ) -> some View {
        self
    }
    public func background<S: ShapeStyle, T: Shape>(
        _ style: S, in shape: T, fillStyle: FillStyle = FillStyle()
    ) -> some View {
        self
    }
    public func backgroundStyle<S: ShapeStyle>(_ style: S) -> some View {
        environment(changing: { $0.backgroundStyle = AnyShapeStyle(style) })
    }
    public func backgroundPreferenceValue<T: PreferenceKey, B: View>(
        _ key: T.Type, alignment: Alignment = .center, @ViewBuilder _ transform: @escaping (T.Value) -> B
    ) -> some View {
        self
    }
    public func backgroundPreferenceValue<T: PreferenceKey, B: View>(
        _ key: T.Type = T.self, @ViewBuilder _ transform: @escaping (T.Value) -> B
    ) -> some View {
        self
    }
    public func overlayPreferenceValue<T: PreferenceKey, B: View>(
        _ key: T.Type, alignment: Alignment = .center, @ViewBuilder _ transform: @escaping (T.Value) -> B
    ) -> some View {
        self
    }
    public func overlayPreferenceValue<T: PreferenceKey, B: View>(
        _ key: T.Type = T.self, @ViewBuilder _ transform: @escaping (T.Value) -> B
    ) -> some View {
        self
    }
    public func transformPreference<T: PreferenceKey>(
        _ key: T.Type = T.self, _ transform: @escaping (inout T.Value) -> Void
    )
        -> some View
    {
        self
    }
    public func transformAnchorPreference<T: PreferenceKey, U>(
        key: T.Type = T.self, value: Anchor<U>.Source, transform: @escaping (inout T.Value, Anchor<U>) -> Void
    ) -> some View {
        self
    }
    public func colorEffect(_ shader: Shader, isEnabled: Bool = true) -> some View { self }
    public func distortionEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View {
        self
    }
    public func layerEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View { self }
    public func projectionEffect(_ transform: ProjectionTransform) -> some View { self }
    public func transformEffect(_ transform: CGAffineTransform) -> some View { self }
    public func drawingGroup(opaque: Bool = false, colorMode: ColorRenderingMode = .nonLinear) -> some View { self }
    public func visualEffect<T: VisualEffect>(_ effect: (EmptyVisualEffect, GeometryProxy) -> T) -> some View { self }
    public func containerCornerOffset(_ edges: Edge.Set, sizeToFit: Bool = false) -> some View { self }
    public func containerShape<S: InsettableShape>(_ shape: S) -> some View { self }
    public func containerShape<S: RoundedRectangularShape>(_ shape: S) -> some View { self }
    public func foregroundStyle<S1: ShapeStyle, S2: ShapeStyle>(_ primary: S1, _ secondary: S2) -> some View {
        foregroundStyle(primary)
    }
    public func foregroundStyle<S1: ShapeStyle, S2: ShapeStyle, S3: ShapeStyle>(
        _ primary: S1, _ secondary: S2, _ tertiary: S3
    ) -> some View {
        foregroundStyle(primary)
    }
    public func colorScheme(_ scheme: ColorScheme) -> some View {
        environment(changing: { $0.colorScheme = scheme })
    }
    public func preferredColorScheme(_ scheme: ColorScheme?) -> some View {
        environment(changing: { if let scheme { $0.colorScheme = scheme } })
    }
    public func persistentSystemOverlays(_ visibility: Visibility) -> some View { self }
    public func symbolVariant(_ variant: SymbolVariants) -> some View {
        environment(changing: { $0.symbolVariants = variant })
    }
    public func symbolColorRenderingMode(_ mode: SymbolColorRenderingMode?) -> some View {
        environment(changing: { $0.symbolColorRenderingMode = mode })
    }
    public func overlayArrangementEdge(_ edge: HorizontalEdge?) -> some View { self }
    public func overlayArrangementEdge(_ edge: VerticalEdge?) -> some View { self }
    public func transformEnvironment<T>(
        _ keyPath: WritableKeyPath<EnvironmentValues, T>, transform: @escaping (inout T) -> Void
    )
        -> some View
    {
        environment(changing: { transform(&$0[keyPath: keyPath]) })
    }
}
