public import Foundation

/// The context a view draws into while its `draw(_:)` runs.
@MainActor public final class NSGraphicsContext {
    public let cgContext: CGContext
    public let isFlipped: Bool

    public init(cgContext: CGContext, flipped: Bool) {
        self.cgContext = cgContext
        isFlipped = flipped
    }

    public static var current: NSGraphicsContext?

    public func saveGraphicsState() { cgContext.saveGState() }
    public func restoreGraphicsState() { cgContext.restoreGState() }
    /// The contexts that were current at each save, so a restore brings the same one back, as it was, whatever was
    /// made current meanwhile.
    private static var saved: [NSGraphicsContext?] = []
    public static func saveGraphicsState() {
        saved.append(current)
        current?.saveGraphicsState()
    }
    public static func restoreGraphicsState() {
        guard let before = saved.popLast() else { return }
        current = before
        before?.restoreGraphicsState()
    }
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

    private var path = ListPath()
    package var _outline: ListPath { path }
    private var dash: (lengths: [CGFloat], phase: CGFloat)?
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
    public func removeAllPoints() { path = ListPath() }
    public func appendRect(_ rect: CGRect) { path.verbs += ListPath.rounded(rect, 0).verbs }
    public func appendOval(in rect: CGRect) {
        appendRoundedRect(rect, xRadius: rect.width / 2, yRadius: rect.height / 2)
    }
    public func appendRoundedRect(_ rect: CGRect, xRadius: CGFloat, yRadius: CGFloat) {
        path.verbs += ListPath.rounded(rect, x: Double(xRadius), y: Double(yRadius)).verbs
    }

    public func fill() { NSGraphicsContext.current?.cgContext.fill(path) }
    /// Dashes for the next strokes: `count` lengths of line and gap.
    public func setLineDash(_ pattern: [CGFloat]?, count: Int, phase: CGFloat) {
        dash = pattern.map { (Array($0.prefix(count)), phase) }
    }
    public func stroke() {
        if let dash, let context = NSGraphicsContext.current?.cgContext {
            context.saveGState()
            context.setLineDash(phase: dash.phase, lengths: dash.lengths)
            defer { context.restoreGState() }
            context.stroke(
                path, width: Double(lineWidth), cap: Painter.Cap(rawValue: capCode) ?? .butt,
                join: Painter.Join(rawValue: joinCode) ?? .miter)
            return
        }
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
