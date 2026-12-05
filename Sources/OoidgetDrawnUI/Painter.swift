import Foundation
import OoidgetAppKit

/// An outline in the draw list's verbs.
struct Path {
    enum Verb: Equatable {
        case move(Double, Double)
        case line(Double, Double)
        case cubic(Double, Double, Double, Double, Double, Double)
        case close
    }
    var verbs: [Verb] = []

    init(_ verbs: [Verb] = []) { self.verbs = verbs }

    /// A rectangle with circular corners (Apple's continuous ones are not drawn).
    static func rounded(_ r: CGRect, _ radius: Double) -> Path {
        let x0 = Double(r.minX)
        let y0 = Double(r.minY)
        let x1 = Double(r.maxX)
        let y1 = Double(r.maxY)
        let radius = max(0, min(radius, Double(r.width) / 2, Double(r.height) / 2))
        guard radius > 0 else { return Path([.move(x0, y0), .line(x1, y0), .line(x1, y1), .line(x0, y1), .close]) }
        // (a quarter circle as a cubic: its control points this far along the tangents)
        let k = radius * (1 - 0.5522847498)
        return Path([
            .move(x0 + radius, y0), .line(x1 - radius, y0), .cubic(x1 - k, y0, x1, y0 + k, x1, y0 + radius),
            .line(x1, y1 - radius), .cubic(x1, y1 - k, x1 - k, y1, x1 - radius, y1),
            .line(x0 + radius, y1), .cubic(x0 + k, y1, x0, y1 - k, x0, y1 - radius),
            .line(x0, y0 + radius), .cubic(x0, y0 + k, x0 + k, y0, x0 + radius, y0), .close,
        ])
    }
}

/// A draw list being written: the bytes of ooidget-swift's host patch (its DrawList.h).
struct Painter {
    private(set) var bytes: [UInt8] = []

    private enum Command: UInt8 {
        case pushTransform = 1
        case popTransform, pushOpacity, popOpacity, clip, unclip, fill, stroke, shadow, text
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
    private mutating func path(_ path: Path) {
        integer(UInt8(0))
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

    mutating func fill(_ shape: Path, _ c: _RGBA) {
        command(.fill)
        path(shape)
        solid(c)
    }
    mutating func fill(_ shape: Path, from: CGPoint, to: CGPoint, stops: [(Double, _RGBA)]) {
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
    /// A line `width` wide along the outline, with round ends and joins.
    mutating func stroke(_ shape: Path, _ c: _RGBA, width: Double) {
        command(.stroke)
        path(shape)
        number(width)
        integer(UInt8(1))
        integer(UInt8(1))
        solid(c)
    }
    mutating func shadow(_ shape: Path, _ c: _RGBA, sigma: Double, dx: Double, dy: Double) {
        command(.shadow)
        path(shape)
        number(sigma)
        number(dx)
        number(dy)
        colour(c)
    }
    mutating func text(_ text: String, x: Double, baseline: Double, font: Font, italic: Bool, _ c: _RGBA) {
        command(.text)
        number(x)
        number(baseline)
        number(SubstituteFit.size(font))
        integer(UInt16(font.weight))
        integer(UInt8(italic ? 1 : 0))
        colour(c)
        string(font.mono ? AdapterFonts.mono : "")
        string(text)
    }
    mutating func clip(_ shape: Path) {
        command(.clip)
        path(shape)
    }
    mutating func unclip() { command(.unclip) }
    mutating func pushOpacity(_ alpha: Double) {
        command(.pushOpacity)
        number(alpha)
    }
    mutating func popOpacity() { command(.popOpacity) }
    mutating func pushTransform(scale: Double, around c: CGPoint) {
        command(.pushTransform)
        for value in [scale, 0, 0, scale, Double(c.x) * (1 - scale), Double(c.y) * (1 - scale)] { number(value) }
    }
    mutating func popTransform() { command(.popTransform) }
}
