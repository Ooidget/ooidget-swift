public import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

public enum RoundedCornerStyle: Sendable { case circular, continuous }

/// An outline in the box it is given. The adapter draws rounded rectangles directly, and any other path through the draw
/// list.
public protocol Shape: Sendable, View {
    func path(in rect: CGRect) -> Path
    /// The corner radius of a rounded rectangle, which the adapter draws without a path; negative for any other shape.
    var _cornerRadius: CGFloat { get }
    /// Whether that rounded rectangle's corners are Apple's continuous curve.
    var _continuousCorners: Bool { get }
}

extension Shape {
    public var body: _ShapeView<Self> { _ShapeView(shape: self) }
}

public protocol InsettableShape: Shape {}

/// A shape as a view: filled with what the environment says, as large as it is offered.
public struct _ShapeView<S: Shape>: Primitive {
    let shape: S
    func nodes(_ context: Context) -> [Node] { [ShapeNode.filled(shape, nil, context)] }
}

public struct Rectangle: InsettableShape {
    public init() {}
    public var _cornerRadius: CGFloat { 0 }
    public func path(in rect: CGRect) -> Path { Path(rect) }
}

public struct RoundedRectangle: InsettableShape {
    public let cornerSize: CGSize
    public let style: RoundedCornerStyle
    public var _cornerRadius: CGFloat { cornerSize.width }
    public var _continuousCorners: Bool { style == .continuous }
    public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {
        cornerSize = CGSize(width: cornerRadius, height: cornerRadius)
        self.style = style
    }
    public init(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) {
        self.cornerSize = cornerSize
        self.style = style
    }
    public func path(in rect: CGRect) -> Path { Path(roundedRect: rect, cornerSize: cornerSize, style: style) }
}

public struct Capsule: InsettableShape {
    public let style: RoundedCornerStyle
    public init(style: RoundedCornerStyle = .continuous) { self.style = style }
    public var _cornerRadius: CGFloat { 100_000 }
    public func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        return Path(roundedRect: rect, cornerSize: CGSize(width: radius, height: radius), style: style)
    }
}

extension Shape where Self == Rectangle {
    public static var rect: Rectangle { Rectangle() }
}
extension Shape where Self == RoundedRectangle {
    public static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: style)
    }
}
extension Shape where Self == Capsule {
    public static var capsule: Capsule { Capsule() }
}
extension Shape where Self == Circle {
    public static var circle: Circle { Circle() }
}
extension Shape where Self == Ellipse {
    public static var ellipse: Ellipse { Ellipse() }
}

/// A colour or a gradient as a view fills what it is offered.
extension Color: View, Primitive {
    func nodes(_ context: Context) -> [Node] {
        PaintedShape(radius: 0, style: AnyShapeStyle(self)).nodes(context)
    }
}
extension LinearGradient: View, Primitive {
    func nodes(_ context: Context) -> [Node] {
        PaintedShape(radius: 0, style: AnyShapeStyle(self)).nodes(context)
    }
}

/// A shape painted or outlined: as large as it is offered.
struct PaintedShape: Primitive {
    let shape: (any Shape)?
    let radius: Double
    let style: AnyShapeStyle?
    var stroke: StrokeStyle?
    /// Whether the line is drawn inside the shape's edge (`strokeBorder`) rather than along it (`stroke`).
    var inset = false
    var eoFill = false

    init(radius: Double, style: AnyShapeStyle?, line: Double? = nil) {
        shape = nil
        self.radius = radius
        self.style = style
        stroke = line.map { StrokeStyle(lineWidth: CGFloat($0)) }
        inset = true
    }

    init(
        _ shape: some Shape, style: AnyShapeStyle?, stroke: StrokeStyle? = nil, inset: Bool = false,
        eoFill: Bool = false
    ) {
        self.shape = shape
        radius = Double(shape._cornerRadius)
        self.style = style
        self.stroke = stroke
        self.inset = inset
        self.eoFill = eoFill
    }

    func nodes(_ context: Context) -> [Node] {
        [
            ShapeNode(
                shape: shape, radius: radius, style: style ?? context.environment.foreground, stroke: stroke,
                inset: inset,
                eoFill: eoFill, tint: context.environment.tint, mover: context.mover("shape"))
        ]
    }
}

extension Shape {
    public func fill<S: ShapeStyle>(_ style: S, style fillStyle: FillStyle = FillStyle()) -> some View {
        PaintedShape(self, style: AnyShapeStyle(style), eoFill: fillStyle.isEOFilled)
    }
    public func stroke<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1) -> some View {
        PaintedShape(self, style: AnyShapeStyle(style), stroke: StrokeStyle(lineWidth: lineWidth))
    }
    public func stroke<S: ShapeStyle>(_ style: S, style strokeStyle: StrokeStyle) -> some View {
        PaintedShape(self, style: AnyShapeStyle(style), stroke: strokeStyle)
    }
    public func stroke(style strokeStyle: StrokeStyle) -> some View {
        PaintedShape(self, style: nil, stroke: strokeStyle)
    }
    public func stroke(lineWidth: CGFloat = 1) -> some View {
        PaintedShape(self, style: nil, stroke: StrokeStyle(lineWidth: lineWidth))
    }
}
extension InsettableShape {
    public func strokeBorder<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1) -> some View {
        PaintedShape(self, style: AnyShapeStyle(style), stroke: StrokeStyle(lineWidth: lineWidth), inset: true)
    }
    public func strokeBorder<S: ShapeStyle>(_ style: S, style strokeStyle: StrokeStyle) -> some View {
        PaintedShape(self, style: AnyShapeStyle(style), stroke: strokeStyle, inset: true)
    }
    public func strokeBorder(style strokeStyle: StrokeStyle) -> some View {
        PaintedShape(self, style: nil, stroke: strokeStyle, inset: true)
    }
}

final class ShapeNode: Node {
    let shape: (any Shape)?
    let radius: Double
    let style: AnyShapeStyle?
    let stroke: StrokeStyle?
    let inset: Bool
    let eoFill: Bool
    let tint: Color?
    /// What a change of its colour goes by.
    let mover: Mover?
    init(
        shape: (any Shape)?, radius: Double, style: AnyShapeStyle?, stroke: StrokeStyle?, inset: Bool, eoFill: Bool,
        tint: Color?, mover: Mover? = nil
    ) {
        self.shape = shape
        self.radius = radius
        self.style = style
        self.stroke = stroke
        self.inset = inset
        self.eoFill = eoFill
        self.tint = tint
        self.mover = mover
    }
    static func filled(_ shape: some Shape, _ style: AnyShapeStyle?, _ context: Context) -> ShapeNode {
        ShapeNode(
            shape: shape, radius: Double(shape._cornerRadius), style: style ?? context.environment.foreground,
            stroke: nil,
            inset: false, eoFill: false, tint: context.environment.tint, mover: context.mover("shape"))
    }
    // (a shape's ideal size, where nothing is offered, is ten points)
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(
            width: proposal.width.map { $0.isFinite ? $0 : .infinity } ?? 10,
            height: proposal.height.map { $0.isFinite ? $0 : .infinity } ?? 10)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        var style = style ?? AnyShapeStyle(Color.primary)
        let rect = mover?.frame(rect) ?? rect
        guard rect.width > 0, rect.height > 0 else { return }
        if let mover, style._gradient == nil, style._material == nil, style._radial == nil {
            style = AnyShapeStyle(Color(mover.color(canvas.rgba(style._color, tint: tint))))
        }
        guard let shape else {
            // (a rounded rectangle with no shape kept: what `PaintedShape(radius:...)` makes)
            canvas.paint(rect, style, radius: radius, line: stroke.map { Double($0.lineWidth) }, tint: tint)
            return
        }
        let plain = stroke.map { $0.dash.isEmpty && $0.lineCap == .butt && $0.lineJoin == .miter } ?? true
        if shape._cornerRadius >= 0, stroke == nil || (inset && plain) {
            // (a rounded rectangle, filled or lined inside its edge: drawn as one without a path)
            canvas.paint(
                rect, style, radius: radius, continuous: shape._continuousCorners,
                line: stroke.map { Double($0.lineWidth) }, tint: tint)
            return
        }
        let width = Double(stroke?.lineWidth ?? 0)
        let outline = shape.path(in: inset ? rect.insetBy(dx: width / 2, dy: width / 2) : rect)
        canvas.paintPath(outline, style, stroke: stroke, eoFill: eoFill, tint: tint, in: rect)
    }
}

extension PaintCanvas {
    mutating func paint(
        _ rect: CGRect, _ style: AnyShapeStyle, radius: Double, continuous: Bool = false, line: Double? = nil,
        tint: Color? = nil
    ) {
        guard rect.width > 0, rect.height > 0 else { return }
        let color = rgba(style._color, tint: tint)
        if let line { return border(rect, color, radius: radius, continuous: continuous, width: line) }
        if let material = style._material {
            let outline = Outline(rect, radius: radius, continuous: continuous)
            return backdrop(outline, .material(material, dark: appearance._isDark))
        }
        if let radial = style._radial {
            return paintRadial(.rounded(rect, radius, continuous: continuous), radial, in: rect, tint: tint)
        }
        guard let gradient = style._gradient else {
            return fill(rect, color, radius: radius, continuous: continuous)
        }
        func point(_ unit: UnitPoint) -> CGPoint {
            CGPoint(
                x: Double(rect.minX) + unit.x * Double(rect.width), y: Double(rect.minY) + unit.y * Double(rect.height))
        }
        painter.fill(
            .rounded(rect, radius, continuous: continuous), from: point(gradient.start), to: point(gradient.end),
            stops: perceptual(gradient.stops, tint: tint))
    }

    /// A SwiftUI gradient's stops, blended as SwiftUI does: in Oklab (the host's blending, and Core Graphics', is in the
    /// colours' numbers).
    private func perceptual(_ stops: [Gradient.Stop], tint: Color?) -> [(Double, _RGBA)] {
        Perceptual.stops(stops.map { (Double($0.location), rgba($0.color, tint: tint)) })
    }

    /// A gradient out from a point over an outline: the host's runs from the point, so the stops are moved out to
    /// start at `startRadius`.
    mutating func paintRadial(_ shape: ListPath, _ gradient: RadialGradient, in area: CGRect, tint: Color?) {
        let end = max(Double(gradient.endRadius), 0.001)
        let start = min(max(Double(gradient.startRadius), 0), end)
        let center = CGPoint(
            x: Double(area.minX) + gradient.center.x * Double(area.width),
            y: Double(area.minY) + gradient.center.y * Double(area.height))
        painter.fill(
            shape, centre: center, radius: end,
            stops: Perceptual.stops(
                gradient.stops.map {
                    ((start + Double($0.location) * (end - start)) / end, rgba($0.color, tint: tint))
                }))
    }

    /// Any outline, filled or lined: a line is dashed, ended and joined as asked; a gradient fills along its box (`area`).
    mutating func paintPath(
        _ outline: Path, _ style: AnyShapeStyle, stroke: StrokeStyle?, eoFill: Bool, tint: Color?, in area: CGRect
    ) {
        guard !outline.isEmpty else { return }
        if let stroke {
            guard stroke.lineWidth > 0 else { return }
            let color = rgba(style._color, tint: tint)
            guard color.alpha > 0 else { return }
            var along = outline.cgPath
            if !stroke.dash.isEmpty { along = along.copy(dashingWithPhase: stroke.dashPhase, lengths: stroke.dash) }
            painter.stroke(
                ListPath(cgPath: along), color, width: Double(stroke.lineWidth),
                cap: Painter.Cap(rawValue: UInt8(stroke.lineCap.rawValue)) ?? .butt,
                join: Painter.Join(rawValue: UInt8(stroke.lineJoin.rawValue)) ?? .miter)
            return
        }
        var shape = ListPath(cgPath: outline.cgPath)
        shape.evenOdd = eoFill
        if let material = style._material {
            var made = Outline(area, radius: 0)
            (made.radius, made.path) = (-1, shape)
            return backdrop(made, .material(material, dark: appearance._isDark))
        }
        if let radial = style._radial { return paintRadial(shape, radial, in: area, tint: tint) }
        guard let gradient = style._gradient else {
            let color = rgba(style._color, tint: tint)
            if color.alpha > 0 { painter.fill(shape, color) }
            return
        }
        func point(_ unit: UnitPoint) -> CGPoint {
            CGPoint(
                x: Double(area.minX) + unit.x * Double(area.width), y: Double(area.minY) + unit.y * Double(area.height))
        }
        painter.fill(
            shape, from: point(gradient.start), to: point(gradient.end),
            stops: perceptual(gradient.stops, tint: tint))
    }
}

public struct GeometryProxy {
    public let size: CGSize
}

/// A view made of the size it is given, which is all it is offered.
public struct GeometryReader<Content: View>: Primitive {
    let content: (GeometryProxy) -> Content
    public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) { self.content = content }
    func nodes(_ context: Context) -> [Node] {
        let size: @MainActor (Proposal, TextMeasuring) -> CGSize = { proposal, _ in
            CGSize(
                width: proposal.width.map { min($0, 100_000) } ?? 10,
                height: proposal.height.map { min($0, 100_000) } ?? 10)
        }
        return [
            DrawnNode(isOne: false, size) { rect, canvas in
                context.child("geometry").single(content(GeometryProxy(size: rect.size)))
                    .placeAligned(in: rect, .topLeading, &canvas)
            }
        ]
    }
}
