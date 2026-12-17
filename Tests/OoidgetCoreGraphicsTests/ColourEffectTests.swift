import Foundation
import Testing

@testable import OoidgetCoreGraphics

// The numbers are macOS 27.2's for blue (0, 136, 255), its screen's: composited in Display P3 (tango's oracle,
// tasks/linux/oracle/cases.py, `h2_effect_*`, with its Mac side rendering in Display P3 as the screen does), the same
// formulas on the P3 numbers give them.

@Suite struct ColourEffectTests {
    private let blue = _RGBA(0, 136.0 / 255, 1)

    private func bytes(_ c: _RGBA) -> [Int] { [c.red, c.green, c.blue].map { Int(($0 * 255).rounded()) } }

    /// Within a level of what the Mac shows (it keeps 8 bits in P3 between steps).
    private func near(_ found: _RGBA, _ expected: [Int], _ at: SourceLocation = #_sourceLocation) {
        #expect(
            zip(bytes(found), expected).allSatisfy { abs($0 - $1) <= 1 }, "\(bytes(found)), not \(expected)",
            sourceLocation: at)
    }

    @Test func eachEffectChangesTheColoursAsTheMacDoes() {
        near(ColourEffect.brightness(0.2).apply(blue), [81, 187, 255])
        near(ColourEffect.contrast(0.5).apply(blue), [81, 132, 192])
        near(ColourEffect.saturation(1 - 1).apply(blue), [126, 126, 126])
        near(ColourEffect.saturation(0.3).apply(blue), [100, 129, 165])
        near(ColourEffect.hueRotation(radians: .pi / 2).apply(blue), [255, 64, 197])
        near(ColourEffect.invert.apply(blue), [208, 116, 0])
    }

    @Test func multiplyingGoesByTheDisplayP3NumbersOfTheColour() {
        near(ColourEffect.multiply(_RGBA(1, 0, 0)).apply(blue), [58, 25, 34])
        near(ColourEffect.multiply(_RGBA(1, 204.0 / 255, 0)).apply(blue), [35, 110, 63])
        // (grays are the same in both)
        near(ColourEffect.multiply(_RGBA(0.5, 0.5, 0.5)).apply(blue), [8, 68, 127])
        #expect(ColourEffect.multiply(_RGBA(1, 1, 1, 0.5)).apply(blue).alpha == 0.5)
    }

    @Test func aColourKeepsItsAlphaAndStaysWithinRange() {
        let faint = _RGBA(0.9, 0.5, 0.1, 0.25)
        for effect in [
            ColourEffect.brightness(0.5), .contrast(3), .saturation(4), .hueRotation(radians: 1), .invert,
        ] {
            let changed = effect.apply(faint)
            #expect(changed.alpha == 0.25)
            #expect([changed.red, changed.green, changed.blue].allSatisfy { 0...1 ~= $0 })
        }
    }

    @Test func aGradientIsBlendedInOklabThroughMoreStops() {
        let red = _RGBA(hex: 0xFF383C)
        let stops = Perceptual.stops([(0, red), (1, blue)])
        #expect(stops.count == 65)
        #expect(stops.first?.0 == 0 && stops.last?.0 == 1)
        // (halfway: 171, 121, 169 on the Mac, where blending the numbers gives 127, 96, 158)
        let middle = bytes(stops[32].1)
        #expect(zip(middle, [171, 121, 169]).allSatisfy { abs($0 - $1) <= 2 })
        // (as many as the host takes, at most)
        let many = (0..<20).map { (Double($0) / 19, $0 % 2 == 0 ? red : blue) }
        #expect(Perceptual.stops(many).count <= 255)
        #expect(Perceptual.stops([(0.5, red)]).count == 1)
    }

    @Test func aTranslucentColourBlendsWithoutDarkeningToTheEmptyOne() {
        let clear = _RGBA(0, 0, 0, 0)
        let red = _RGBA(1, 0, 0)
        let half = bytes(Perceptual.stops([(0, clear), (1, red)])[32].1)
        // (the colour of the one that is there, not a gray between them)
        #expect(half[0] > 250)
        #expect(half[1] < 5 && half[2] < 5)
    }

    @Test func aCoreGraphicsGradientIsBlendedInSRGBAndSwiftUIsIsNot() {
        // (the host blends the stops it is given: Core Graphics' are two, SwiftUI's go through `Perceptual` first)
        func stopCount(_ stops: [(Double, _RGBA)]) -> UInt8 {
            var solid = Painter()
            solid.fill(ListPath.rounded(CGRect(x: 0, y: 0, width: 4, height: 4), 0), blue)
            var graded = Painter()
            graded.fill(
                ListPath.rounded(CGRect(x: 0, y: 0, width: 4, height: 4), 0), from: .zero, to: CGPoint(x: 4, y: 0),
                stops: stops)
            // (the command, the outline, then the kind of paint and its four numbers: the count follows)
            let path = solid.bytes.count - 1 - 1 - 4
            return graded.bytes[1 + path + 1 + 16]
        }
        let two: [(Double, _RGBA)] = [(0, _RGBA(1, 0, 0)), (1, blue)]
        #expect(stopCount(two) == 2)
        #expect(stopCount(Perceptual.stops(two)) == 65)
    }

    @Test func stackedEffectsAreOneTripThroughDisplayP3() {
        // (inverted twice, blue is blue: not clamped to sRGB between the two, where 208, 116, 0 inverted is 47, 139, 255)
        near(ColourEffect.apply([.invert, .invert], to: blue), [0, 136, 255])
        // (hue, then inversion, on the P3 numbers throughout: the one trip in and the one out)
        let hue = ColourEffect.hueRotation(radians: .pi / 2)
        let chained = ColourEffect.apply([.invert, hue], to: blue)  // (the hue first: it is the inner one)
        let direct = _DisplayP3.toSRGB(ColourEffect.invert.changed(hue.changed(_DisplayP3.from(sRGB: blue))))
        #expect(bytes(chained) == bytes(direct))
        #expect(bytes(chained) != bytes(ColourEffect.invert.apply(hue.apply(blue))))
        #expect(ColourEffect.apply([], to: blue) == blue)
    }

    @Test func aPictureTakesTheEffectsOutermostFirst() throws {
        let image = try #require(CGImage(straightRGBA: [0, 136, 255, 255], width: 1, height: 1))
        let inverted = image.applying([.invert])
        // (the Mac's [208, 116, 0] on its screen, within a level)
        let one = inverted._straightPixel(x: 0, y: 0)!
        #expect(abs(Int(one.0) - 208) <= 1 && abs(Int(one.1) - 116) <= 1 && one.2 == 0 && one.3 == 255)
        // (the inner one first: brightened, then inverted)
        let both = image.applying([.invert, .brightness(0.2)])
        let two = both._straightPixel(x: 0, y: 0)!
        #expect(abs(Int(two.0) - 156) <= 1 && abs(Int(two.1) - 65) <= 1 && two.2 == 0 && two.3 == 255)
        #expect(image.applying([]) === image)
        // (asked again, the same picture)
        #expect(image.applying([.invert]) === inverted)
    }

    @Test func aPainterChangesWhatItWritesWhileAnEffectIsOpen() {
        var plain = Painter()
        plain.fill(ListPath.rounded(CGRect(x: 0, y: 0, width: 4, height: 4), 0), blue)
        var changed = Painter()
        changed.pushColourEffect(.invert)
        changed.fill(ListPath.rounded(CGRect(x: 0, y: 0, width: 4, height: 4), 0), blue)
        changed.popColourEffect()
        var after = Painter()
        after.fill(ListPath.rounded(CGRect(x: 0, y: 0, width: 4, height: 4), 0), blue)
        #expect(plain.bytes != changed.bytes)
        #expect(plain.bytes.count == changed.bytes.count)
        #expect(plain.bytes == after.bytes)
        // (the colour is the last four bytes, its number least first: alpha, blue, green, red)
        let end = Array(changed.bytes.suffix(4))
        #expect(end[0] == 255 && end[1] == 0 && abs(Int(end[2]) - 116) <= 1 && abs(Int(end[3]) - 208) <= 1, "\(end)")
    }
}
