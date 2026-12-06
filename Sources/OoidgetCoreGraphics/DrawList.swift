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

    /// A rectangle with circular corners (Apple's continuous ones are not drawn).
    package static func rounded(_ r: CGRect, _ radius: Double) -> ListPath {
        let radius = max(0, min(radius, Double(r.width) / 2, Double(r.height) / 2))
        return rounded(r, x: radius, y: radius)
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

    package init() {}

    private enum Command: UInt8 {
        case pushTransform = 1
        case popTransform, pushOpacity, popOpacity, clip, unclip, fill, stroke, shadow, text, image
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
        command(.fill)
        path(shape)
        solid(c)
    }
    package mutating func fill(_ shape: ListPath, from: CGPoint, to: CGPoint, stops: [(Double, _RGBA)]) {
        // (the host takes 1 to 255 stops: a gradient of none paints nothing, and one of more is cut)
        let stops = stops.prefix(Int(UInt8.max))
        guard !stops.isEmpty else { return }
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
        command(.stroke)
        path(shape)
        number(width)
        integer(cap.rawValue)
        integer(join.rawValue)
        solid(c)
    }
    package mutating func shadow(_ shape: ListPath, _ c: _RGBA, sigma: Double, dx: Double, dy: Double) {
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
    /// What follows is mapped by x' = a x + c y + tx, y' = b x + d y + ty, until `popTransform`.
    package mutating func pushTransform(_ t: (a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double)) {
        command(.pushTransform)
        for value in [t.a, t.b, t.c, t.d, t.tx, t.ty] { number(value) }
    }
    package mutating func popTransform() { command(.popTransform) }
    /// Another list's commands, whole: its own pushes and pops are balanced.
    package mutating func append(_ list: [UInt8]) { bytes.append(contentsOf: list) }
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
