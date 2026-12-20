import Foundation
import Synchronization

/// A change of every colour drawn in a group, as `brightness` and its kin ask: what is filled, stroked, set as text or
/// graded, and the pictures drawn (`CGImage.applying`). Not changed: what a native view or the host draws itself (glass,
/// materials).
package enum ColourEffect: Hashable {
    case brightness(Double)
    case contrast(Double)
    /// 0 is gray, 1 as it was.
    case saturation(Double)
    case hueRotation(radians: Double)
    case invert
    case multiply(_RGBA)

    /// The weights of the colours in a gray (Rec. 709), applied to the Display P3 numbers.
    private static let gray = (red: 0.2126, green: 0.7152, blue: 0.0722)

    /// The colour as the Mac draws it with the change: worked out on its Display P3 numbers (the screen composites
    /// there, and the same formulas give its colours: tango tasks/linux/oracle, `h2_effect_*`), then written as sRGB.
    package func apply(_ c: _RGBA) -> _RGBA {
        Self.apply([self], to: c)
    }

    /// A colour with `effects` (the outermost first) applied, the innermost first, all of it on the Display P3 numbers:
    /// taken there once and back once, not clamped to sRGB between two effects (two inversions of blue are blue).
    package static func apply(_ effects: [ColourEffect], to c: _RGBA) -> _RGBA {
        guard !effects.isEmpty else { return c }
        return _DisplayP3.toSRGB(effects.reversed().reduce(_DisplayP3.from(sRGB: c)) { $1.changed($0) })
    }

    /// The change itself, on colours already in Display P3 (and in it afterwards, held to 0...1).
    package func changed(_ c: _RGBA) -> _RGBA {
        func clamped(_ v: Double) -> Double { min(max(v, 0), 1) }
        func each(_ change: (Double) -> Double) -> _RGBA {
            _RGBA(clamped(change(c.red)), clamped(change(c.green)), clamped(change(c.blue)), c.alpha)
        }
        switch self {
        case .brightness(let amount): return each { $0 + amount }
        case .contrast(let amount): return each { ($0 - 0.5) * amount + 0.5 }
        case .saturation(let amount):
            let gray = Self.gray.red * c.red + Self.gray.green * c.green + Self.gray.blue * c.blue
            return each { gray + ($0 - gray) * amount }
        case .hueRotation(let radians):
            // (the matrix of SVG's feColorMatrix hueRotate, which is what macOS gives)
            let (cos, sin) = (Foundation.cos(radians), Foundation.sin(radians))
            return _RGBA(
                clamped(
                    (0.213 + cos * 0.787 - sin * 0.213) * c.red + (0.715 - cos * 0.715 - sin * 0.715) * c.green
                        + (0.072 - cos * 0.072 + sin * 0.928) * c.blue),
                clamped(
                    (0.213 - cos * 0.213 + sin * 0.143) * c.red + (0.715 + cos * 0.285 + sin * 0.140) * c.green
                        + (0.072 - cos * 0.072 - sin * 0.283) * c.blue),
                clamped(
                    (0.213 - cos * 0.213 - sin * 0.787) * c.red + (0.715 - cos * 0.715 + sin * 0.715) * c.green
                        + (0.072 + cos * 0.928 + sin * 0.072) * c.blue),
                c.alpha)
        case .invert: return each { 1 - $0 }
        case .multiply(let other):
            let p3 = _DisplayP3.from(sRGB: other)
            return _RGBA(c.red * p3.red, c.green * p3.green, c.blue * p3.blue, c.alpha * other.alpha)
        }
    }
}

extension CGImage {
    private struct Key: Hashable {
        let image: ObjectIdentifier
        let effects: [ColourEffect]
    }
    private static let changed = Mutex<[Key: (source: CGImage, changed: CGImage)]>([:])

    /// The picture with `effects` (the outermost first) applied to every pixel's colour; the picture itself where none.
    /// (Kept for the next frame: the last few.)
    package func applying(_ effects: [ColourEffect]) -> CGImage {
        guard !effects.isEmpty else { return self }
        let key = Key(image: ObjectIdentifier(self), effects: effects)
        if let known = Self.changed.withLock({ $0[key] }) { return known.changed }
        var rgba = _straightRGBA
        for at in stride(from: 0, to: rgba.count, by: 4) {
            let was = _RGBA(
                Double(rgba[at]) / 255, Double(rgba[at + 1]) / 255, Double(rgba[at + 2]) / 255,
                Double(rgba[at + 3]) / 255)
            let now = ColourEffect.apply(effects, to: was)
            for (index, value) in [now.red, now.green, now.blue].enumerated() {
                rgba[at + index] = UInt8((min(max(value, 0), 1) * 255).rounded())
            }
        }
        let made = CGImage(straightRGBA: rgba, width: width, height: height) ?? self
        Self.changed.withLock {
            if $0.count >= 16 { $0.removeAll() }
            // (the source is held so that its identifier is not given to another picture)
            $0[key] = (self, made)
        }
        return made
    }
}

/// How SwiftUI blends the colours of a gradient: in Oklab, with the colours' alpha counted (`ColorMix`), not in the sRGB
/// numbers, as the host and Core Graphics do. The host's own blending is kept between the many stops this puts in.
package enum Perceptual {
    /// Stops added between each pair, so that the host's straight lines between them stay within a level of the curve.
    private static let steps = 64
    /// The most stops the host takes.
    private static let most = Int(UInt8.max)

    /// The stops with more between them on straight lines in the colours' own numbers: the host's lines are Display P3's.
    package static func straight(_ stops: [(Double, _RGBA)]) -> [(Double, _RGBA)] {
        guard stops.count > 1 else { return stops }
        let steps = min(16, max(1, (most - 1) / (stops.count - 1)))
        var made: [(Double, _RGBA)] = []
        for ((at, a), (next, b)) in zip(stops, stops.dropFirst()) {
            for step in 0..<(a == b ? 1 : steps) {
                let t = Double(step) / Double(steps)
                func part(_ a: Double, _ b: Double) -> Double { a + (b - a) * t }
                made.append(
                    (
                        part(at, next),
                        _RGBA(part(a.red, b.red), part(a.green, b.green), part(a.blue, b.blue), part(a.alpha, b.alpha))
                    ))
            }
        }
        made.append(stops[stops.count - 1])
        return made
    }

    /// Whether the Mac takes only the middle of the curve between two colours, with straight lines to it: from or to black,
    /// and between grays. (Its pictures: tango tasks/linux/oracle, `h2_gradient_radial_*`, `h2_gradient_linear_*`.)
    private static func isCoarse(_ a: _RGBA, _ b: _RGBA) -> Bool {
        guard a.alpha > 0, b.alpha > 0 else { return false }
        func most(_ c: _RGBA) -> Double { max(c.red, c.green, c.blue) }
        func isGray(_ c: _RGBA) -> Bool { most(c) - min(c.red, c.green, c.blue) < 0.004 }
        return most(a) < 0.004 || most(b) < 0.004 || isGray(a) && isGray(b)
    }
    /// A straight line between two colours in a display's plain power of 2.2.
    private static func straight(_ a: _RGBA, _ b: _RGBA, _ at: Double) -> _RGBA {
        func part(_ a: Double, _ b: Double) -> Double {
            func power(_ v: Double) -> Double {
                let v = max(v, 0)
                return pow(v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4), 1 / 2.2)
            }
            let light = pow(power(a) + (power(b) - power(a)) * at, 2.2)
            return light <= 0.0031308 ? light * 12.92 : 1.055 * pow(light, 1 / 2.4) - 0.055
        }
        return _RGBA(
            part(a.red, b.red), part(a.green, b.green), part(a.blue, b.blue), a.alpha + (b.alpha - a.alpha) * at)
    }

    package static func stops(_ stops: [(Double, _RGBA)]) -> [(Double, _RGBA)] {
        guard stops.count > 1 else { return stops }
        let steps = min(Self.steps, max(1, (most - 1) / (stops.count - 1)))
        var made: [(Double, _RGBA)] = []
        for (first, second) in zip(stops, stops.dropFirst()) {
            if first.1 == second.1 || steps == 1 {
                made.append(first)
                continue
            }
            let (from, to) = (ColorMix.components(first.1), ColorMix.components(second.1))
            if isCoarse(first.1, second.1) {
                let middle = ColorMix.color(zip(from, to).map { ($0 + $1) / 2 })
                for step in 0..<steps {
                    let at = Double(step) / Double(steps)
                    made.append(
                        (
                            first.0 + (second.0 - first.0) * at,
                            at < 0.5 ? straight(first.1, middle, at * 2) : straight(middle, second.1, at * 2 - 1)
                        ))
                }
                continue
            }
            for step in 0..<steps {
                let at = Double(step) / Double(steps)
                made.append(
                    (first.0 + (second.0 - first.0) * at, ColorMix.color(zip(from, to).map { $0 + ($1 - $0) * at })))
            }
        }
        made.append(stops[stops.count - 1])
        return made
    }
}
