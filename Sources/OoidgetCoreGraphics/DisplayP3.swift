import Foundation

/// Display P3, which the Mac's screen composites in: blends, fades, edges and colour effects are worked out on colours
/// as P3 holds them (its numbers, sRGB's curve), and the host's canvas does the same (its `DisplayP3.h`, host patch 11).
/// A colour written to a draw list is sRGB, and the host takes it there; an effect that changes colours does it on the
/// P3 numbers first, then writes sRGB.
package enum _DisplayP3 {
    /// sRGB's primaries to Display P3's, in linear light (the host's `DisplayP3.h` has the same numbers).
    private static let toP3: [[Double]] = [
        [0.8224621, 0.1775380, 0.0], [0.0331941, 0.9668058, 0.0], [0.0170827, 0.0723974, 0.9105199],
    ]
    private static let fromP3: [[Double]] = [
        [1.2249401, -0.2249404, 0.0], [-0.0420569, 1.0420571, 0.0], [-0.0196376, -0.0786361, 1.0982735],
    ]
    private static let steps = 4096
    /// The curve and its inverse, sampled over 0...1 (a lookup between two entries is under 1e-5 off).
    private static let decode: [Double] = (0...steps).map { i in
        let v = Double(i) / Double(steps)
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    private static let encode: [Double] = (0...steps).map { i in
        let v = Double(i) / Double(steps)
        return v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1 / 2.4) - 0.055
    }

    private static func look(_ table: [Double], _ v: Double) -> Double {
        let at = min(max(v, 0), 1) * Double(steps)
        let i = min(Int(at), steps - 1)
        return table[i] + (table[i + 1] - table[i]) * (at - Double(i))
    }

    private static func through(_ m: [[Double]], _ c: _RGBA) -> _RGBA {
        if c.red == c.green && c.green == c.blue { return c }  // (gray is the same in both)
        let (r, g, b) = (look(decode, c.red), look(decode, c.green), look(decode, c.blue))
        func channel(_ row: [Double]) -> Double { look(encode, row[0] * r + row[1] * g + row[2] * b) }
        return _RGBA(channel(m[0]), channel(m[1]), channel(m[2]), c.alpha)
    }

    /// A colour's sRGB numbers as Display P3 numbers of the same colour.
    package static func from(sRGB c: _RGBA) -> _RGBA { through(toP3, c) }
    /// A Display P3 colour's numbers in sRGB, held to the gamut (what is outside it is clamped).
    package static func toSRGB(_ c: _RGBA) -> _RGBA { through(fromP3, c) }
}
