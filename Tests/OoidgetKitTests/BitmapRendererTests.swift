#if canImport(OoidgetCoreGraphics)
    import Foundation
    import OoidgetCoreGraphics
    import Testing

    @testable import OoidgetKit

    /// Core Graphics' bitmaps drawn by the host's canvas (host/patches/04), while the tests' app lives.
    @Suite struct BitmapRendererTests {
        private func bitmap(_ info: UInt32, data: UnsafeMutableRawPointer? = nil, size: Int = 8) -> CGContext? {
            CGContext(
                data: data, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)
        }

        private func pixel(_ image: CGImage, _ x: Int, _ y: Int) -> [UInt8] {
            let at = y * image.bytesPerRow + x * 4
            return Array(image.pixels[at..<at + 4])
        }

        @Test func aFilledRectIsDrawnWhereCoreGraphicsPutsIt() throws {
            try host.with { _, _ in
                let context = try #require(bitmap(CGImageAlphaInfo.premultipliedLast.rawValue))
                context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
                // (the lower left quarter: y is up from the bottom)
                context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
                let image = try #require(context.makeImage())
                #expect(pixel(image, 1, 6) == [255, 0, 0, 255])
                #expect(pixel(image, 6, 1) == [0, 0, 0, 0])
                #expect(pixel(image, 1, 1) == [0, 0, 0, 0])
            }
        }

        @Test func halfCoverIsPremultipliedAndBGRAIsInItsOrder() throws {
            try host.with { _, _ in
                let little = CGBitmapInfo.byteOrder32Little.rawValue
                let context = try #require(bitmap(CGImageAlphaInfo.premultipliedFirst.rawValue | little))
                context.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 0.5))
                context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
                let image = try #require(context.makeImage())
                let p = pixel(image, 3, 3)
                // (B, G, R, A in memory; blue at half alpha is about 128 premultiplied)
                #expect(abs(Int(p[0]) - 128) <= 1 && p[1] == 0 && p[2] == 0 && abs(Int(p[3]) - 128) <= 1)
            }
        }

        @Test func whatWasThereStaysUnderWhatIsDrawn() throws {
            try host.with { _, _ in
                var pixels = [UInt8](repeating: 0, count: 8 * 8 * 4)
                for i in stride(from: 0, to: pixels.count, by: 4) {
                    pixels[i + 1] = 255
                    pixels[i + 3] = 255
                }
                try pixels.withUnsafeMutableBytes { buffer in
                    let context = try #require(
                        bitmap(CGImageAlphaInfo.premultipliedLast.rawValue, data: buffer.baseAddress))
                    context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
                    context.fill(CGRect(x: 4, y: 4, width: 4, height: 4))
                }
                // (upper right red, the rest the green it was)
                #expect(Array(pixels[(1 * 8 + 6) * 4..<(1 * 8 + 6) * 4 + 4]) == [255, 0, 0, 255])
                #expect(Array(pixels[(6 * 8 + 1) * 4..<(6 * 8 + 1) * 4 + 4]) == [0, 255, 0, 255])
            }
        }

        @Test func paddedRowsKeepTheirPaddingAndPixelsComeBackExactly() throws {
            try host.with { _, _ in
                let (size, rowBytes) = (16, 16 * 4 + 12)
                // (every alpha, with colours no more than it: premultiplied pixels of all kinds)
                var pixels = [UInt8](repeating: 0, count: rowBytes * size)
                var seed: UInt64 = 7
                func next() -> UInt8 {
                    seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                    return UInt8(truncatingIfNeeded: seed >> 33)
                }
                for y in 0..<size {
                    for x in 0..<size {
                        let at = y * rowBytes + x * 4
                        let alpha = UInt8((y * size + x) % 256)
                        for i in 0..<3 { pixels[at + i] = UInt8(Int(next()) % (Int(alpha) + 1)) }
                        pixels[at + 3] = alpha
                    }
                    for pad in (size * 4)..<rowBytes { pixels[y * rowBytes + pad] = 0xAB }
                }
                let before = pixels
                try pixels.withUnsafeMutableBytes { buffer in
                    let context = try #require(
                        CGContext(
                            data: buffer.baseAddress, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: rowBytes, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                    // (a fill that covers nothing, inside: the whole bitmap read and written back)
                    context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 0.001))
                    context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
                }
                #expect(pixels == before)
            }
        }

        @Test func aStrokedPathAndAClipAreDrawn() throws {
            try host.with { _, _ in
                let context = try #require(bitmap(CGImageAlphaInfo.premultipliedLast.rawValue, size: 16))
                context.saveGState()
                context.clip(to: CGRect(x: 0, y: 0, width: 8, height: 16))
                context.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
                context.setLineWidth(4)
                context.move(to: CGPoint(x: 0, y: 8))
                context.addLine(to: CGPoint(x: 16, y: 8))
                context.strokePath()
                context.restoreGState()
                let image = try #require(context.makeImage())
                #expect(pixel(image, 3, 8)[3] == 255)
                #expect(pixel(image, 12, 8)[3] == 0)
                #expect(pixel(image, 3, 2)[3] == 0)
            }
        }
    }
#endif
