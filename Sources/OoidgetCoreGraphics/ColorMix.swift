import Foundation

/// The space a colour changes in: SwiftUI's perceptual mix, which is Oklab with the components premultiplied by the
/// opacity.
package enum ColorMix {
    package static func components(_ color: _RGBA) -> [Double] {
        let (r, g, b) = (linear(color.red), linear(color.green), linear(color.blue))
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return [
            (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s) * color.alpha,
            (1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s) * color.alpha,
            (0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s) * color.alpha,
            color.alpha,
        ]
    }

    package static func color(_ components: [Double]) -> _RGBA {
        let alpha = min(max(components[3], 0), 1)
        guard components[3] > 0 else { return _RGBA(0, 0, 0, 0) }
        let (lightness, a, b) = (
            components[0] / components[3], components[1] / components[3], components[2] / components[3]
        )
        let l = pow3(lightness + 0.3963377774 * a + 0.2158037573 * b)
        let m = pow3(lightness - 0.1055613458 * a - 0.0638541728 * b)
        let s = pow3(lightness - 0.0894841775 * a - 1.2914855480 * b)
        return _RGBA(
            encoded(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
            encoded(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
            encoded(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s), alpha)
    }

    /// The top of a colour's own gradient: each of its parts raised, the less the nearer it is to full. (Fitted to the Mac's
    /// tops of eight colours, within 8 levels of 255: tango tasks/linux/oracle, `h2_gradient_color_*`.)
    package static func lighter(_ color: _RGBA) -> _RGBA {
        func raised(_ v: Double) -> Double { min(v + 0.18 * pow(max(1 - v, 0), 0.45), 1) }
        return _RGBA(raised(color.red), raised(color.green), raised(color.blue), color.alpha)
    }
    /// The bottom of a colour's own gradient: the colour; white, which cannot be raised, goes down instead.
    package static func base(_ color: _RGBA) -> _RGBA {
        isWhite(color) ? _RGBA(0.9, 0.9, 0.9, color.alpha) : color
    }
    package static func isWhite(_ color: _RGBA) -> Bool { min(color.red, color.green, color.blue) > 0.99 }

    private static func pow3(_ value: Double) -> Double { value * value * value }

    private static func linear(_ value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func encoded(_ value: Double) -> Double {
        let value = min(max(value, 0), 1)
        return value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055
    }
}
