import CoreImage
import Testing

@Suite struct CoreImageTests {
    /// As upstream softens what is behind a view: clamped, blurred, and a part of it cut out (y up from the bottom).
    @Test func aGaussianBlurSoftensAndCutsOut() throws {
        // (16 x 16: black, with the bottom quarter white)
        var pixels = [UInt8](repeating: 0, count: 16 * 16 * 4)
        for row in 0..<16 {
            for column in 0..<16 {
                let at = (row * 16 + column) * 4
                for channel in 0..<3 { pixels[at + channel] = row >= 12 ? 255 : 0 }
                pixels[at + 3] = 255
            }
        }
        let picture = try #require(CGImage(straightRGBA: pixels, width: 16, height: 16))
        let soft = CIImage(cgImage: picture).clampedToExtent().applyingGaussianBlur(sigma: 2)
        let bottom = try #require(CIContext().createCGImage(soft, from: CGRect(x: 0, y: 0, width: 16, height: 8)))
        #expect(bottom.width == 16 && bottom.height == 8)
        let column = (0..<8).map { Int(bottom._straightRGBA[($0 * 16 + 8) * 4]) }
        // (darker above, lighter below, the edge spread over several rows evenly about it, white carried on past the edge)
        #expect(abs(column[0] + column[7] - 255) <= 2)
        #expect(column == column.sorted())
        #expect(column[0] < 20 && column[7] > 235)
        #expect(column.filter { $0 > 20 && $0 < 235 }.count >= 3)
        #expect(bottom._straightRGBA[3] == 255)
    }
}
