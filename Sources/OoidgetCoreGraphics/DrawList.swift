public import Foundation

/// An outline in the draw list's verbs.
package struct ListPath {
    package enum Verb: Equatable {
        case move(Double, Double)
        case line(Double, Double)
        case cubic(Double, Double, Double, Double, Double, Double)
        case close
    }
    package var verbs: [Verb] = []
    /// Filled by the even-odd rule (else by winding).
    package var evenOdd = false

    package init(_ verbs: [Verb] = []) { self.verbs = verbs }

    /// A rectangle with rounded corners, circular or Apple's continuous ones (where there is room: Corners.swift, which
    /// says what `grownBy` is).
    package static func rounded(_ r: CGRect, _ radius: Double, continuous: Bool = false, grownBy growth: Double = 0)
        -> ListPath
    {
        let radius = max(0, min(radius, Double(r.width) / 2, Double(r.height) / 2))
        let edge = r.insetBy(dx: growth, dy: growth).size
        // (asked here too: a circular corner stays this list's quarter cubic, which `addRoundedBox` would start and
        //  round off otherwise)
        guard continuous, radius > 0, CornerSizes.hasRoomForContinuous(radius: radius - growth, in: edge) else {
            return rounded(r, x: radius, y: radius)
        }
        let made = CGMutablePath()
        made.addRoundedBox(
            r, corners: CornerSizes(CGSize(width: radius, height: radius)), continuous: true, grownBy: growth)
        return ListPath(cgPath: made)
    }

    /// A rectangle with elliptical corners; with radii of half its sides, an ellipse.
    package static func rounded(_ r: CGRect, x radiusX: Double, y radiusY: Double) -> ListPath {
        let x0 = Double(r.minX)
        let y0 = Double(r.minY)
        let x1 = Double(r.maxX)
        let y1 = Double(r.maxY)
        let rx = max(0, min(radiusX, Double(r.width) / 2))
        let ry = max(0, min(radiusY, Double(r.height) / 2))
        guard rx > 0, ry > 0 else {
            return ListPath([.move(x0, y0), .line(x1, y0), .line(x1, y1), .line(x0, y1), .close])
        }
        // (a quarter ellipse as a cubic: its control points this far from the corner along the tangents)
        let kx = rx * (1 - 0.5522847498)
        let ky = ry * (1 - 0.5522847498)
        return ListPath([
            .move(x0 + rx, y0), .line(x1 - rx, y0), .cubic(x1 - kx, y0, x1, y0 + ky, x1, y0 + ry),
            .line(x1, y1 - ry), .cubic(x1, y1 - ky, x1 - kx, y1, x1 - rx, y1),
            .line(x0 + rx, y1), .cubic(x0 + kx, y1, x0, y1 - ky, x0, y1 - ry),
            .line(x0, y0 + ry), .cubic(x0, y0 + ky, x0 + kx, y0, x0 + rx, y0), .close,
        ])
    }
}

/// A draw list being written: the bytes of ooidget-swift's host patch (its DrawList.h).
package struct Painter {
    package private(set) var bytes: [UInt8] = []
    /// The transforms in force, each already composed with those under it.
    private var transforms: [CGAffineTransform] = []
    /// The blurred groups open: where each says its area, its blur, and what has been drawn in it.
    private var blurred: [(at: Int, sigma: Double, area: CGRect)] = []
    /// The changes of colour open, the outermost first.
    private var colourEffects: [ColourEffect] = []

    package init() {}

    /// What a command reaches, taken into the blurred groups open.
    private mutating func reaches(_ box: @autoclosure () -> CGRect) {
        guard !blurred.isEmpty else { return }
        let reached = box().applying(transforms.last ?? .identity)
        for index in blurred.indices { blurred[index].area = blurred[index].area.union(reached) }
    }
    private static func box(_ shape: ListPath) -> CGRect {
        var box = CGRect.null
        func take(_ x: Double, _ y: Double) { box = box.union(CGRect(x: x, y: y, width: 0, height: 0)) }
        for verb in shape.verbs {
            switch verb {
            case .move(let x, let y), .line(let x, let y): take(x, y)
            case .cubic(let a, let b, let c, let d, let e, let f):
                take(a, b)
                take(c, d)
                take(e, f)
            case .close: break
            }
        }
        return box
    }

    private enum Command: UInt8 {
        case pushTransform = 1
        case popTransform, pushOpacity, popOpacity, clip, unclip, fill, stroke, shadow, text, image
        case backdrop, glass, pushBlur, popBlur
    }

    private mutating func command(_ command: Command) { bytes.append(command.rawValue) }
    private mutating func number(_ value: Double) {
        withUnsafeBytes(of: Float(value).bitPattern.littleEndian) { bytes.append(contentsOf: $0) }
    }
    private mutating func integer<T: FixedWidthInteger>(_ value: T) {
        withUnsafeBytes(of: value.littleEndian) { bytes.append(contentsOf: $0) }
    }
    private mutating func string(_ value: String) {
        integer(UInt32(value.utf8.count))
        bytes.append(contentsOf: value.utf8)
    }
    private mutating func colour(_ c: _RGBA) {
        let c = colourEffects.reversed().reduce(c) { $1.apply($0) }
        func part(_ v: Double) -> UInt32 { v.isFinite ? UInt32((min(max(v, 0), 1) * 255).rounded()) : 0 }
        integer(part(c.red) << 24 | part(c.green) << 16 | part(c.blue) << 8 | part(c.alpha))
    }
    private mutating func path(_ path: ListPath) {
        integer(UInt8(path.evenOdd ? 1 : 0))
        integer(UInt32(path.verbs.count))
        for verb in path.verbs {
            switch verb {
            case .move(let x, let y):
                integer(UInt8(0))
                number(x)
                number(y)
            case .line(let x, let y):
                integer(UInt8(1))
                number(x)
                number(y)
            case .cubic(let a, let b, let c, let d, let e, let f):
                integer(UInt8(3))
                for value in [a, b, c, d, e, f] { number(value) }
            case .close:
                integer(UInt8(4))
            }
        }
    }
    private mutating func solid(_ c: _RGBA) {
        integer(UInt8(0))
        colour(c)
    }

    package mutating func fill(_ shape: ListPath, _ c: _RGBA) {
        reaches(Self.box(shape))
        command(.fill)
        path(shape)
        solid(c)
    }
    package mutating func fill(_ shape: ListPath, from: CGPoint, to: CGPoint, stops: [(Double, _RGBA)]) {
        // (the host takes 1 to 255 stops: a gradient of none paints nothing, and one of more is cut)
        let stops = stops.prefix(Int(UInt8.max))
        guard !stops.isEmpty else { return }
        reaches(Self.box(shape))
        command(.fill)
        path(shape)
        integer(UInt8(1))
        for value in [from.x, from.y, to.x, to.y] { number(Double(value)) }
        integer(UInt8(stops.count))
        for (at, c) in stops {
            number(at)
            colour(c)
        }
    }
    /// A fill fading from a centre out to a radius, through the stops.
    package mutating func fill(_ shape: ListPath, centre: CGPoint, radius: Double, stops: [(Double, _RGBA)]) {
        let stops = stops.prefix(Int(UInt8.max))
        guard !stops.isEmpty else { return }
        reaches(Self.box(shape))
        command(.fill)
        path(shape)
        integer(UInt8(2))
        for value in [Double(centre.x), Double(centre.y), radius] { number(value) }
        integer(UInt8(stops.count))
        for (at, c) in stops {
            number(at)
            colour(c)
        }
    }
    /// How a line ends and how it turns: the values are the draw list's own (DrawList.h).
    package enum Cap: UInt8 { case butt, round, square }
    package enum Join: UInt8 { case miter, round, bevel }

    /// A line `width` wide along the outline.
    package mutating func stroke(_ shape: ListPath, _ c: _RGBA, width: Double, cap: Cap = .round, join: Join = .round) {
        reaches(Self.box(shape).insetBy(dx: -width, dy: -width))
        command(.stroke)
        path(shape)
        number(width)
        integer(cap.rawValue)
        integer(join.rawValue)
        solid(c)
    }
    package mutating func shadow(_ shape: ListPath, _ c: _RGBA, sigma: Double, dx: Double, dy: Double) {
        reaches(Self.box(shape).offsetBy(dx: dx, dy: dy).insetBy(dx: -3 * sigma, dy: -3 * sigma))
        command(.shadow)
        path(shape)
        number(sigma)
        number(dx)
        number(dy)
        colour(c)
    }
    /// Words from a baseline, set at `size` in a family ("" for the application's own).
    package mutating func text(
        _ text: String, x: Double, baseline: Double, size: Double, weight: Int, family: String, italic: Bool,
        _ c: _RGBA
    ) {
        // (a line's box, generously: no character is wider than its size)
        reaches(CGRect(x: x, y: baseline - size * 1.2, width: size * Double(text.count), height: size * 1.6))
        command(.text)
        number(x)
        number(baseline)
        number(size)
        integer(UInt16(weight))
        integer(UInt8(italic ? 1 : 0))
        colour(c)
        string(family)
        string(text)
    }
    /// How a picture fills its box.
    package enum Fit: UInt8 { case stretch, fill, fit }

    /// A picture, by the name it was given the window with, in a box.
    package mutating func image(_ name: String, in box: CGRect, fit: Fit = .stretch, alpha: Double = 1) {
        reaches(box)
        command(.image)
        for value in [box.minX, box.minY, box.width, box.height] { number(Double(value)) }
        integer(fit.rawValue)
        number(alpha)
        string(name)
    }
    package mutating func clip(_ shape: ListPath) {
        command(.clip)
        path(shape)
    }
    package mutating func unclip() { command(.unclip) }
    /// The byte that closes a clip.
    package static var unclipCommand: UInt8 { Command.unclip.rawValue }
    /// The byte that closes an opacity group.
    package static var popOpacityCommand: UInt8 { Command.popOpacity.rawValue }
    package mutating func pushOpacity(_ alpha: Double) {
        command(.pushOpacity)
        number(alpha)
    }
    package mutating func popOpacity() { command(.popOpacity) }
    /// What is drawn until `popColourEffect` has its colours changed (what pictures hold, not).
    package mutating func pushColourEffect(_ effect: ColourEffect) { colourEffects.append(effect) }
    package mutating func popColourEffect() { _ = colourEffects.popLast() }
    /// The changes of colour open, the outermost first.
    package var openColourEffects: [ColourEffect] { colourEffects }
    /// What follows is mapped by x' = a x + c y + tx, y' = b x + d y + ty, until `popTransform`.
    package mutating func pushTransform(_ t: (a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double)) {
        command(.pushTransform)
        for value in [t.a, t.b, t.c, t.d, t.tx, t.ty] { number(value) }
        let own = CGAffineTransform(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty)
        transforms.append(own.concatenating(transforms.last ?? .identity))
    }
    package mutating func popTransform() {
        command(.popTransform)
        _ = transforms.popLast()
    }
    /// What shows under an outline of straight lines, through glass or a material (`Backdrop`).
    package mutating func glass(_ outline: ListPath, _ backdrop: Backdrop) {
        reaches(Self.box(outline))
        command(.glass)
        path(outline)
        for value in backdrop.numbers { number(value) }
    }
    /// What follows is blurred as one until `popBlur`, which writes down how far it reached: the host keeps a picture
    /// of that area.
    package mutating func pushBlur(sigma: Double) {
        command(.pushBlur)
        blurred.append((at: bytes.count, sigma: sigma, area: .null))
        for _ in 0..<4 { number(0) }
        number(sigma)
    }
    package mutating func popBlur() {
        command(.popBlur)
        guard let group = blurred.popLast(), !group.area.isNull else { return }
        // (in the coordinates the group was opened in, as far as the blur carries)
        let outer = (transforms.last ?? .identity).inverted()
        let area = group.area.applying(outer).insetBy(dx: -3 * group.sigma, dy: -3 * group.sigma).integral
        var written: [UInt8] = []
        for value in [area.minX, area.minY, area.width, area.height] {
            withUnsafeBytes(of: Float(value).bitPattern.littleEndian) { written.append(contentsOf: $0) }
        }
        bytes.replaceSubrange(group.at..<group.at + written.count, with: written)
    }
    /// Another list's commands, whole: its own pushes and pops are balanced. `reaching`: the box what it draws stays
    /// in, which a blurred group open here must be told (its commands are not read).
    package mutating func append(_ list: [UInt8], reaching area: CGRect? = nil) {
        if let area { reaches(area) }
        bytes.append(contentsOf: list)
    }
}

/// Components in sRGB, 0...1.
public struct _RGBA: Hashable, Sendable {
    public var red, green, blue, alpha: Double
    public init(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
    public init(hex: UInt32, alpha: Double = 1) {
        self.init(Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255, alpha)
    }
}
