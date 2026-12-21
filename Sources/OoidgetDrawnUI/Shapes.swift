public import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

public enum RoundedCornerStyle: Sendable { case circular, continuous }

/// An outline in the box it is given. The adapter draws rounded rectangles directly, and any other path through the draw
/// list.
public protocol Shape: Sendable, Animatable, View {
    func path(in rect: CGRect) -> Path
    /// The corner radius of a rounded rectangle, which the adapter draws without a path; negative for any other shape.
    var _cornerRadius: CGFloat { get }
    /// Whether that rounded rectangle's corners are Apple's continuous curve.
    var _continuousCorners: Bool { get }
}

extension Shape {
    public var body: _ShapeView<Self, ForegroundStyle> { _ShapeView(shape: self, style: ForegroundStyle()) }
}

public protocol InsettableShape: Shape {
    associatedtype InsetShape: InsettableShape
    func inset(by amount: CGFloat) -> Self.InsetShape
}

/// A shape as a view: filled with the style it is given, as large as it is offered.
public struct _ShapeView<Content: Shape, Style: ShapeStyle>: ShapeView, Primitive {
    public typealias Body = Never
    public var shape: Content
    public var style: Style
    public var fillStyle: FillStyle

    public init(shape: Content, style: Style, fillStyle: FillStyle = FillStyle()) {
        self.shape = shape
        self.style = style
        self.fillStyle = fillStyle
    }
    func nodes(_ context: Context) -> [Node] {
        if Style.self == ForegroundStyle.self {
            return [ShapeNode.filled(shape, nil, context, eoFill: fillStyle.isEOFilled)]
        }
        return PaintedShape(shape, style: AnyShapeStyle(style), eoFill: fillStyle.isEOFilled).nodes(context)
    }
}

extension ShapeStyle where Self: View, Self.Body == _ShapeView<Rectangle, Self> {
    public var body: _ShapeView<Rectangle, Self> {
        _ShapeView(shape: Rectangle(), style: self)
    }
}

public struct Rectangle: InsettableShape, RoundedRectangularShape {
    public init() {}
    public var _cornerRadius: CGFloat { 0 }
    public func path(in rect: CGRect) -> Path { Path(rect) }
}

public struct RoundedRectangle: InsettableShape, RoundedRectangularShape {
    public var cornerSize: CGSize
    public var style: RoundedCornerStyle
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

public struct Capsule: InsettableShape, RoundedRectangularShape {
    public var style: RoundedCornerStyle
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
    public static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) -> Self {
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

/// A colour as a view fills what it is offered.
extension Color: View, Primitive {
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
                shape: shape, radius: radius,
                style: style?.painted(context.environment.foreground) ?? context.environment.foreground, stroke: stroke,
                inset: inset,
                eoFill: eoFill, tint: context.environment.tint, mover: context.mover("shape"))
        ]
    }
}

/// A shape that is painted, and can be painted again: each time over the last.
public protocol ShapeView<Content>: View {
    associatedtype Content: Shape
    var shape: Content { get }
}

/// A shape filled, over what it was painted with before.
public struct FillShapeView<Content: Shape, Style: ShapeStyle, Background: View>: ShapeView, Primitive {
    public var shape: Content
    public var style: Style
    public var fillStyle: FillStyle
    public var background: Background
    public init(shape: Content, style: Style, fillStyle: FillStyle, background: Background) {
        self.shape = shape
        self.style = style
        self.fillStyle = fillStyle
        self.background = background
    }
    func nodes(_ context: Context) -> [Node] {
        PaintedShape(shape, style: AnyShapeStyle(style), eoFill: fillStyle.isEOFilled).over(background, context)
    }
}
/// A line along a shape's edge, over what it was painted with before.
public struct StrokeShapeView<Content: Shape, Style: ShapeStyle, Background: View>: ShapeView, Primitive {
    public var shape: Content
    public var style: Style
    public var strokeStyle: StrokeStyle
    public var isAntialiased: Bool
    public var background: Background
    public init(
        shape: Content, style: Style, strokeStyle: StrokeStyle, isAntialiased: Bool, background: Background
    ) {
        self.shape = shape
        self.style = style
        self.strokeStyle = strokeStyle
        self.isAntialiased = isAntialiased
        self.background = background
    }
    func nodes(_ context: Context) -> [Node] {
        PaintedShape(shape, style: AnyShapeStyle(style), stroke: strokeStyle).over(background, context)
    }
}
/// A line inside a shape's edge, over what it was painted with before.
public struct StrokeBorderShapeView<Content: InsettableShape, Style: ShapeStyle, Background: View>: ShapeView, Primitive
{
    public var shape: Content
    public var style: Style
    public var strokeStyle: StrokeStyle
    public var isAntialiased: Bool
    public var background: Background
    public init(
        shape: Content, style: Style, strokeStyle: StrokeStyle, isAntialiased: Bool, background: Background
    ) {
        self.shape = shape
        self.style = style
        self.strokeStyle = strokeStyle
        self.isAntialiased = isAntialiased
        self.background = background
    }
    func nodes(_ context: Context) -> [Node] {
        PaintedShape(shape, style: AnyShapeStyle(style), stroke: strokeStyle, inset: true).over(background, context)
    }
}
extension Shape {
    /// Its path where its box is. (A shape draws in a space of its own, whose start is its box's: a `Path` has its points
    /// there, whatever box it is given.)
    func placed(in rect: CGRect, inset: CGFloat = 0) -> Path {
        path(in: CGRect(origin: .zero, size: rect.size).insetBy(dx: inset, dy: inset))
            .offsetBy(dx: rect.minX, dy: rect.minY)
    }
}
extension PaintedShape {
    fileprivate func over(_ background: some View, _ context: Context) -> [Node] {
        if background is EmptyView { return nodes(context) }
        let under = context.child("under").resolve(background)
        guard !under.isEmpty, let own = nodes(context).first else { return nodes(context) }
        return [LayeredNode(own, ZStackNode(under, alignment: .center), above: false, alignment: .center)]
    }
}

extension ShapeView {
    public func fill<S: ShapeStyle>(_ style: S = .foreground, style fillStyle: FillStyle = FillStyle())
        -> FillShapeView<Content, S, Self>
    { FillShapeView(shape: shape, style: style, fillStyle: fillStyle, background: self) }
    public func stroke<S: ShapeStyle>(_ style: S, style strokeStyle: StrokeStyle, antialiased: Bool = true)
        -> StrokeShapeView<Content, S, Self>
    {
        StrokeShapeView(
            shape: shape, style: style, strokeStyle: strokeStyle, isAntialiased: antialiased, background: self)
    }
    public func stroke<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1, antialiased: Bool = true)
        -> StrokeShapeView<Content, S, Self>
    { stroke(style, style: StrokeStyle(lineWidth: lineWidth), antialiased: antialiased) }
}
extension ShapeView where Content: InsettableShape {
    public func strokeBorder<S: ShapeStyle>(
        _ style: S = .foreground, style strokeStyle: StrokeStyle, antialiased: Bool = true
    )
        -> StrokeBorderShapeView<Content, S, Self>
    {
        StrokeBorderShapeView(
            shape: shape, style: style, strokeStyle: strokeStyle, isAntialiased: antialiased, background: self)
    }
    public func strokeBorder<S: ShapeStyle>(_ style: S = .foreground, lineWidth: CGFloat = 1, antialiased: Bool = true)
        -> StrokeBorderShapeView<Content, S, Self>
    { strokeBorder(style, style: StrokeStyle(lineWidth: lineWidth), antialiased: antialiased) }
}

/// A shape's outline stroked into an outline that can be filled.
public struct _StrokedShape<S: Shape>: Shape {
    public var shape: S
    public var style: StrokeStyle
    public init(shape: S, style: StrokeStyle) {
        self.shape = shape
        self.style = style
    }
    public func path(in rect: CGRect) -> Path { shape.path(in: rect).strokedPath(style) }
    public static var role: ShapeRole { .stroke }
    public typealias AnimatableData = AnimatablePair<S.AnimatableData, StrokeStyle.AnimatableData>
    nonisolated public var animatableData: AnimatableData {
        get { AnimatablePair(shape.animatableData, style.animatableData) }
        set {
            shape.animatableData = newValue.first
            style.animatableData = newValue.second
        }
    }
}

extension Shape {
    public func fill<S: ShapeStyle>(_ content: S = .foreground, style fillStyle: FillStyle = FillStyle())
        -> _ShapeView<Self, S>
    {
        _ShapeView(shape: self, style: content, fillStyle: fillStyle)
    }
    @_disfavoredOverload public func fill<S: ShapeStyle>(_ content: S, style fillStyle: FillStyle = FillStyle())
        -> some View
    {
        _ShapeView(shape: self, style: content, fillStyle: fillStyle)
    }
    public func stroke<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1, antialiased: Bool = true)
        -> StrokeShapeView<Self, S, EmptyView>
    { stroke(style, style: StrokeStyle(lineWidth: lineWidth), antialiased: antialiased) }
    public func stroke<S: ShapeStyle>(_ style: S, style strokeStyle: StrokeStyle, antialiased: Bool = true)
        -> StrokeShapeView<Self, S, EmptyView>
    {
        StrokeShapeView(
            shape: self, style: style, strokeStyle: strokeStyle, isAntialiased: antialiased, background: EmptyView())
    }
    @_disfavoredOverload public func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> some View {
        stroke(content, lineWidth: lineWidth, antialiased: true)
    }
    @_disfavoredOverload public func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle) -> some View {
        stroke(content, style: style, antialiased: true)
    }
    public func stroke(style strokeStyle: StrokeStyle) -> some Shape {
        _StrokedShape(shape: self, style: strokeStyle)
    }
    public func stroke(lineWidth: CGFloat = 1) -> some Shape {
        stroke(style: StrokeStyle(lineWidth: lineWidth))
    }
}
extension InsettableShape {
    @_disfavoredOverload
    public func strokeBorder<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View {
        strokeBorder(style, style: StrokeStyle(lineWidth: lineWidth), antialiased: antialiased)
    }
    @_disfavoredOverload
    public func strokeBorder<S: ShapeStyle>(
        _ style: S, style strokeStyle: StrokeStyle, antialiased: Bool = true
    ) -> some View {
        StrokeBorderShapeView(
            shape: self, style: style, strokeStyle: strokeStyle, isAntialiased: antialiased, background: EmptyView())
    }
    public func strokeBorder<S: ShapeStyle>(_ style: S = .foreground, lineWidth: CGFloat = 1, antialiased: Bool = true)
        -> StrokeBorderShapeView<Self, S, EmptyView>
    { strokeBorder(style, style: StrokeStyle(lineWidth: lineWidth), antialiased: antialiased) }
    public func strokeBorder<S: ShapeStyle>(
        _ style: S = .foreground, style strokeStyle: StrokeStyle, antialiased: Bool = true
    )
        -> StrokeBorderShapeView<Self, S, EmptyView>
    {
        StrokeBorderShapeView(
            shape: self, style: style, strokeStyle: strokeStyle, isAntialiased: antialiased, background: EmptyView())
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
    static func filled(_ shape: some Shape, _ style: AnyShapeStyle?, _ context: Context, eoFill: Bool = false)
        -> ShapeNode
    {
        ShapeNode(
            shape: shape, radius: Double(shape._cornerRadius),
            style: style?.painted(context.environment.foreground) ?? context.environment.foreground,
            stroke: nil,
            inset: false, eoFill: eoFill, tint: context.environment.tint, mover: context.mover("shape"))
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
        if let mover, style._gradient == nil, style._material == nil {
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
        let outline = shape.placed(in: rect, inset: inset ? width / 2 : 0)
        canvas.paintPath(outline, style, stroke: stroke, eoFill: eoFill, tint: tint, in: rect)
    }
}

extension PaintCanvas {
    mutating func paint(
        _ rect: CGRect, _ style: AnyShapeStyle, radius: Double, continuous: Bool = false, line: Double? = nil,
        tint: Color? = nil
    ) {
        guard rect.width > 0, rect.height > 0 else { return }
        if let line {
            let paint = paint(style, in: rect, tint: tint, stretched: false)
            return border(rect, paint, radius: radius, continuous: continuous, width: line)
        }
        if let material = style._material {
            let outline = Outline(rect, radius: radius, continuous: continuous)
            return backdrop(outline, .material(material, dark: appearance._isDark))
        }
        let paint = paint(style, in: rect, tint: tint)
        if case .solid(let color) = paint, color.alpha <= 0 { return }
        painter.fill(.rounded(rect, radius, continuous: continuous), paint)
    }

    /// Whether an outline is an upright rectangle: of lines only, each along a side of its box.
    private static func isRectangle(_ outline: Path) -> Bool {
        let box = outline.boundingRect
        var (isOne, corners) = (true, 0)
        func look(_ element: Path.Element) {
            switch element {
            case .move(let p), .line(let p):
                corners += 1
                let isCorner = (p.x == box.minX || p.x == box.maxX) && (p.y == box.minY || p.y == box.maxY)
                isOne = isOne && isCorner
            case .closeSubpath: break
            default: isOne = false
            }
        }
        outline.forEach(look)
        return isOne && (4...5).contains(corners)
    }

    /// Any outline, filled or lined: a line is dashed, ended and joined as asked; a gradient runs over its box (`area`).
    mutating func paintPath(
        _ outline: Path, _ style: AnyShapeStyle, stroke: StrokeStyle?, eoFill: Bool, tint: Color?, in area: CGRect
    ) {
        guard !outline.isEmpty else { return }
        if stroke == nil, let material = style._material {
            var made = Outline(area, radius: 0)
            (made.radius, made.path) = (-1, ListPath(cgPath: outline.cgPath))
            made.path.evenOdd = eoFill
            return backdrop(made, .material(material, dark: appearance._isDark))
        }
        let paint = paint(style, in: area, tint: tint, stretched: stroke == nil && Self.isRectangle(outline))
        if case .solid(let color) = paint, color.alpha <= 0 { return }
        guard let stroke else {
            var shape = ListPath(cgPath: outline.cgPath)
            shape.evenOdd = eoFill
            return painter.fill(shape, paint)
        }
        guard stroke.lineWidth > 0 else { return }
        var along = outline.cgPath
        if !stroke.dash.isEmpty { along = along.copy(dashingWithPhase: stroke.dashPhase, lengths: stroke.dash) }
        painter.stroke(
            ListPath(cgPath: along), paint, width: Double(stroke.lineWidth),
            cap: Painter.Cap(rawValue: UInt8(stroke.lineCap.rawValue)) ?? .butt,
            join: Painter.Join(rawValue: UInt8(stroke.lineJoin.rawValue)) ?? .miter)
    }
}

public struct GeometryProxy {
    public let size: CGSize
    private let inScrollView: CGRect

    init(_ rect: CGRect, in scrollViews: [EnclosingScroll], shift: CGPoint = .zero) {
        size = rect.size
        // (a scroll view says where it is laid out; what moves around it moves both)
        let viewport = scrollViews.last?.viewport.origin ?? .zero
        inScrollView = rect.offsetBy(dx: -shift.x - viewport.x, dy: -shift.y - viewport.y)
    }

    /// The view's place in the nearest scroll view, which changes as that is scrolled; the window with none around.
    public func frame(in space: NamedCoordinateSpace) -> CGRect { inScrollView }
    @_disfavoredOverload public func frame(in coordinateSpace: CoordinateSpace) -> CGRect { inScrollView }
    public func frame(in coordinateSpace: some CoordinateSpaceProtocol) -> CGRect { inScrollView }
}

/// A view made of the size it is given, which is all it is offered.
public struct GeometryReader<Content: View>: Primitive {
    var _content: (GeometryProxy) -> Content
    public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) { self._content = content }
    func nodes(_ context: Context) -> [Node] {
        let size: @MainActor (Proposal, TextMeasuring) -> CGSize = { proposal, _ in
            CGSize(
                width: proposal.width.map { min($0, 100_000) } ?? 10,
                height: proposal.height.map { min($0, 100_000) } ?? 10)
        }
        return [
            DrawnNode(isOne: false, size) { rect, canvas in
                let graph = context.graph
                let outside = graph.makesPlaced
                graph.makesPlaced = true
                let node = context.child("geometry").single(
                    _content(GeometryProxy(rect, in: canvas.scrollViews, shift: canvas.shift)))
                node.placeAligned(in: rect, .topLeading, &canvas)
                graph.makesPlaced = outside
            }
        ]
    }
}
