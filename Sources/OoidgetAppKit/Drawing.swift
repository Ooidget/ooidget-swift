public import Foundation

public enum CGLineCap: Int32, Sendable { case butt, round, square }
public enum CGLineJoin: Int32, Sendable { case miter, round, bevel }

/// Core Graphics' context as far as outlines go: a state of colours, line and transform over a draw list. Colours are
/// set through AppKit (`NSColor.set`), as there is no `CGColor` here yet.
@MainActor public final class CGContext {
    /// x' = a x + c y + tx, y' = b x + d y + ty.
    package typealias Matrix = (a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double)

    private struct State {
        var matrix: Matrix = (1, 0, 0, 1, 0, 0)
        var fill = _RGBA(0, 0, 0)
        var stroke = _RGBA(0, 0, 0)
        var lineWidth = 1.0
        var cap = Painter.Cap.butt
        var join = Painter.Join.miter
        var clips = 0
    }

    private var state = State()
    private var saved: [State] = []
    private var path = Path()
    package var painter: Painter

    package init(painter: Painter = Painter()) { self.painter = painter }

    public func saveGState() { saved.append(state) }

    /// How many states are saved: a view's drawing is held to the depth it began at.
    package var depth: Int { saved.count }

    /// Restores states until `depth` are saved: what a view saved and never restored must not shift those after it.
    /// Says so when it had to.
    package func restore(toDepth depth: Int) {
        guard saved.count > depth else { return }
        _reportUnbalanced("\(saved.count - depth) saveGState without a restoreGState in a view's drawing")
        while saved.count > depth { restoreGState() }
    }

    public func restoreGState() {
        guard let before = saved.popLast() else { return _reportUnbalanced("restoreGState with nothing saved") }
        unclip(to: before.clips)
        state = before
    }

    public func translateBy(x: CGFloat, y: CGFloat) { concatenate((1, 0, 0, 1, Double(x), Double(y))) }
    public func scaleBy(x: CGFloat, y: CGFloat) { concatenate((Double(x), 0, 0, Double(y), 0, 0)) }
    public func rotate(by angle: CGFloat) {
        let (sine, cosine) = (sin(Double(angle)), cos(Double(angle)))
        concatenate((cosine, sine, -sine, cosine, 0, 0))
    }

    /// What is drawn from now on is mapped by `m`, then as before.
    package func concatenate(_ m: Matrix) {
        let now = state.matrix
        state.matrix = (
            now.a * m.a + now.c * m.b, now.b * m.a + now.d * m.b, now.a * m.c + now.c * m.d, now.b * m.c + now.d * m.d,
            now.a * m.tx + now.c * m.ty + now.tx, now.b * m.tx + now.d * m.ty + now.ty
        )
    }

    public func setLineWidth(_ width: CGFloat) { state.lineWidth = Double(width) }
    public func setLineCap(_ cap: CGLineCap) { state.cap = Painter.Cap(rawValue: UInt8(cap.rawValue)) ?? .butt }
    public func setLineJoin(_ join: CGLineJoin) { state.join = Painter.Join(rawValue: UInt8(join.rawValue)) ?? .miter }
    package func setFill(_ color: _RGBA) { state.fill = color }
    package func setStroke(_ color: _RGBA) { state.stroke = color }

    public func beginPath() { path = Path() }
    public func move(to point: CGPoint) { path.verbs.append(.move(Double(point.x), Double(point.y))) }
    public func addLine(to point: CGPoint) { path.verbs.append(.line(Double(point.x), Double(point.y))) }
    public func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {
        path.verbs.append(
            .cubic(
                Double(control1.x), Double(control1.y), Double(control2.x), Double(control2.y), Double(end.x),
                Double(end.y)))
    }
    public func closePath() { path.verbs.append(.close) }
    public func addRect(_ rect: CGRect) { path.verbs += Path.rounded(rect, 0).verbs }
    public func addEllipse(in rect: CGRect) {
        path.verbs += Path.rounded(rect, x: Double(rect.width) / 2, y: Double(rect.height) / 2).verbs
    }

    public func fillPath() {
        fill(path)
        beginPath()
    }
    public func strokePath() {
        stroke(path, width: state.lineWidth, cap: state.cap, join: state.join)
        beginPath()
    }
    public func clip() {
        clip(to: path)
        beginPath()
    }
    public func fill(_ rect: CGRect) { fill(Path.rounded(rect, 0)) }
    public func stroke(_ rect: CGRect) {
        stroke(Path.rounded(rect, 0), width: state.lineWidth, cap: state.cap, join: state.join)
    }
    public func clip(to rect: CGRect) { clip(to: Path.rounded(rect, 0)) }

    package func fill(_ outline: Path) {
        guard !outline.verbs.isEmpty, state.fill.alpha > 0 else { return }
        painter.fill(mapped(outline), state.fill)
    }

    package func stroke(_ outline: Path, width: Double, cap: Painter.Cap, join: Painter.Join) {
        guard !outline.verbs.isEmpty, state.stroke.alpha > 0, width > 0 else { return }
        // (a line is as wide as the transform scales areas; one stretched one way only is drawn evenly)
        let m = state.matrix
        painter.stroke(
            mapped(outline), state.stroke, width: width * abs(m.a * m.d - m.b * m.c).squareRoot(), cap: cap, join: join)
    }

    package func clip(to outline: Path) {
        painter.clip(mapped(outline))
        state.clips += 1
    }

    /// A draw list written in this context's coordinates.
    package func draw(list: [UInt8]) {
        painter.pushTransform(state.matrix)
        painter.append(list)
        painter.popTransform()
    }

    /// The clips of states never restored are taken off, so that the list stays balanced.
    package func finish() {
        unclip(to: 0)
        saved = []
        state = State()
    }

    private func unclip(to count: Int) {
        for _ in count..<max(state.clips, count) { painter.unclip() }
        state.clips = count
    }

    private func mapped(_ outline: Path) -> Path {
        let m = state.matrix
        func x(_ px: Double, _ py: Double) -> Double { m.a * px + m.c * py + m.tx }
        func y(_ px: Double, _ py: Double) -> Double { m.b * px + m.d * py + m.ty }
        return Path(
            outline.verbs.map { verb in
                switch verb {
                case .move(let px, let py): .move(x(px, py), y(px, py))
                case .line(let px, let py): .line(x(px, py), y(px, py))
                case .cubic(let a, let b, let c, let d, let e, let f):
                    .cubic(x(a, b), y(a, b), x(c, d), y(c, d), x(e, f), y(e, f))
                case .close: .close
                }
            })
    }

    private func _reportUnbalanced(_ what: String) { _Desktop._report("CGContext: \(what)") }
}

/// The context a view draws into while its `draw(_:)` runs.
@MainActor public final class NSGraphicsContext {
    public let cgContext: CGContext
    public let isFlipped: Bool

    package init(cgContext: CGContext, flipped: Bool) {
        self.cgContext = cgContext
        isFlipped = flipped
    }

    public static var current: NSGraphicsContext?

    public func saveGraphicsState() { cgContext.saveGState() }
    public func restoreGraphicsState() { cgContext.restoreGState() }
    public static func saveGraphicsState() { current?.saveGraphicsState() }
    public static func restoreGraphicsState() { current?.restoreGraphicsState() }
}

extension NSColor {
    /// The colour fills and lines take from now on, as it is in the appearance being drawn.
    @MainActor public func set() {
        setFill()
        setStroke()
    }
    @MainActor public func setFill() { NSGraphicsContext.current?.cgContext.setFill(_resolve(.currentDrawing)) }
    @MainActor public func setStroke() { NSGraphicsContext.current?.cgContext.setStroke(_resolve(.currentDrawing)) }
}

/// An outline drawn into the current context.
@MainActor public final class NSBezierPath {
    public enum LineCapStyle: Sendable { case butt, round, square }
    public enum LineJoinStyle: Sendable { case miter, round, bevel }

    private var path = Path()
    public var lineWidth: CGFloat = 1
    public var lineCapStyle = LineCapStyle.butt
    public var lineJoinStyle = LineJoinStyle.miter

    public init() {}
    public convenience init(rect: CGRect) {
        self.init()
        appendRect(rect)
    }
    public convenience init(ovalIn rect: CGRect) {
        self.init()
        appendOval(in: rect)
    }
    public convenience init(roundedRect rect: CGRect, xRadius: CGFloat, yRadius: CGFloat) {
        self.init()
        appendRoundedRect(rect, xRadius: xRadius, yRadius: yRadius)
    }

    public var isEmpty: Bool { path.verbs.isEmpty }

    public func move(to point: CGPoint) { path.verbs.append(.move(Double(point.x), Double(point.y))) }
    public func line(to point: CGPoint) { path.verbs.append(.line(Double(point.x), Double(point.y))) }
    public func curve(to end: CGPoint, controlPoint1 first: CGPoint, controlPoint2 second: CGPoint) {
        path.verbs.append(
            .cubic(Double(first.x), Double(first.y), Double(second.x), Double(second.y), Double(end.x), Double(end.y)))
    }
    public func close() { path.verbs.append(.close) }
    public func removeAllPoints() { path = Path() }
    public func appendRect(_ rect: CGRect) { path.verbs += Path.rounded(rect, 0).verbs }
    public func appendOval(in rect: CGRect) {
        appendRoundedRect(rect, xRadius: rect.width / 2, yRadius: rect.height / 2)
    }
    public func appendRoundedRect(_ rect: CGRect, xRadius: CGFloat, yRadius: CGFloat) {
        path.verbs += Path.rounded(rect, x: Double(xRadius), y: Double(yRadius)).verbs
    }

    public func fill() { NSGraphicsContext.current?.cgContext.fill(path) }
    public func stroke() {
        NSGraphicsContext.current?.cgContext.stroke(
            path, width: Double(lineWidth), cap: Painter.Cap(rawValue: capCode) ?? .butt,
            join: Painter.Join(rawValue: joinCode) ?? .miter)
    }
    private var capCode: UInt8 {
        switch lineCapStyle {
        case .butt: 0
        case .round: 1
        case .square: 2
        }
    }
    private var joinCode: UInt8 {
        switch lineJoinStyle {
        case .miter: 0
        case .round: 1
        case .bevel: 2
        }
    }
    public func addClip() { NSGraphicsContext.current?.cgContext.clip(to: path) }

    public static func fill(_ rect: CGRect) { NSBezierPath(rect: rect).fill() }
    public static func stroke(_ rect: CGRect) { NSBezierPath(rect: rect).stroke() }
}

extension CGRect {
    /// Filled with the current context's fill colour.
    @MainActor public func fill() { NSBezierPath.fill(self) }
}
