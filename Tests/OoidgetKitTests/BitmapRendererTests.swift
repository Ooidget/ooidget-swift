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

        @Test func picturesGoThroughThePngAndJpegCodecsOfTheHost() throws {
            try host.with { _, _ in
                // (a 4 x 4 picture: a gradient in red, a half-clear column, an opaque corner)
                var rgba = [UInt8](repeating: 255, count: 4 * 4 * 4)
                for y in 0..<4 {
                    for x in 0..<4 {
                        let at = (y * 4 + x) * 4
                        rgba[at] = UInt8(x * 80)
                        rgba[at + 1] = UInt8(y * 60)
                        rgba[at + 2] = 40
                        rgba[at + 3] = x == 3 ? 128 : 255
                    }
                }
                let image = try #require(CGImage(straightRGBA: rgba, width: 4, height: 4))
                // (PNG keeps every pixel: what premultiplying lost at half alpha is the one step of rounding)
                let png = try #require(image._encoded(.png))
                #expect(Array(png.prefix(4)) == [0x89, 0x50, 0x4E, 0x47])
                let back = try #require(CGImage(encoded: png))
                #expect(back.width == 4 && back.height == 4)
                let again = back._straightRGBA
                for (a, b) in zip(rgba, again) { #expect(abs(Int(a) - Int(b)) <= 2) }
                // (JPEG is lossy and has no alpha: close, over white)
                let jpeg = try #require(image._encoded(.jpeg, quality: 95))
                #expect(Array(jpeg.prefix(2)) == [0xFF, 0xD8])
                let lossy = try #require(CGImage(encoded: jpeg))._straightRGBA
                #expect(abs(Int(lossy[(1 * 4 + 1) * 4]) - 80) <= 12)
                #expect(lossy[(1 * 4 + 3) * 4 + 3] == 255)
                // (not a picture: nothing)
                #expect(CGImage(encoded: Data("not a picture".utf8)) == nil)
                // (cropping and copying keep what is in them)
                let corner = try #require(back.cropping(to: CGRect(x: 1, y: 1, width: 2, height: 2)))
                #expect(corner.width == 2 && corner._straightRGBA[0] == back._straightRGBA[(1 * 4 + 1) * 4])
                #expect(try #require(back.copy())._straightRGBA == again)
            }
        }

        @Test func theHostsLoopRunsFromInsideACallUntilItIsToldToStop() throws {
            try host.with { app, _ in
                #expect(app.canRunNested)
                // (with no window nothing could end it: refused, not waited for)
                #expect(!app.runNested(until: { false }))
                let window = try Window(headless: app, width: 100, height: 50, bundle: testBundle.text, root: "page")
                defer { window.close() }
                var fired = 0
                var asked = 0
                let timer = try app.startTimer(ms: 15, repeats: true) { fired += 1 }
                defer { timer.cancel() }
                // (the shared app may hold a quit an earlier test's closed window left: the harness's loop takes it
                //  off first, as it does for its own tests. A quit meets a nested loop as it meets any: it ends it)
                #expect(runLoop(app, seconds: 5) { fired >= 1 })
                fired = 0
                let began = Date()
                // (done is asked first, and after each message: a timer's fire is one)
                let ran = app.runNested(until: {
                    asked += 1
                    return fired >= 2
                })
                #expect(ran && fired >= 2 && asked >= 3)
                #expect(Date().timeIntervalSince(began) < 3)
                // (already done: it returns at once)
                #expect(app.runNested(until: { true }))
            }
        }

        /// A 1 x 2 picture, red above blue, in a 4 x 4 bitmap's whole rect: the host is given its file by name.
        @Test func aPictureIsDrawnTheRightWayUpThroughTheHost() throws {
            try host.with { _, _ in
                let picture = try #require(
                    CGImage(straightRGBA: [255, 0, 0, 255, 0, 0, 255, 255], width: 1, height: 2))
                let context = try #require(bitmap(CGImageAlphaInfo.premultipliedLast.rawValue, size: 4))
                // (y up, as a bitmap's own space: the picture's first row is at the rect's top, the larger y)
                context.draw(picture, in: CGRect(x: 0, y: 0, width: 4, height: 4))
                let image = try #require(context.makeImage())
                #expect(pixel(image, 2, 0)[0] > 200 && pixel(image, 2, 0)[2] < 60)
                #expect(pixel(image, 2, 3)[2] > 200 && pixel(image, 2, 3)[0] < 60)
                // (turned over in the space, as a flipped view's is: the same rect, now upside down, as Core Graphics')
                let other = try #require(bitmap(CGImageAlphaInfo.premultipliedLast.rawValue, size: 4))
                other.translateBy(x: 0, y: 4)
                other.scaleBy(x: 1, y: -1)
                other.draw(picture, in: CGRect(x: 0, y: 0, width: 4, height: 4))
                let turned = try #require(other.makeImage())
                #expect(pixel(turned, 2, 0)[2] > 200 && pixel(turned, 2, 3)[0] > 200)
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
