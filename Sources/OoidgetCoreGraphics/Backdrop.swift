public import Foundation

/// The materials: SwiftUI's five thicknesses and `.bar`, and an `NSVisualEffectView` of AppKit's popover and menu
/// materials. (macOS 27 draws its own popovers and menus as glass, not like these: tango tasks/mac/windows/glass.)
public enum _MaterialKind: CaseIterable, Sendable {
    case ultraThin, thin, regular, thick, ultraThick, bar, popover, menu
}

/// What glass or a material does to what shows under it. The numbers are measured: macOS 27.2.1's own compositor drew
/// each surface over flat, checkered, striped and edged backdrops (`CARenderer`, offscreen), and they are what matches
/// those pictures. Where they agree with the inputs SwiftUI gives Core Animation (tango tasks/mac/decompile.md, G8 to
/// G10 and G14), a comment says so. A blur's radius there is its Gaussian's standard deviation for `.regular`'s face
/// and the materials; `.clear`'s blurs do not follow that and are only fitted.
///
/// In straight sRGB, with `face` the backdrop blurred by `sigma` and `soft` blurred by `wide`, both normalized within
/// the surface's own box: `face` is lifted toward the lighter (`lift` > 0) or darker (`lift` < 0) of the two by |`lift`|,
/// then mixed with `soft` by `mix`. With Y the luma of that, a channel c becomes
/// `black + slope·Y + slope·saturation·(c − Y) − curve·Y²`, held between `floor` and `cap`. Pixels within `width` of
/// the edge are then taken from up to `bend` points further in. Lengths are in points.
///
/// A material saturates before it blurs instead (`early`): a light one then holds each channel under white, a dark one
/// over black, which shows over strongly colored content.
///
/// All of it is done in Display P3 where `displayP3` is 1, as the Mac's screen does: the backdrop is converted from sRGB
/// before the blurs, saturation and levels, and the result back after (tango tasks/mac/windows/glass, "Glass over gray
/// content is pixel for pixel the same on screen as offscreen. Over saturated colors it is not"). Gray content comes out
/// the same either way.
package struct Backdrop: Equatable {
    package var sigma = 0.0
    package var wide = 0.0
    package var lift = 0.0
    package var mix = 0.0
    package var black = 0.0
    package var slope = 1.0
    package var saturation = 1.0
    package var curve = 0.0
    package var floor = 0.0
    package var cap = 1.0
    package var bend = 0.0
    package var width = 0.0
    /// 0: the saturation is part of the levels; 1 or −1: done before the blur, held under white or over black.
    package var early = 0.0
    /// 1: the colors are worked on in Display P3, 0: in sRGB.
    package var displayP3 = 0.0
    /// The line around the outside, half a point wide.
    package var edge = _RGBA(0, 0, 0, 0)

    package init() {}

    /// The numbers in the order the host reads them (`Canvas::Glass`, host/patches/08).
    package var numbers: [Double] {
        [sigma, wide, lift, mix, black, slope, saturation, curve, floor, cap, bend, width, early, displayP3]
    }

    /// `.glassEffect` on a shape whose shorter side is `side`.
    ///
    /// `.regular`: G8's blur radius 5, its lighten (light) or darken (dark) of 0.9 and its blur opacity of 0.4; its
    /// black point in both appearances, and in dark its white point less a roll-off to the "maximum luma", which falls
    /// as the shape grows. `.clear`: G8's black and white points; its blurs of 12 and 22 are fitted to the pictures,
    /// which G8's radius of 5.56 does not give by any reading tried. The bend's amount is less than G9's inner
    /// refraction amount; its height is G9's.
    package static func glass(clear: Bool, dark: Bool, side: Double) -> Backdrop {
        let side = max(0, side)
        var made = Backdrop()
        if clear {
            made.sigma = 12
            made.wide = 22
            made.mix = 0.3
            made.black = dark ? 0.0975 : 0.28
            made.slope = dark ? 0.7125 : 0.675
            made.saturation = 1.33
            made.bend = min(side / 3, 27)
            made.width = min(side / 2, 20)
            made.displayP3 = 1
            return made
        }
        made.sigma = 5
        made.wide = 18
        made.lift = dark ? -0.9 : 0.9
        made.mix = 0.4
        made.black = dark ? 0.08 : 0.52
        made.slope = dark ? 1.045 : 0.42
        made.saturation = dark ? 1.1 : 2.2
        // (white comes out at `white`: 0.706 up to 56 pt, 0.604 at 80, 0.447 from 140 on)
        if dark { made.curve = made.black + made.slope - white(side) }
        made.bend = min(side / 4, 15)
        made.width = min(side / 4, 20)
        made.edge = _RGBA(0, 0, 0, dark ? 0.34 : 0.21)
        made.displayP3 = 1
        return made
    }

    /// The glass of a real `NSPopover` and `NSMenu` on macOS 27, fitted to the Mac's screen with an empty one over
    /// checkered, edged, striped and flat backdrops (tango tasks/mac/glass-probe/fit_panels.py, which says how). Both are
    /// two blurs, lifted toward the lighter (light) or darker (dark) and mixed as `.regular` is, then levels; the popover
    /// is near `.clear`'s levels with a single wide blur, the menu has the sharper face and a curve of its own (black,
    /// gray and white at 0.533, 0.796 and 0.996 in light; 0.125, 0.455 and 0.478 in dark). Not fitted: the rim.
    package static func panel(_ kind: _MaterialKind, dark: Bool) -> Backdrop {
        var made = Backdrop()
        made.displayP3 = 1
        switch (kind, dark) {
        case (.popover, false):
            (made.sigma, made.wide, made.lift, made.mix) = (11.625, 18, 0.7, 0.8125)
            (made.black, made.slope, made.saturation) = (0.278, 0.676, 1.27)
        case (.popover, true):
            (made.sigma, made.wide, made.lift, made.mix) = (9.5, 18.5, -0.95, 0.8)
            (made.black, made.slope, made.saturation) = (0.098, 0.713, 1.27)
        case (.menu, false):
            (made.sigma, made.wide, made.lift, made.mix) = (5.75, 18, 0.9, 0.5)
            (made.black, made.slope, made.saturation, made.curve) = (0.533, 0.589, 1.33, 0.126)
        case (.menu, true):
            (made.sigma, made.wide, made.lift, made.mix) = (5.75, 18, -0.9, 0.5)
            (made.black, made.slope, made.saturation, made.curve) = (0.1255, 0.966, 1, 0.614)
        default: return material(kind, dark: dark)
        }
        return made
    }

    private static func white(_ side: Double) -> Double {
        let known = [(56.0, 0.706), (80, 0.604), (140, 0.447)]
        guard let above = known.firstIndex(where: { side <= $0.0 }) else { return known[known.count - 1].1 }
        guard above > 0 else { return known[0].1 }
        let (low, high) = (known[above - 1], known[above])
        return low.1 + (high.1 - low.1) * (side - low.0) / (high.0 - low.0)
    }

    /// A material: saturated and blurred (G14's radius 60; 30 for AppKit's two), then laid between a black and a white
    /// point. A light one is held under its white, a dark one over its black.
    package static func material(_ material: _MaterialKind, dark: Bool) -> Backdrop {
        // (black, slope, saturation, cap) in light; (black, slope, saturation) in dark
        let (light, shade): ((Double, Double, Double, Double), (Double, Double, Double)) =
            switch material {
            case .ultraThin: ((0.348, 0.637, 1.7, 1), (0.074, 0.578, 1.6))
            case .thin: ((0.463, 0.521, 1.9, 0.961), (0.092, 0.475, 1.9))
            case .regular: ((0.583, 0.395, 2, 0.945), (0.107, 0.376, 2.1))
            case .thick: ((0.694, 0.281, 2.1, 0.929), (0.123, 0.274, 2.3))
            case .ultraThick: ((0.812, 0.156, 2.2, 0.914), (0.139, 0.176, 2.4))
            // (opaque, as the Mac drew it)
            case .bar: ((1, 0, 1, 1), (30.0 / 255, 0, 1))
            case .popover: ((0.58, 0.4, 1, 0.945), (0.107, 0.376, 1))
            case .menu: ((0.694, 0.281, 1, 0.929), (0.121, 0.276, 1))
            }
        var made = Backdrop()
        made.early = dark ? -1 : 1
        // (the bar is opaque: nothing to work out)
        made.displayP3 = material == .bar ? 0 : 1
        made.sigma = material == .bar ? 0 : material == .popover || material == .menu ? 30 : 60
        if dark {
            (made.black, made.slope, made.saturation) = shade
            made.floor = shade.0
        } else {
            (made.black, made.slope, made.saturation, made.cap) = light
        }
        return made
    }
}

extension ListPath {
    /// The outline as straight lines, which is what the host reads a backdrop's from.
    package var lines: ListPath {
        var made: [Verb] = []
        var at = CGPoint.zero
        for verb in verbs {
            switch verb {
            case .move(let x, let y), .line(let x, let y):
                made.append(verb)
                at = CGPoint(x: x, y: y)
            case .cubic(let ax, let ay, let bx, let by, let x, let y):
                let points = [at, CGPoint(x: ax, y: ay), CGPoint(x: bx, y: by), CGPoint(x: x, y: y)]
                for step in 1...12 {
                    let t = Double(step) / 12
                    let u = 1 - t
                    let weights = [u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t]
                    let on = zip(points, weights).reduce(CGPoint.zero) {
                        CGPoint(x: $0.x + $1.0.x * $1.1, y: $0.y + $1.0.y * $1.1)
                    }
                    made.append(.line(on.x, on.y))
                }
                at = points[3]
            case .close: break
            }
        }
        return ListPath(made)
    }
}

extension CGContext {
    /// What is drawn so far under the path, shown through the backdrop.
    package func _backdrop(_ path: CGPath, _ backdrop: Backdrop) {
        _show(mapped(ListPath(cgPath: path)).lines, backdrop)
    }
}

/// sRGB's primaries to Display P3's, in linear light (the host's `DisplayP3.h` has the same numbers). Both share one
/// transfer curve.
package let _srgbToDisplayP3: [[Double]] = [
    [0.8224621, 0.1775380, 0.0], [0.0331941, 0.9668058, 0.0], [0.0170827, 0.0723974, 0.9105199],
]
