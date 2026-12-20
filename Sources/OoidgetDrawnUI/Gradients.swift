public import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

public struct Gradient: ShapeStyle, Hashable {
    public var stops: [Stop] = []
    public init(stops: [Stop]) { self.stops = stops }
    public init(colors: [Color]) {
        let last = CGFloat(max(colors.count - 1, 1))
        stops = colors.enumerated().map { Stop(color: $1, location: CGFloat($0) / last) }
    }
    public struct Stop: Sendable, Hashable {
        public var color: Color
        public var location: CGFloat
        public init(color: Color, location: CGFloat) {
            self.color = color
            self.location = location
        }
    }
    /// What the colours between two stops are worked out in.
    public struct ColorSpace: Sendable, Hashable {
        let isPerceptual: Bool
        public static let device = ColorSpace(isPerceptual: false)
        public static let perceptual = ColorSpace(isPerceptual: true)
    }
    public func colorSpace(_ space: ColorSpace) -> AnyGradient { AnyGradient(self).colorSpace(space) }

    public var _color: Color { stops.first?.color ?? .clear }
    /// (a gradient with no direction said runs down)
    public var _gradient: _Gradient? { AnyGradient(self)._gradient }
}

/// A gradient with no direction said, which as a style runs down.
public struct AnyGradient: ShapeStyle, Hashable {
    let stops: [Gradient.Stop]
    /// Oklab: what the Mac blends a gradient's colours in when nothing is said (pictures of it: tango tasks/linux/oracle,
    /// `h2_gradient_*`).
    var space = Gradient.ColorSpace.perceptual
    public init(_ gradient: Gradient) { stops = gradient.stops }
    public func colorSpace(_ space: Gradient.ColorSpace) -> AnyGradient {
        var copy = self
        copy.space = space
        return copy
    }
    public var _color: Color { stops.first?.color ?? .clear }
    public var _gradient: _Gradient? {
        _Gradient(stops: stops, space: space, form: .linear(start: .top, end: .bottom))
    }
}

extension Color {
    /// The colour, under a lighter one of its own. (The places are the Mac's: tango tasks/linux/oracle,
    /// `h2_gradient_color_*`.)
    public var gradient: AnyGradient {
        var (top, bottom) = (self, self)
        (top.end, bottom.end) = (.top, .bottom)
        let gradient = Gradient(stops: [.init(color: top, location: 0), .init(color: bottom, location: 0.7)])
        return gradient.colorSpace(.device)
    }
}

/// A gradient of any kind, as it is painted over a box.
public struct _Gradient: Sendable {
    enum Form {
        case linear(start: UnitPoint, end: UnitPoint)
        case radial(center: UnitPoint, start: Double, end: Double)
        /// (its radii in shares of the box's sides)
        case elliptical(center: UnitPoint, start: Double, end: Double)
        case angular(center: UnitPoint, start: Angle, end: Angle)
        case mesh(MeshGradient)
    }
    let stops: [Gradient.Stop]
    var space = Gradient.ColorSpace.perceptual
    let form: Form
    var alpha = 1.0

    func opacity(_ value: Double) -> _Gradient {
        var copy = self
        copy.alpha *= value
        return copy
    }
}

extension PaintCanvas {
    /// What a style paints with over a box; a material, which paints nothing, comes to its colour.
    /// `stretched`: a gradient round a point has the angles of a square stretched to the box, as the Mac fills a rectangle,
    /// rounded or not; any other shape and every line has those seen (tango tasks/linux/oracle, `h2_gradient_angular_*`).
    func paint(_ style: AnyShapeStyle, in area: CGRect, tint: Color?, stretched: Bool = true) -> Painter.Paint {
        guard let gradient = style._gradient else { return .solid(rgba(style._color, tint: tint)) }
        func faded(_ c: _RGBA) -> _RGBA { _RGBA(c.red, c.green, c.blue, c.alpha * gradient.alpha) }
        func point(_ unit: UnitPoint) -> CGPoint {
            CGPoint(
                x: Double(area.minX) + unit.x * Double(area.width), y: Double(area.minY) + unit.y * Double(area.height))
        }
        // (a colour's own gradient goes from its lighter one to itself; that of white, from white down to the bottom)
        func place(_ stop: Gradient.Stop) -> Double {
            guard let end = stop.color.end else { return Double(stop.location) }
            var own = stop.color
            own.end = nil
            guard ColorMix.isWhite(rgba(own, tint: tint)) else { return Double(stop.location) }
            return end == .top ? 0.3 : 1
        }
        // (the host's blending is in the colours' numbers, and its gradients out from a point start at it)
        func stops(from start: Double = 0, to end: Double = 1) -> [(Double, _RGBA)] {
            let own = gradient.stops.map {
                ((start + place($0) * (end - start)) / end, faded(rgba($0.color, tint: tint)))
            }
            return gradient.space.isPerceptual ? Perceptual.stops(own) : Perceptual.straight(own)
        }
        switch gradient.form {
        case .linear(let start, let end): return .linear(from: point(start), to: point(end), stops: stops())
        case .radial(let center, let start, let end):
            let end = max(end, 0.001)
            return .radial(
                centre: point(center), radiusX: end, radiusY: end, stops: stops(from: min(max(start, 0), end), to: end))
        case .elliptical(let center, let start, let end):
            let end = max(end, 0.001)
            return .radial(
                centre: point(center), radiusX: end * Double(area.width), radiusY: end * Double(area.height),
                stops: stops(from: min(max(start, 0), end), to: end))
        case .angular(let center, let start, let end):
            return .sweep(
                centre: point(center), in: stretched ? area.size : CGSize(width: 1, height: 1), start: start.radians,
                span: end.radians - start.radians,
                stops: stops())
        case .mesh(let mesh):
            let picture = MeshPicture.of(
                mesh, colours: mesh.colorList.map { faded(rgba($0, tint: tint)) },
                ground: faded(rgba(mesh.background, tint: tint)), size: area.size)
            return .pixels(area, columns: picture.columns, rows: picture.rows, picture.colours)
        }
    }
}

// MARK: The gradients as styles and views

/// A gradient with the direction it runs in: a style, and a view that fills what it is offered.
public struct LinearGradient: ShapeStyle {
    public let _gradient: _Gradient?
    public var _color: Color { _gradient?.stops.first?.color ?? .clear }
    init(_ gradient: AnyGradient, _ start: UnitPoint, _ end: UnitPoint) {
        _gradient = _Gradient(stops: gradient.stops, space: gradient.space, form: .linear(start: start, end: end))
    }
    public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {
        self.init(AnyGradient(gradient), startPoint, endPoint)
    }
    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {
        self.init(gradient: Gradient(colors: colors), startPoint: startPoint, endPoint: endPoint)
    }
    public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) {
        self.init(gradient: Gradient(stops: stops), startPoint: startPoint, endPoint: endPoint)
    }
}

/// A gradient out from a point, from `startRadius` to `endRadius`.
public struct RadialGradient: ShapeStyle {
    public let _gradient: _Gradient?
    public var _color: Color { _gradient?.stops.first?.color ?? .clear }
    init(_ gradient: AnyGradient, _ center: UnitPoint, _ start: CGFloat, _ end: CGFloat) {
        _gradient = _Gradient(
            stops: gradient.stops, space: gradient.space,
            form: .radial(center: center, start: Double(start), end: Double(end)))
    }
    public init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.init(AnyGradient(gradient), center, startRadius, endRadius)
    }
    public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.init(gradient: Gradient(colors: colors), center: center, startRadius: startRadius, endRadius: endRadius)
    }
    public init(stops: [Gradient.Stop], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.init(gradient: Gradient(stops: stops), center: center, startRadius: startRadius, endRadius: endRadius)
    }
}

/// A gradient out from a point in the shape of the box: its radii are shares of the box's sides.
public struct EllipticalGradient: ShapeStyle {
    public let _gradient: _Gradient?
    public var _color: Color { _gradient?.stops.first?.color ?? .clear }
    init(_ gradient: AnyGradient, _ center: UnitPoint, _ start: CGFloat, _ end: CGFloat) {
        _gradient = _Gradient(
            stops: gradient.stops, space: gradient.space,
            form: .elliptical(center: center, start: Double(start), end: Double(end)))
    }
    public init(
        gradient: Gradient, center: UnitPoint = .center, startRadiusFraction: CGFloat = 0,
        endRadiusFraction: CGFloat = 0.5
    ) {
        self.init(AnyGradient(gradient), center, startRadiusFraction, endRadiusFraction)
    }
    public init(
        colors: [Color], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5
    ) {
        self.init(AnyGradient(Gradient(colors: colors)), center, startRadiusFraction, endRadiusFraction)
    }
    public init(
        stops: [Gradient.Stop], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0,
        endRadiusFraction: CGFloat = 0.5
    ) {
        self.init(AnyGradient(Gradient(stops: stops)), center, startRadiusFraction, endRadiusFraction)
    }
}

/// A gradient round a point: past its end it is the end's colour as far as half of what is left of the turn, then the
/// start's; of more than a turn, the last one shows. Its angles are those of a square stretched to the box.
public struct AngularGradient: ShapeStyle {
    public let _gradient: _Gradient?
    public var _color: Color { _gradient?.stops.first?.color ?? .clear }
    init(_ gradient: AnyGradient, _ center: UnitPoint, _ start: Angle, _ end: Angle) {
        _gradient = _Gradient(
            stops: gradient.stops, space: gradient.space, form: .angular(center: center, start: start, end: end))
    }
    public init(gradient: Gradient, center: UnitPoint, startAngle: Angle = .zero, endAngle: Angle = .zero) {
        self.init(AnyGradient(gradient), center, startAngle, endAngle)
    }
    public init(colors: [Color], center: UnitPoint, startAngle: Angle, endAngle: Angle) {
        self.init(AnyGradient(Gradient(colors: colors)), center, startAngle, endAngle)
    }
    public init(stops: [Gradient.Stop], center: UnitPoint, startAngle: Angle, endAngle: Angle) {
        self.init(AnyGradient(Gradient(stops: stops)), center, startAngle, endAngle)
    }
    /// All the way round, from `angle`.
    public init(gradient: Gradient, center: UnitPoint, angle: Angle = .zero) {
        self.init(AnyGradient(gradient), center, angle, angle + .degrees(360))
    }
    public init(colors: [Color], center: UnitPoint, angle: Angle = .zero) {
        self.init(AnyGradient(Gradient(colors: colors)), center, angle, angle + .degrees(360))
    }
    public init(stops: [Gradient.Stop], center: UnitPoint, angle: Angle = .zero) {
        self.init(AnyGradient(Gradient(stops: stops)), center, angle, angle + .degrees(360))
    }
}

extension LinearGradient: View, Primitive {
    func nodes(_ context: Context) -> [Node] { PaintedShape(radius: 0, style: AnyShapeStyle(self)).nodes(context) }
}
extension RadialGradient: View, Primitive {
    func nodes(_ context: Context) -> [Node] { PaintedShape(radius: 0, style: AnyShapeStyle(self)).nodes(context) }
}
extension EllipticalGradient: View, Primitive {
    func nodes(_ context: Context) -> [Node] { PaintedShape(radius: 0, style: AnyShapeStyle(self)).nodes(context) }
}
extension AngularGradient: View, Primitive {
    func nodes(_ context: Context) -> [Node] { PaintedShape(radius: 0, style: AnyShapeStyle(self)).nodes(context) }
}
extension MeshGradient: View, Primitive {
    func nodes(_ context: Context) -> [Node] { PaintedShape(radius: 0, style: AnyShapeStyle(self)).nodes(context) }
}

extension ShapeStyle where Self == LinearGradient {
    public static func linearGradient(_ gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint)
        -> LinearGradient
    { LinearGradient(AnyGradient(gradient), startPoint, endPoint) }
    public static func linearGradient(_ gradient: AnyGradient, startPoint: UnitPoint, endPoint: UnitPoint)
        -> LinearGradient
    { LinearGradient(gradient, startPoint, endPoint) }
    public static func linearGradient(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) -> LinearGradient {
        LinearGradient(colors: colors, startPoint: startPoint, endPoint: endPoint)
    }
    public static func linearGradient(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint)
        -> LinearGradient
    { LinearGradient(stops: stops, startPoint: startPoint, endPoint: endPoint) }
}
extension ShapeStyle where Self == RadialGradient {
    public static func radialGradient(
        _ gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat
    ) -> RadialGradient { RadialGradient(AnyGradient(gradient), center, startRadius, endRadius) }
    public static func radialGradient(
        _ gradient: AnyGradient, center: UnitPoint = .center, startRadius: CGFloat = 0, endRadius: CGFloat
    ) -> RadialGradient { RadialGradient(gradient, center, startRadius, endRadius) }
    public static func radialGradient(
        colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat
    ) -> RadialGradient {
        RadialGradient(colors: colors, center: center, startRadius: startRadius, endRadius: endRadius)
    }
    public static func radialGradient(
        stops: [Gradient.Stop], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat
    ) -> RadialGradient {
        RadialGradient(stops: stops, center: center, startRadius: startRadius, endRadius: endRadius)
    }
}
extension ShapeStyle where Self == EllipticalGradient {
    public static func ellipticalGradient(
        _ gradient: Gradient, center: UnitPoint = .center, startRadiusFraction: CGFloat = 0,
        endRadiusFraction: CGFloat = 0.5
    ) -> EllipticalGradient {
        EllipticalGradient(AnyGradient(gradient), center, startRadiusFraction, endRadiusFraction)
    }
    public static func ellipticalGradient(
        _ gradient: AnyGradient, center: UnitPoint = .center, startRadiusFraction: CGFloat = 0,
        endRadiusFraction: CGFloat = 0.5
    ) -> EllipticalGradient { EllipticalGradient(gradient, center, startRadiusFraction, endRadiusFraction) }
    public static func ellipticalGradient(
        colors: [Color], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5
    ) -> EllipticalGradient {
        .ellipticalGradient(
            Gradient(colors: colors), center: center, startRadiusFraction: startRadiusFraction,
            endRadiusFraction: endRadiusFraction)
    }
    public static func ellipticalGradient(
        stops: [Gradient.Stop], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0,
        endRadiusFraction: CGFloat = 0.5
    ) -> EllipticalGradient {
        .ellipticalGradient(
            Gradient(stops: stops), center: center, startRadiusFraction: startRadiusFraction,
            endRadiusFraction: endRadiusFraction)
    }
}
extension ShapeStyle where Self == AngularGradient {
    public static func angularGradient(
        _ gradient: Gradient, center: UnitPoint, startAngle: Angle, endAngle: Angle
    ) -> AngularGradient { AngularGradient(AnyGradient(gradient), center, startAngle, endAngle) }
    public static func angularGradient(
        _ gradient: AnyGradient, center: UnitPoint = .center, startAngle: Angle, endAngle: Angle
    ) -> AngularGradient { AngularGradient(gradient, center, startAngle, endAngle) }
    public static func angularGradient(colors: [Color], center: UnitPoint, startAngle: Angle, endAngle: Angle)
        -> AngularGradient
    { AngularGradient(colors: colors, center: center, startAngle: startAngle, endAngle: endAngle) }
    public static func angularGradient(stops: [Gradient.Stop], center: UnitPoint, startAngle: Angle, endAngle: Angle)
        -> AngularGradient
    { AngularGradient(stops: stops, center: center, startAngle: startAngle, endAngle: endAngle) }
    public static func conicGradient(_ gradient: Gradient, center: UnitPoint, angle: Angle = .zero) -> AngularGradient {
        AngularGradient(gradient: gradient, center: center, angle: angle)
    }
    public static func conicGradient(_ gradient: AnyGradient, center: UnitPoint = .center, angle: Angle = .zero)
        -> AngularGradient
    { AngularGradient(gradient, center, angle, angle + .degrees(360)) }
    public static func conicGradient(colors: [Color], center: UnitPoint, angle: Angle = .zero) -> AngularGradient {
        AngularGradient(colors: colors, center: center, angle: angle)
    }
    public static func conicGradient(stops: [Gradient.Stop], center: UnitPoint, angle: Angle = .zero) -> AngularGradient
    { AngularGradient(stops: stops, center: center, angle: angle) }
}
