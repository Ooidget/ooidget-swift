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
