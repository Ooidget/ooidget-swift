import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

extension VisualEffect {
    public func blendMode(_ mode: BlendMode) -> some VisualEffect { self }
    public func blur(radius: CGFloat, opaque: Bool = false) -> some VisualEffect { self }
    public func brightness(_ amount: Double) -> some VisualEffect { self }
    public func colorEffect(_ shader: Shader, isEnabled: Bool = true) -> some VisualEffect { self }
    public func contrast(_ amount: Double) -> some VisualEffect { self }
    public func distortionEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some VisualEffect
    {
        self
    }
    public func grayscale(_ amount: Double) -> some VisualEffect { self }
    public func hueRotation(_ angle: Angle) -> some VisualEffect { self }
    public func layerEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some VisualEffect {
        self
    }
    public func offset(_ offset: CGSize) -> some VisualEffect { self }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some VisualEffect { self }
    public func opacity(_ opacity: Double) -> some VisualEffect { self }
    public func rotation3DEffect(
        _ angle: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center,
        anchorZ: CGFloat = 0, perspective: CGFloat = 0
    ) -> some VisualEffect {
        self
    }
    public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some VisualEffect { self }
    public func saturation(_ amount: Double) -> some VisualEffect { self }
    public func scaleEffect(_ scale: CGFloat, anchor: UnitPoint = .center) -> some VisualEffect { self }
    public func scaleEffect(_ scale: CGSize, anchor: UnitPoint = .center) -> some VisualEffect { self }
    public func scaleEffect(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> some VisualEffect {
        self
    }
    public func transformEffect(_ transform: CGAffineTransform) -> some VisualEffect { self }
    public func transformEffect(_ transform: ProjectionTransform) -> some VisualEffect { self }
}

/// How the surroundings around a view are dimmed or tinted.
public struct SurroundingsEffect: Equatable, Sendable {
    var kind: Int
    var color = Color.black
    var intensity = 1.0
    public static var dark: SurroundingsEffect { .init(kind: 1) }
    public static var semiDark: SurroundingsEffect { .init(kind: 2) }
    public static var ultraDark: SurroundingsEffect { .init(kind: 3) }
    public static func dim(intensity: Double) -> SurroundingsEffect {
        var effect = SurroundingsEffect(kind: 4)
        effect.intensity = intensity
        return effect
    }
    public static func colorMultiply(_ color: Color) -> SurroundingsEffect {
        var effect = SurroundingsEffect(kind: 5)
        effect.color = color
        return effect
    }
}

extension Shape {
    public static var buttonBorder: ButtonBorderShape { .automatic }
    public static var containerRelative: ContainerRelativeShape { .init() }
    public static var textInputBorder: TextInputBorderShape { .automatic }
    public static var role: ShapeRole { .fill }
    public var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
    public func offset(_ offset: CGSize) -> OffsetShape<Self> {
        OffsetShape(shape: self, offset: offset)
    }
    public func offset(_ offset: CGPoint) -> OffsetShape<Self> {
        OffsetShape(shape: self, offset: CGSize(width: offset.x, height: offset.y))
    }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> OffsetShape<Self> {
        OffsetShape(shape: self, offset: CGSize(width: x, height: y))
    }
    public func rotation(_ angle: Angle, anchor: UnitPoint = .center) -> RotatedShape<Self> {
        RotatedShape(shape: self, angle: angle, anchor: anchor)
    }
    public func scale(_ scale: CGFloat, anchor: UnitPoint = .center) -> ScaledShape<Self> {
        ScaledShape(shape: self, scale: CGSize(width: scale, height: scale), anchor: anchor)
    }
    public func scale(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> ScaledShape<Self> {
        ScaledShape(shape: self, scale: CGSize(width: x, height: y), anchor: anchor)
    }
    public func transform(_ transform: CGAffineTransform) -> TransformedShape<Self> {
        TransformedShape(shape: self, transform: transform)
    }
    public func size(_ size: CGSize) -> some Shape { AnyShape(self) }
    public func size(_ size: CGSize, anchor: UnitPoint) -> some Shape { AnyShape(self) }
    public func size(width: CGFloat, height: CGFloat) -> some Shape { AnyShape(self) }
    public func size(width: CGFloat, height: CGFloat, anchor: UnitPoint) -> some Shape { AnyShape(self) }
    public func intersection<S: Shape>(_ other: S, eoFill: Bool = false) -> some Shape { AnyShape(self) }
    public func lineIntersection<S: Shape>(_ other: S, eoFill: Bool = false) -> some Shape { AnyShape(self) }
    public func lineSubtraction<S: Shape>(_ other: S, eoFill: Bool = false) -> some Shape { AnyShape(self) }
    public func subtracting<S: Shape>(_ other: S, eoFill: Bool = false) -> some Shape { AnyShape(self) }
    public func symmetricDifference<S: Shape>(_ other: S, eoFill: Bool = false) -> some Shape { AnyShape(self) }
    public func union<S: Shape>(_ other: S, eoFill: Bool = false) -> some Shape { AnyShape(self) }
    public func fill(style fillStyle: FillStyle = FillStyle()) -> some View {
        _ShapeView(shape: self, style: ForegroundStyle(), fillStyle: fillStyle)
    }
}
extension Shape where Self == Capsule {
    public static func capsule(style: RoundedCornerStyle) -> Self { Capsule(style: style) }
}
extension Shape where Self == RoundedRectangle {
    public static func rect(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) -> Self {
        RoundedRectangle(cornerSize: cornerSize, style: style)
    }
}
extension Shape where Self == UnevenRoundedRectangle {
    public static func rect(cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous)
        -> Self
    {
        UnevenRoundedRectangle(cornerRadii: cornerRadii, style: style)
    }
    public static func rect(
        topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0,
        topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous
    ) -> Self {
        UnevenRoundedRectangle(
            topLeadingRadius: topLeadingRadius, bottomLeadingRadius: bottomLeadingRadius,
            bottomTrailingRadius: bottomTrailingRadius, topTrailingRadius: topTrailingRadius, style: style)
    }
}
extension Shape where Self == ConcentricRectangle {
    public static func rect(corners: Edge.Corner.Style, isUniform: Bool = false) -> Self {
        ConcentricRectangle(corners: corners, isUniform: isUniform)
    }
    public static func rect(
        topLeadingCorner: Edge.Corner.Style, topTrailingCorner: Edge.Corner.Style,
        bottomLeadingCorner: Edge.Corner.Style, bottomTrailingCorner: Edge.Corner.Style
    ) -> Self {
        ConcentricRectangle(
            topLeadingCorner: topLeadingCorner, topTrailingCorner: topTrailingCorner,
            bottomLeadingCorner: bottomLeadingCorner, bottomTrailingCorner: bottomTrailingCorner)
    }
    public static func rect(
        uniformBottomCorners: Edge.Corner.Style, topLeadingCorner: Edge.Corner.Style,
        topTrailingCorner: Edge.Corner.Style
    ) -> Self {
        ConcentricRectangle(
            uniformBottomCorners: uniformBottomCorners, topLeadingCorner: topLeadingCorner,
            topTrailingCorner: topTrailingCorner)
    }
    public static func rect(
        uniformLeadingCorners: Edge.Corner.Style, topTrailingCorner: Edge.Corner.Style,
        bottomTrailingCorner: Edge.Corner.Style
    ) -> Self {
        ConcentricRectangle(
            uniformLeadingCorners: uniformLeadingCorners, topTrailingCorner: topTrailingCorner,
            bottomTrailingCorner: bottomTrailingCorner)
    }
    public static func rect(
        uniformLeadingCorners: Edge.Corner.Style, uniformTrailingCorners: Edge.Corner.Style
    ) -> Self {
        ConcentricRectangle(
            uniformLeadingCorners: uniformLeadingCorners, uniformTrailingCorners: uniformTrailingCorners)
    }
    public static func rect(
        uniformTopCorners: Edge.Corner.Style, uniformBottomCorners: Edge.Corner.Style
    ) -> Self {
        ConcentricRectangle(uniformTopCorners: uniformTopCorners, uniformBottomCorners: uniformBottomCorners)
    }
    public static func rect(
        uniformTopCorners: Edge.Corner.Style, bottomLeadingCorner: Edge.Corner.Style,
        bottomTrailingCorner: Edge.Corner.Style
    ) -> Self {
        ConcentricRectangle(
            uniformTopCorners: uniformTopCorners, bottomLeadingCorner: bottomLeadingCorner,
            bottomTrailingCorner: bottomTrailingCorner)
    }
    public static func rect(
        uniformTrailingCorners: Edge.Corner.Style, topLeadingCorner: Edge.Corner.Style,
        bottomLeadingCorner: Edge.Corner.Style
    ) -> Self {
        ConcentricRectangle(
            uniformTrailingCorners: uniformTrailingCorners, topLeadingCorner: topLeadingCorner,
            bottomLeadingCorner: bottomLeadingCorner)
    }
}

extension Path: Animatable {
    public typealias AnimatableData = EmptyAnimatableData
    nonisolated public var animatableData: EmptyAnimatableData {
        get { EmptyAnimatableData() }
        set {}
    }
    nonisolated public var description: String { "Path" }
    public func normalized(eoFill: Bool = false) -> Path { self }
    public func intersection(_ other: Path, eoFill: Bool = false) -> Path { self }
    public func lineIntersection(_ other: Path, eoFill: Bool = false) -> Path { self }
    public func lineSubtraction(_ other: Path, eoFill: Bool = false) -> Path { self }
    public func subtracting(_ other: Path, eoFill: Bool = false) -> Path { self }
    public func symmetricDifference(_ other: Path, eoFill: Bool = false) -> Path { self }
    public func union(_ other: Path, eoFill: Bool = false) -> Path {
        var copy = self
        copy.addPath(other)
        return copy
    }
    public mutating func addRoundedRect(
        in rect: CGRect, cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous,
        transform: CGAffineTransform = .identity
    ) {
        addRoundedRect(
            in: rect, cornerSize: CGSize(width: cornerRadii.topLeading, height: cornerRadii.topLeading), style: style,
            transform: transform)
    }
    public mutating func addArc(
        tangent1End: CGPoint, tangent2End: CGPoint, radius: CGFloat, transform: CGAffineTransform = .identity
    ) {
        if currentPoint == nil { move(to: tangent1End) } else { addLine(to: tangent1End) }
    }
}

extension Color {
    public var cgColor: CGColor? {
        let rgba = resolve(.currentDrawing, tint: nil)
        return CGColor(red: rgba.red, green: rgba.green, blue: rgba.blue, alpha: rgba.alpha)
    }
    public var description: String { "Color" }
    public init(_ name: String, bundle: Bundle? = nil) {
        self.init(nsColor: NSColor.labelColor)
    }
    public init(cgColor: CGColor) {
        let parts = cgColor.components ?? [0, 0, 0, 1]
        if parts.count == 2 {
            self.init(red: Double(parts[0]), green: Double(parts[0]), blue: Double(parts[0]), opacity: Double(parts[1]))
        } else {
            self.init(red: Double(parts[0]), green: Double(parts[1]), blue: Double(parts[2]), opacity: Double(parts[3]))
        }
    }
    public func mix(with other: Color, by amount: Double, in colorSpace: Gradient.ColorSpace = .device) -> Color {
        let a = resolve(.currentDrawing, tint: nil)
        let b = other.resolve(.currentDrawing, tint: nil)
        let t = max(0, min(1, amount))
        return Color(
            red: a.red + (b.red - a.red) * t, green: a.green + (b.green - a.green) * t,
            blue: a.blue + (b.blue - a.blue) * t, opacity: a.alpha + (b.alpha - a.alpha) * t)
    }
    public func exposureAdjust(_ stops: Double) -> Color {
        let rgba = resolve(.currentDrawing, tint: nil)
        let factor = pow(2, stops)
        return Color(
            red: rgba.red * factor, green: rgba.green * factor, blue: rgba.blue * factor, opacity: rgba.alpha)
    }
    public func headroom(_ headroom: Double?) -> Color { self }
    public func resolve(in environment: EnvironmentValues) -> Color.Resolved {
        let rgba = resolve(.currentDrawing, tint: nil)
        return Color.Resolved(
            red: Float(rgba.red), green: Float(rgba.green), blue: Float(rgba.blue), opacity: Float(rgba.alpha))
    }
    public func resolveHDR(in environment: EnvironmentValues) -> Color.ResolvedHDR {
        Color.ResolvedHDR(resolve(in: environment))
    }
}
