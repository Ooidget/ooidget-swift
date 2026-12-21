public import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

/// An angle, kept in radians.
public struct Angle: Hashable, Comparable, Sendable {
    public var radians: Double
    public var degrees: Double {
        get { radians * 180 / .pi }
        set { radians = newValue * .pi / 180 }
    }
    public init() { radians = 0 }
    public init(radians: Double) { self.radians = radians }
    public init(degrees: Double) { radians = degrees * .pi / 180 }
    public static func radians(_ radians: Double) -> Angle { Angle(radians: radians) }
    public static func degrees(_ degrees: Double) -> Angle { Angle(degrees: degrees) }
    public static var zero: Angle { Angle() }
    public static func < (a: Angle, b: Angle) -> Bool { a.radians < b.radians }
    public static func + (a: Angle, b: Angle) -> Angle { Angle(radians: a.radians + b.radians) }
    public static func - (a: Angle, b: Angle) -> Angle { Angle(radians: a.radians - b.radians) }
    public static prefix func - (a: Angle) -> Angle { Angle(radians: -a.radians) }
}

/// How a line is drawn: wide, ended, joined, dashed.
public struct StrokeStyle: Equatable, Sendable {
    public var lineWidth: CGFloat
    public var lineCap: CGLineCap
    public var lineJoin: CGLineJoin
    public var miterLimit: CGFloat
    public var dash: [CGFloat]
    public var dashPhase: CGFloat

    public init(
        lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10,
        dash: [CGFloat] = [], dashPhase: CGFloat = 0
    ) {
        (self.lineWidth, self.lineCap, self.lineJoin, self.miterLimit, self.dash, self.dashPhase) =
            (lineWidth, lineCap, lineJoin, miterLimit, dash, dashPhase)
    }
}

/// How a shape is filled: by the even-odd rule or the non-zero winding one, and smoothed or not.
public struct FillStyle: Equatable, Sendable {
    public var isEOFilled: Bool
    public var isAntialiased: Bool
    public init(eoFill: Bool = false, antialiased: Bool = true) {
        isEOFilled = eoFill
        isAntialiased = antialiased
    }
}

/// An outline of lines and curves, in a view's space (y down).
public struct Path: Shape, Equatable, @unchecked Sendable, LosslessStringConvertible {
    public enum Element: Equatable, Sendable {
        case move(to: CGPoint)
        case line(to: CGPoint)
        case quadCurve(to: CGPoint, control: CGPoint)
        case curve(to: CGPoint, control1: CGPoint, control2: CGPoint)
        case closeSubpath
    }

    nonisolated(unsafe) private var storage = CGMutablePath()

    public init() {}

    /// A path from what a callback builds in it.
    // swift-format-ignore
    public init(_ callback: (inout Path) -> ()) { callback(&self) }

    public init(_ rect: CGRect) { addRect(rect) }

    public init(roundedRect rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous) {
        addRoundedRect(in: rect, cornerSize: cornerSize, style: style)
    }

    public init(roundedRect rect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {
        addRoundedRect(in: rect, cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: style)
    }

    public init(ellipseIn rect: CGRect) { addEllipse(in: rect) }

    public init(_ path: CGPath) { storage.addPath(path) }

    public init(_ path: CGMutablePath) { storage.addPath(path) }

    public nonisolated init?(_ string: String) {
        let (list, rest) = SVGPath.parsed(string, scale: 1, origin: .zero)
        guard rest.isEmpty else { return nil }
        var made = Path()
        for verb in list.verbs {
            switch verb {
            case .move(let x, let y):
                made.move(to: CGPoint(x: x, y: y))
            case .line(let x, let y):
                made.addLine(to: CGPoint(x: x, y: y))
            case .cubic(let x1, let y1, let x2, let y2, let x, let y):
                made.addCurve(
                    to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1),
                    control2: CGPoint(x: x2, y: y2))
            case .close:
                made.closeSubpath()
            }
        }
        self = made
    }

    public init(roundedRect rect: CGRect, cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) {
        self = UnevenRoundedRectangle(cornerRadii: cornerRadii, style: style).path(in: rect)
    }

    /// The outline as Core Graphics' (a copy).
    public var cgPath: CGPath {
        let made = CGMutablePath()
        made.addPath(storage)
        return made
    }

    private mutating func own() {
        guard !isKnownUniquelyReferenced(&storage) else { return }
        let made = CGMutablePath()
        made.addPath(storage)
        storage = made
    }

    public var isEmpty: Bool { storage.isEmpty }
    public var currentPoint: CGPoint? { storage.isEmpty ? nil : storage.currentPoint }
    /// The box round the outline itself: a curve reaches only as far as it bends.
    public var boundingRect: CGRect { storage.isEmpty ? .zero : storage.boundingBoxOfPath }

    public func contains(_ p: CGPoint, eoFill: Bool = false) -> Bool {
        storage.contains(p, using: eoFill ? .evenOdd : .winding)
    }

    public mutating func move(to p: CGPoint) {
        own()
        storage.move(to: p)
    }
    public mutating func addLine(to p: CGPoint) {
        own()
        storage.addLine(to: p)
    }
    public mutating func addQuadCurve(to p: CGPoint, control: CGPoint) {
        own()
        storage.addQuadCurve(to: p, control: control)
    }
    public mutating func addCurve(to p: CGPoint, control1: CGPoint, control2: CGPoint) {
        own()
        storage.addCurve(to: p, control1: control1, control2: control2)
    }
    public mutating func closeSubpath() {
        own()
        storage.closeSubpath()
    }
    public mutating func addRect(_ rect: CGRect, transform: CGAffineTransform = .identity) {
        own()
        storage.addRect(rect, transform: transform)
    }
    public mutating func addRects(_ rects: [CGRect], transform: CGAffineTransform = .identity) {
        for rect in rects { addRect(rect, transform: transform) }
    }
    public mutating func addRoundedRect(
        in rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous,
        transform: CGAffineTransform = .identity
    ) {
        own()
        let width = min(max(cornerSize.width, 0), rect.width / 2)
        let height = min(max(cornerSize.height, 0), rect.height / 2)
        // (asked here too: a circular outline stays Core Graphics' own, element for element, as `CGPath`'s is)
        if style == .continuous,
            CornerSizes.hasRoomForContinuous(radius: max(width, height), in: rect.size), width > 0, height > 0
        {
            storage.addRoundedBox(
                rect, corners: CornerSizes(CGSize(width: width, height: height)), continuous: true,
                transform: transform)
        } else {
            storage.addRoundedRect(in: rect, cornerWidth: width, cornerHeight: height, transform: transform)
        }
    }
    public mutating func addEllipse(in rect: CGRect, transform: CGAffineTransform = .identity) {
        own()
        storage.addEllipse(in: rect, transform: transform)
    }
    public mutating func addLines(_ lines: [CGPoint]) {
        guard let first = lines.first else { return }
        move(to: first)
        for point in lines.dropFirst() { addLine(to: point) }
    }
    /// An arc, from `startAngle` to `endAngle` about `center`. As in SwiftUI, `clockwise` takes the sense of Core
    /// Graphics' (angles falling), whichever way the view's y runs: true comes out counterclockwise on the screen.
    public mutating func addArc(
        center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool,
        transform: CGAffineTransform = .identity
    ) {
        own()
        storage.addArc(
            center: center, radius: radius, startAngle: CGFloat(startAngle.radians),
            endAngle: CGFloat(endAngle.radians),
            clockwise: clockwise, transform: transform)
    }
    /// An arc from `startAngle` turning by `delta` (positive: clockwise on the screen).
    public mutating func addRelativeArc(
        center: CGPoint, radius: CGFloat, startAngle: Angle, delta: Angle, transform: CGAffineTransform = .identity
    ) {
        addArc(
            center: center, radius: radius, startAngle: startAngle, endAngle: startAngle + delta,
            clockwise: delta.radians < 0,
            transform: transform)
    }
    public mutating func addPath(_ path: Path, transform: CGAffineTransform = .identity) {
        own()
        storage.addPath(path.storage, transform: transform)
    }

    public func applying(_ transform: CGAffineTransform) -> Path {
        var made = Path()
        made.addPath(self, transform: transform)
        return made
    }

    public func offsetBy(dx: CGFloat, dy: CGFloat) -> Path {
        applying(CGAffineTransform(translationX: dx, y: dy))
    }

    /// The outline of a line of this width and ends along the path; round joins only, and curves as lines.
    public func strokedPath(_ style: StrokeStyle) -> Path {
        let dashed = style.dash.isEmpty ? storage : storage.copy(dashingWithPhase: style.dashPhase, lengths: style.dash)
        return Path(
            dashed.copy(
                strokingWithWidth: style.lineWidth, lineCap: style.lineCap, lineJoin: style.lineJoin,
                miterLimit: style.miterLimit))
    }

    /// The part of the path from `from` to `to` of its length (0...1).
    public func trimmedPath(from: CGFloat, to: CGFloat) -> Path { Path(storage.trimmed(from: from, to: to)) }

    public func forEach(_ body: (Element) -> Void) {
        for element in storage.elements {
            switch element {
            case .move(let p): body(.move(to: p))
            case .line(let p): body(.line(to: p))
            case .quad(let control, let p): body(.quadCurve(to: p, control: control))
            case .curve(let c1, let c2, let p): body(.curve(to: p, control1: c1, control2: c2))
            case .close: body(.closeSubpath)
            }
        }
    }

    public nonisolated static func == (a: Path, b: Path) -> Bool { a.storage.elements == b.storage.elements }

    public func path(in rect: CGRect) -> Path { self }
    public var _cornerRadius: CGFloat { -1 }
}

// MARK: Shapes

extension Shape {
    /// What the adapter draws a shape with where it is no rounded rectangle: its path in the box it is given.
    public var _cornerRadius: CGFloat { -1 }
    /// Only a rounded rectangle says its corners are continuous; any other shape draws what its path holds.
    public var _continuousCorners: Bool { false }
}

public struct Ellipse: InsettableShape {
    public init() {}
    public func path(in rect: CGRect) -> Path { Path(ellipseIn: rect) }
}

public struct Circle: InsettableShape, RoundedRectangularShape {
    public init() {}
    /// A circle as wide as the smaller side, in the middle.
    public func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        return Path(ellipseIn: CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side))
    }
}
extension Circle {
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
}

public struct RectangleCornerRadii: Equatable, Sendable {
    public var topLeading: CGFloat
    public var bottomLeading: CGFloat
    public var bottomTrailing: CGFloat
    public var topTrailing: CGFloat
    public init(
        topLeading: CGFloat = 0, bottomLeading: CGFloat = 0, bottomTrailing: CGFloat = 0, topTrailing: CGFloat = 0
    ) {
        (self.topLeading, self.bottomLeading, self.bottomTrailing, self.topTrailing) =
            (topLeading, bottomLeading, bottomTrailing, topTrailing)
    }
}

public struct UnevenRoundedRectangle: InsettableShape, RoundedRectangularShape {
    public var cornerRadii: RectangleCornerRadii
    public var style: RoundedCornerStyle
    public init(cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) {
        self.cornerRadii = cornerRadii
        self.style = style
    }
    public init(
        topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0,
        topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous
    ) {
        cornerRadii = RectangleCornerRadii(
            topLeading: topLeadingRadius, bottomLeading: bottomLeadingRadius, bottomTrailing: bottomTrailingRadius,
            topTrailing: topTrailingRadius)
        self.style = style
    }
    public func path(in rect: CGRect) -> Path {
        let limit = min(rect.width, rect.height) / 2
        func size(_ v: CGFloat) -> CGSize {
            let radius = min(max(v, 0), limit)
            return CGSize(width: radius, height: radius)
        }
        let made = CGMutablePath()
        made.addRoundedBox(
            rect,
            corners: CornerSizes(
                minXMinY: size(cornerRadii.topLeading), maxXMinY: size(cornerRadii.topTrailing),
                maxXMaxY: size(cornerRadii.bottomTrailing), minXMaxY: size(cornerRadii.bottomLeading)),
            continuous: style == .continuous)
        return Path(made)
    }
}

/// A shape cut to part of its outline's length.
public struct TrimmedPath<S: Shape>: Shape {
    public typealias AnimatableData = EmptyAnimatableData
    var shape: S
    var start: CGFloat
    var end: CGFloat
    public func path(in rect: CGRect) -> Path { shape.path(in: rect).trimmedPath(from: start, to: end) }
}

extension Shape {
    public func trim(from startFraction: CGFloat = 0, to endFraction: CGFloat = 1) -> some Shape {
        TrimmedPath(shape: self, start: startFraction, end: endFraction)
    }
}
