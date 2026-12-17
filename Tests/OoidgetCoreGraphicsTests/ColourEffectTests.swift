import Foundation
import Testing

@testable import OoidgetCoreGraphics

// The numbers are macOS 27.2's for blue (0, 136, 255) (tango's oracle: tasks/linux/oracle/cases.py, `h2_effect_*`,
// `h2_gradient_linear_h`).

@Suite struct ColourEffectTests {
    private let blue = _RGBA(0, 136.0 / 255, 1)

    private func bytes(_ c: _RGBA) -> [Int] { [c.red, c.green, c.blue].map { Int(($0 * 255).rounded()) } }

    @Test func eachEffectChangesTheColoursAsTheMacDoes() {
        #expect(bytes(ColourEffect.brightness(0.2).apply(blue)) == [51, 187, 255])
        #expect(bytes(ColourEffect.contrast(0.5).apply(blue)) == [64, 132, 191])
        #expect(bytes(ColourEffect.saturation(1 - 1).apply(blue)) == [116, 116, 116])
        #expect(bytes(ColourEffect.saturation(0.3).apply(blue)) == [81, 122, 157])
        #expect(bytes(ColourEffect.hueRotation(radians: .pi / 2).apply(blue)) == [255, 62, 231])
        #expect(bytes(ColourEffect.invert.apply(blue)) == [255, 119, 0])
    }

    @Test func multiplyingGoesByTheDisplayP3NumbersOfTheColour() {
        // (red is 234, 51, 35 in Display P3; yellow 247, 206, 70)
        #expect(bytes(ColourEffect.multiply(_RGBA(1, 0, 0)).apply(blue)) == [0, 27, 35])
        #expect(bytes(ColourEffect.multiply(_RGBA(1, 204.0 / 255, 0)).apply(blue)) == [0, 110, 70])
        // (grays are the same in both; half of 255 is 127.5, which the Mac shows as 127 and the one matrix of `Backdrop`
        //  and this (`_srgbToDisplayP3`, whose rows add up to 1) rounds to 128)
        let gray = bytes(ColourEffect.multiply(_RGBA(0.5, 0.5, 0.5)).apply(blue))
        #expect(gray[0] == 0 && gray[1] == 68 && abs(Int(gray[2]) - 127) <= 1)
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

    @Test func aPictureTakesTheEffectsOutermostFirst() throws {
        let image = try #require(CGImage(straightRGBA: [0, 136, 255, 255], width: 1, height: 1))
        let inverted = image.applying([.invert])
        #expect(inverted._straightPixel(x: 0, y: 0)! == (255, 119, 0, 255))
        // (the inner one first: brightened, then inverted)
        let both = image.applying([.invert, .brightness(0.2)])
        #expect(both._straightPixel(x: 0, y: 0)! == (204, 68, 0, 255))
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
        #expect(Array(changed.bytes.suffix(4)) == [255, 0, 119, 255])
    }
}
