public import Foundation

public enum RoundedCornerStyle: Sendable { case circular, continuous }

/// An outline; the adapter's are rectangles with circular corners.
public protocol Shape: Sendable, View where Body == Never {
    var _cornerRadius: CGFloat { get }
}

public protocol InsettableShape: Shape {}

public struct Rectangle: InsettableShape, Primitive {
    public init() {}
    public var _cornerRadius: CGFloat { 0 }
    func nodes(_ context: Context) -> [Node] { [ShapeNode.filled(self, nil, context)] }
}

public struct RoundedRectangle: InsettableShape, Primitive {
    public let _cornerRadius: CGFloat
    public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .circular) { _cornerRadius = cornerRadius }
    func nodes(_ context: Context) -> [Node] { [ShapeNode.filled(self, nil, context)] }
}

public struct Capsule: InsettableShape, Primitive {
    public init() {}
    public var _cornerRadius: CGFloat { 100_000 }
    func nodes(_ context: Context) -> [Node] { [ShapeNode.filled(self, nil, context)] }
}

extension Shape where Self == Rectangle {
    public static var rect: Rectangle { Rectangle() }
}
extension Shape where Self == RoundedRectangle {
    public static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .circular) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius)
    }
}
extension Shape where Self == Capsule {
    public static var capsule: Capsule { Capsule() }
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
    let radius: Double
    let style: AnyShapeStyle?
    var line: Double?
    func nodes(_ context: Context) -> [Node] {
        [
            ShapeNode(
                radius: radius, style: style ?? context.environment.foreground, line: line,
                tint: context.environment.tint)
        ]
    }
}

extension Shape {
    public func fill<S: ShapeStyle>(_ style: S) -> some View {
        PaintedShape(radius: Double(_cornerRadius), style: AnyShapeStyle(style))
    }
    public func stroke<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1) -> some View {
        PaintedShape(radius: Double(_cornerRadius), style: AnyShapeStyle(style), line: Double(lineWidth))
    }
}
extension InsettableShape {
    public func strokeBorder<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1) -> some View {
        PaintedShape(radius: Double(_cornerRadius), style: AnyShapeStyle(style), line: Double(lineWidth))
    }
}

final class ShapeNode: Node {
    let radius: Double
    let style: AnyShapeStyle?
    let line: Double?
    let tint: Color?
    init(radius: Double, style: AnyShapeStyle?, line: Double?, tint: Color?) {
        self.radius = radius
        self.style = style
        self.line = line
        self.tint = tint
    }
    static func filled(_ shape: some Shape, _ style: AnyShapeStyle?, _ context: Context) -> ShapeNode {
        ShapeNode(
            radius: Double(shape._cornerRadius), style: style ?? context.environment.foreground, line: nil,
            tint: context.environment.tint)
    }
    // (a shape's ideal size, where nothing is offered, is ten points)
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(
            width: proposal.width.map { $0.isFinite ? $0 : .infinity } ?? 10,
            height: proposal.height.map { $0.isFinite ? $0 : .infinity } ?? 10)
    }
    override func place(_ rect: CGRect, _ canvas: inout Canvas) {
        canvas.paint(rect, style ?? AnyShapeStyle(Color.primary), radius: radius, line: line, tint: tint)
    }
}

extension Canvas {
    mutating func paint(_ rect: CGRect, _ style: AnyShapeStyle, radius: Double, line: Double? = nil, tint: Color? = nil)
    {
        guard rect.width > 0, rect.height > 0 else { return }
        if let line { return border(rect, rgba(style._color, tint: tint), radius: radius, width: line) }
        guard let gradient = style._gradient else { return fill(rect, rgba(style._color, tint: tint), radius: radius) }
        func point(_ unit: UnitPoint) -> CGPoint {
            CGPoint(
                x: Double(rect.minX) + unit.x * Double(rect.width), y: Double(rect.minY) + unit.y * Double(rect.height))
        }
        painter.fill(
            .rounded(rect, radius), from: point(gradient.start), to: point(gradient.end),
            stops: gradient.stops.map { (Double($0.location), rgba($0.color, tint: tint)) })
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
            DrawnNode(size) { rect, canvas in
                context.child("geometry").single(content(GeometryProxy(size: rect.size)))
                    .placeAligned(in: rect, .topLeading, &canvas)
            }
        ]
    }
}
