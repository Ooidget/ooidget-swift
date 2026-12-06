public import Foundation

/// A vector path, as Core Graphics' (as much of it as apps build so far). A renderer reads it back through `elements`.
public class CGPath: @unchecked Sendable {
    public enum Element: Hashable, Sendable {
        case move(CGPoint)
        case line(CGPoint)
        case quad(control: CGPoint, to: CGPoint)
        case curve(control1: CGPoint, control2: CGPoint, to: CGPoint)
        case close
    }

    public fileprivate(set) var elements: [Element]
    /// Where the next segment starts, and where closing returns to; nil for an empty path.
    fileprivate var current: CGPoint?
    fileprivate var start: CGPoint?

    fileprivate init(elements: [Element] = [], current: CGPoint? = nil, start: CGPoint? = nil) {
        self.elements = elements
        self.current = current
        self.start = start
    }

    public var isEmpty: Bool { elements.isEmpty }

    public var currentPoint: CGPoint { current ?? .zero }

    public func copy() -> CGPath? {
        CGPath(elements: elements, current: current, start: start)
    }

    /// The box round every point, control points included.
    public var boundingBox: CGRect {
        CGRect.bounding(
            elements.flatMap { element -> [CGPoint] in
                switch element {
                case .move(let p), .line(let p): [p]
                case .quad(let c, let p): [c, p]
                case .curve(let c1, let c2, let p): [c1, c2, p]
                case .close: []
                }
            })
    }

    /// The box round the line itself: a curve reaches only as far as it bends.
    public var boundingBoxOfPath: CGRect {
        var points: [CGPoint] = []
        var from = CGPoint.zero
        var begin = CGPoint.zero
        for element in elements {
            switch element {
            case .move(let p):
                begin = p
                from = p
                points.append(p)
            case .line(let p):
                points.append(p)
                from = p
            case .quad(let c, let p):
                // The same curve as a cubic.
                let c1 = Self.between(from, c, 2.0 / 3)
                let c2 = Self.between(p, c, 2.0 / 3)
                points += Self.extremes(from, c1, c2, p) + [p]
                from = p
            case .curve(let c1, let c2, let p):
                points += Self.extremes(from, c1, c2, p) + [p]
                from = p
            case .close:
                from = begin
            }
        }
        return CGRect.bounding(points)
    }

    private static func between(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    /// The points of a cubic where it turns back in x or in y.
    private static func extremes(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint) -> [CGPoint] {
        func turns(_ v0: CGFloat, _ v1: CGFloat, _ v2: CGFloat, _ v3: CGFloat) -> [CGFloat] {
            // The derivative, as a t² + b t + c.
            let a = 3 * (-v0 + 3 * v1 - 3 * v2 + v3)
            let b = 6 * (v0 - 2 * v1 + v2)
            let c = 3 * (v1 - v0)
            if abs(a) < 1e-12 { return abs(b) < 1e-12 ? [] : [-c / b] }
            let under = b * b - 4 * a * c
            guard under >= 0 else { return [] }
            return [(-b + under.squareRoot()) / (2 * a), (-b - under.squareRoot()) / (2 * a)]
        }
        return (turns(p0.x, p1.x, p2.x, p3.x) + turns(p0.y, p1.y, p2.y, p3.y))
            .filter { $0 > 0 && $0 < 1 }
            .map { t in
                let a = between(p0, p1, t)
                let b = between(p1, p2, t)
                let c = between(p2, p3, t)
                return between(between(a, b, t), between(b, c, t), t)
            }
    }
}

public final class CGMutablePath: CGPath, @unchecked Sendable {
    /// The most of a circle one cubic stands for.
    private static let widestArcPiece = CGFloat.pi / 2

    public init() {
        super.init()
    }

    public func move(to point: CGPoint, transform: CGAffineTransform = .identity) {
        let point = point.applying(transform)
        elements.append(.move(point))
        current = point
        start = point
    }

    // As in Core Graphics, a segment added to a path with no point to start from is dropped.

    public func addLine(to point: CGPoint, transform: CGAffineTransform = .identity) {
        guard current != nil else { return }
        let point = point.applying(transform)
        elements.append(.line(point))
        current = point
    }

    public func addQuadCurve(to end: CGPoint, control: CGPoint, transform: CGAffineTransform = .identity) {
        guard current != nil else { return }
        let end = end.applying(transform)
        elements.append(.quad(control: control.applying(transform), to: end))
        current = end
    }

    public func addCurve(
        to end: CGPoint, control1: CGPoint, control2: CGPoint, transform: CGAffineTransform = .identity
    ) {
        guard current != nil else { return }
        let end = end.applying(transform)
        elements.append(.curve(control1: control1.applying(transform), control2: control2.applying(transform), to: end))
        current = end
    }

    public func closeSubpath() {
        guard current != nil else { return }
        elements.append(.close)
        current = start
    }

    public func addPath(_ path: CGPath, transform: CGAffineTransform = .identity) {
        for element in path.elements {
            switch element {
            case .move(let p): move(to: p, transform: transform)
            case .line(let p): addLine(to: p, transform: transform)
            case .quad(let c, let p): addQuadCurve(to: p, control: c, transform: transform)
            case .curve(let c1, let c2, let p): addCurve(to: p, control1: c1, control2: c2, transform: transform)
            case .close: closeSubpath()
            }
        }
    }

    public func addRect(_ rect: CGRect, transform: CGAffineTransform = .identity) {
        move(to: CGPoint(x: rect.minX, y: rect.minY), transform: transform)
        addLine(to: CGPoint(x: rect.maxX, y: rect.minY), transform: transform)
        addLine(to: CGPoint(x: rect.maxX, y: rect.maxY), transform: transform)
        addLine(to: CGPoint(x: rect.minX, y: rect.maxY), transform: transform)
        closeSubpath()
    }

    public func addRoundedRect(
        in rect: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat, transform: CGAffineTransform = .identity
    ) {
        let rx = min(max(cornerWidth, 0), rect.width / 2)
        let ry = min(max(cornerHeight, 0), rect.height / 2)
        guard rx > 0, ry > 0 else { return addRect(rect, transform: transform) }
        move(to: CGPoint(x: rect.maxX, y: rect.midY), transform: transform)
        let corners: [(x: CGFloat, y: CGFloat, from: CGFloat)] = [
            (rect.maxX - rx, rect.maxY - ry, 0), (rect.minX + rx, rect.maxY - ry, .pi / 2),
            (rect.minX + rx, rect.minY + ry, .pi), (rect.maxX - rx, rect.minY + ry, .pi * 3 / 2),
        ]
        for corner in corners {
            let place = CGAffineTransform(translationX: corner.x, y: corner.y).scaledBy(x: rx, y: ry).concatenating(
                transform)
            addArc(
                center: .zero, radius: 1, startAngle: corner.from, endAngle: corner.from + .pi / 2, clockwise: false,
                transform: place)
        }
        closeSubpath()
    }

    public func addEllipse(in rect: CGRect, transform: CGAffineTransform = .identity) {
        let place = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: rect.width / 2, y: rect.height / 2).concatenating(transform)
        move(to: CGPoint(x: 1, y: 0), transform: place)
        addArc(center: .zero, radius: 1, startAngle: 0, endAngle: 2 * .pi, clockwise: false, transform: place)
        closeSubpath()
    }

    /// An arc of a circle, as cubics. A line joins it to what the path already has.
    /// `clockwise` turns toward smaller angles.
    public func addArc(
        center: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat, clockwise: Bool,
        transform: CGAffineTransform = .identity
    ) {
        guard [center.x, center.y, radius, startAngle, endAngle].allSatisfy(\.isFinite) else { return }
        let full = 2 * CGFloat.pi
        var sweep = endAngle - startAngle
        if clockwise, sweep > 0 { sweep = sweep.truncatingRemainder(dividingBy: full) - full }
        if !clockwise, sweep < 0 { sweep = sweep.truncatingRemainder(dividingBy: full) + full }
        sweep = min(max(sweep, -full), full)
        func point(_ angle: CGFloat) -> CGPoint {
            CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        }
        if current == nil {
            move(to: point(startAngle), transform: transform)
        } else if current != point(startAngle).applying(transform) {
            addLine(to: point(startAngle), transform: transform)
        }
        let pieces = Int((abs(sweep) / Self.widestArcPiece - 1e-9).rounded(.up))
        guard pieces > 0 else { return }
        let step = sweep / CGFloat(pieces)
        // How far along the tangents a cubic's control points sit to follow the circle.
        let reach = radius * 4 / 3 * tan(step / 4)
        for piece in 0..<pieces {
            let from = startAngle + step * CGFloat(piece)
            let to = from + step
            let one = point(from)
            let two = point(to)
            addCurve(
                to: two,
                control1: CGPoint(x: one.x - reach * sin(from), y: one.y + reach * cos(from)),
                control2: CGPoint(x: two.x + reach * sin(to), y: two.y - reach * cos(to)),
                transform: transform
            )
        }
    }
}

// MARK: - Core Graphics' way of reading a path

public enum CGPathElementType: Sendable {
    case moveToPoint, addLineToPoint, addQuadCurveToPoint, addCurveToPoint, closeSubpath
}

public struct CGPathElement {
    public var type: CGPathElementType
    /// The element's points: control points first, as Core Graphics orders them.
    public var points: UnsafeMutablePointer<CGPoint>
}

extension CGPath {
    public func applyWithBlock(_ block: (UnsafePointer<CGPathElement>) -> Void) {
        for element in elements {
            let (type, points): (CGPathElementType, [CGPoint]) =
                switch element {
                case .move(let p): (.moveToPoint, [p])
                case .line(let p): (.addLineToPoint, [p])
                case .quad(let c, let p): (.addQuadCurveToPoint, [c, p])
                case .curve(let c1, let c2, let p): (.addCurveToPoint, [c1, c2, p])
                case .close: (.closeSubpath, [])
                }
            // Never an empty buffer, so there is always a pointer to hand over.
            var held = points.isEmpty ? [.zero] : points
            held.withUnsafeMutableBufferPointer { buffer in
                var handed = CGPathElement(type: type, points: buffer.baseAddress!)
                withUnsafePointer(to: &handed, block)
            }
        }
    }
}

// MARK: Shapes made whole, as Core Graphics' initialisers make them

extension CGPath {
    public convenience init(rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        let made = CGMutablePath()
        made.addRect(rect, transform: transform?.pointee ?? .identity)
        self.init(elements: made.elements, current: made.current, start: made.start)
    }

    public convenience init(ellipseIn rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        let made = CGMutablePath()
        made.addEllipse(in: rect, transform: transform?.pointee ?? .identity)
        self.init(elements: made.elements, current: made.current, start: made.start)
    }

    public convenience init(
        roundedRect rect: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat,
        transform: UnsafePointer<CGAffineTransform>?
    ) {
        let made = CGMutablePath()
        made.addRoundedRect(
            in: rect, cornerWidth: cornerWidth, cornerHeight: cornerHeight, transform: transform?.pointee ?? .identity)
        self.init(elements: made.elements, current: made.current, start: made.start)
    }

    /// The path as lines: each subpath its points, curves split until no piece strays from its chord by more than
    /// `tolerance`; and whether it was closed.
    package func polylines(tolerance: CGFloat = 0.1) -> [(points: [CGPoint], closed: Bool)] {
        var found: [(points: [CGPoint], closed: Bool)] = []
        var points: [CGPoint] = []
        func finish(closed: Bool) {
            if points.count > 1 || (closed && !points.isEmpty) { found.append((points, closed)) }
            points = []
        }
        for element in elements {
            switch element {
            case .move(let p):
                finish(closed: false)
                points = [p]
            case .line(let p):
                points.append(p)
            case .quad(let c, let p):
                let from = points.last ?? p
                let c1 = CGPoint(x: from.x + (c.x - from.x) * 2 / 3, y: from.y + (c.y - from.y) * 2 / 3)
                let c2 = CGPoint(x: p.x + (c.x - p.x) * 2 / 3, y: p.y + (c.y - p.y) * 2 / 3)
                Self.flatten(from, c1, c2, p, tolerance, into: &points)
            case .curve(let c1, let c2, let p):
                Self.flatten(points.last ?? p, c1, c2, p, tolerance, into: &points)
            case .close:
                let first = points.first
                finish(closed: true)
                // (a segment after a close starts where the closed one did)
                if let first { points = [first] }
            }
        }
        finish(closed: false)
        return found
    }

    private static func flatten(
        _ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ tolerance: CGFloat, into points: inout [CGPoint]
    ) {
        // (pieces enough for the control polygon's bend: the second differences bound the error)
        let ddx = max(abs(p0.x - 2 * p1.x + p2.x), abs(p1.x - 2 * p2.x + p3.x))
        let ddy = max(abs(p0.y - 2 * p1.y + p2.y), abs(p1.y - 2 * p2.y + p3.y))
        let bend = (ddx * ddx + ddy * ddy).squareRoot()
        let pieces = max(1, min(256, Int((bend * 0.75 / max(tolerance, 1e-6)).squareRoot().rounded(.up))))
        for step in 1...pieces {
            let t = CGFloat(step) / CGFloat(pieces)
            let u = 1 - t
            let a = u * u * u
            let b = 3 * u * u * t
            let c = 3 * u * t * t
            let d = t * t * t
            points.append(
                CGPoint(
                    x: a * p0.x + b * p1.x + c * p2.x + d * p3.x, y: a * p0.y + b * p1.y + c * p2.y + d * p3.y))
        }
    }

    /// Whether a point is inside the path filled by `rule`; an open subpath counts as closed, as for a fill.
    public func contains(
        _ point: CGPoint, using rule: CGPathFillRule = .winding, transform: CGAffineTransform = .identity
    ) -> Bool {
        let point = point.applying(transform.inverted())
        var winding = 0
        for (points, _) in polylines() where points.count > 1 {
            for (index, a) in points.enumerated() {
                let b = points[(index + 1) % points.count]
                guard (a.y <= point.y) != (b.y <= point.y) else { continue }
                let x = a.x + (point.y - a.y) / (b.y - a.y) * (b.x - a.x)
                if x > point.x { winding += b.y > a.y ? 1 : -1 }
            }
        }
        return rule == .evenOdd ? winding % 2 != 0 : winding != 0
    }

    /// The path as dashes: on for `lengths[0]`, off for `lengths[1]`, and so on, starting `phase` along the pattern.
    /// Curves come back as lines. No lengths, or none over zero: the path as it is.
    public func copy(dashingWithPhase phase: CGFloat, lengths: [CGFloat], transform: CGAffineTransform = .identity)
        -> CGPath
    {
        let pattern = lengths.map { max($0, 0) }
        let total = pattern.reduce(0, +)
        let made = CGMutablePath()
        guard !pattern.isEmpty, total > 0 else {
            made.addPath(self, transform: transform)
            return made
        }
        for (points, closed) in polylines() {
            let line = closed ? points + [points[0]] : points
            // (where in the pattern each subpath starts: at the phase, as Core Graphics starts every one)
            var offset = phase.truncatingRemainder(dividingBy: total)
            if offset < 0 { offset += total }
            var index = 0
            while offset > 0, offset >= pattern[index] {
                offset -= pattern[index]
                index = (index + 1) % pattern.count
            }
            var left = pattern[index] - offset
            var on = index % 2 == 0
            // (a dash of no length is a dot: a line to where it starts, which a round cap draws)
            func begin(at point: CGPoint) {
                made.move(to: point, transform: transform)
                if left <= 0 { made.addLine(to: point, transform: transform) }
            }
            if on { begin(at: line[0]) }
            for (a, b) in zip(line, line.dropFirst()) {
                var from = a
                var length = hypot(b.x - a.x, b.y - a.y)
                while length > 0 {
                    let step = min(left, length)
                    let t = step / length
                    let to = CGPoint(x: from.x + (b.x - from.x) * t, y: from.y + (b.y - from.y) * t)
                    if on, step > 0 { made.addLine(to: to, transform: transform) }
                    length -= step
                    left -= step
                    from = to
                    while left <= 0 {
                        index = (index + 1) % pattern.count
                        left = pattern[index]
                        on = index % 2 == 0
                        // (one of no length is its dot alone; some part of the pattern has length, so this ends)
                        if on { begin(at: from) }
                    }
                }
            }
        }
        return made
    }

    /// The part of the path from `start` to `end` of its length (0...1), as lines: a shape layer's stroke start and end.
    package func trimmed(from start: CGFloat, to end: CGFloat) -> CGPath {
        let (start, end) = (min(max(start, 0), 1), min(max(end, 0), 1))
        let lines = polylines().map { $0.closed ? $0.points + [$0.points[0]] : $0.points }
        let total = lines.reduce(0) { sum, line in
            sum + zip(line, line.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        }
        let made = CGMutablePath()
        guard end > start, total > 0 else { return made }
        let (from, to) = (start * total, end * total)
        var walked: CGFloat = 0
        for line in lines {
            var drawing = false
            for (a, b) in zip(line, line.dropFirst()) {
                let length = hypot(b.x - a.x, b.y - a.y)
                defer { walked += length }
                guard length > 0, walked + length > from, walked < to else { continue }
                func at(_ distance: CGFloat) -> CGPoint {
                    let t = min(max((distance - walked) / length, 0), 1)
                    return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                }
                if !drawing {
                    made.move(to: at(max(from, walked)))
                    drawing = true
                }
                made.addLine(to: at(min(to, walked + length)))
            }
        }
        return made
    }
}

extension CGMutablePath {
    /// Lines through the points, from a move to the first.
    public func addLines(between points: [CGPoint], transform: CGAffineTransform = .identity) {
        guard let first = points.first else { return }
        move(to: first, transform: transform)
        for point in points.dropFirst() { addLine(to: point, transform: transform) }
    }
}

/// How a path's inside is found: Apple's raw values.
public enum CGPathFillRule: Int, Sendable {
    case winding = 0
    case evenOdd = 1
}

extension CGPath {
    /// The area a line of this width along the path covers, as a path to fill: a box for each straight piece, a disc at
    /// each turn and round end, a square past each square end. Curves come back as lines; joins are round whatever is
    /// asked (a mitre's point and a bevel's cut are not made), so a sharp corner covers a little less than Core
    /// Graphics' would.
    public func copy(
        strokingWithWidth lineWidth: CGFloat, lineCap: CGLineCap, lineJoin: CGLineJoin, miterLimit: CGFloat,
        transform: CGAffineTransform = .identity
    ) -> CGPath {
        let made = CGMutablePath()
        let half = lineWidth / 2
        guard half > 0, half.isFinite else { return made }
        /// Each piece turning the same way, so that a winding fill joins them.
        func add(_ points: [CGPoint]) {
            let area = zip(points, points.dropFirst() + [points[0]]).reduce(0) {
                $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y
            }
            made.addLines(between: area < 0 ? points.reversed() : points, transform: transform)
            made.closeSubpath()
        }
        func disc(_ centre: CGPoint) {
            add(
                (0..<16).map {
                    CGPoint(
                        x: centre.x + half * cos(CGFloat($0) * .pi / 8), y: centre.y + half * sin(CGFloat($0) * .pi / 8)
                    )
                })
        }
        for (points, closed) in polylines() {
            let line = closed ? points + [points[0]] : points
            for (a, b) in zip(line, line.dropFirst()) {
                let length = hypot(b.x - a.x, b.y - a.y)
                guard length > 0 else { continue }
                let (nx, ny) = (-(b.y - a.y) / length * half, (b.x - a.x) / length * half)
                // (a square end reaches half the width past the point)
                let (ex, ey) = ((b.x - a.x) / length * half, (b.y - a.y) / length * half)
                let first = !closed && a == line.first && lineCap == .square
                let last = !closed && b == line.last && lineCap == .square
                let (from, to) = (
                    CGPoint(x: a.x - (first ? ex : 0), y: a.y - (first ? ey : 0)),
                    CGPoint(x: b.x + (last ? ex : 0), y: b.y + (last ? ey : 0))
                )
                add([
                    CGPoint(x: from.x + nx, y: from.y + ny), CGPoint(x: to.x + nx, y: to.y + ny),
                    CGPoint(x: to.x - nx, y: to.y - ny), CGPoint(x: from.x - nx, y: from.y - ny),
                ])
            }
            let turns = closed ? line : Array(line.dropFirst().dropLast())
            for point in turns { disc(point) }
            if !closed, lineCap == .round, let start = line.first, let end = line.last {
                disc(start)
                disc(end)
            }
        }
        return made
    }
}
