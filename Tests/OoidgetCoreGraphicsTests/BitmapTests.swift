import Foundation
import Testing

@testable import OoidgetCoreGraphics

/// Bitmap contexts over a stand-in for the host's renderer: it paints one premultiplied colour where the test says, in
/// the format it is given, and keeps each list.
@Suite(.serialized) struct BitmapTests {
    private final class Seen: @unchecked Sendable {
        var lists: [[UInt8]] = []
        var formats: [_CGRasterizer.Format] = []
        var regions: [_CGRasterizer.Region] = []
    }

    /// The stand-in installed for the test's length: `paint` is premultiplied RGBA.
    private func withRenderer<T>(
        paint: [UInt8], only: @escaping @Sendable (Int, Int) -> Bool = { _, _ in true }, _ body: (Seen) throws -> T
    ) rethrows -> T {
        let seen = Seen()
        _CGRasterizer.draw = { list, width, height, bytesPerRow, pixels, format, region, _ in
            seen.lists.append(list)
            seen.formats.append(format)
            seen.regions.append(region)
            let ordered = format == .rgbaPremultiplied ? paint : [paint[2], paint[1], paint[0], paint[3]]
            for y in 0..<height {
                for x in 0..<width
                where only(x, y) && region.x <= x && x < region.x + region.width
                    && region.y <= y && y < region.y + region.height
                {
                    let pixel = pixels.advanced(by: y * bytesPerRow + x * 4).assumingMemoryBound(to: UInt8.self)
                    for i in 0..<4 { pixel[i] = ordered[i] }
                }
            }
            return true
        }
        defer { _CGRasterizer.draw = nil }
        return try body(seen)
    }

    private func context(
        _ info: UInt32, data: UnsafeMutableRawPointer? = nil, size: Int = 2,
        space: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    ) -> CGContext? {
        CGContext(
            data: data, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: info)
    }

    private func fillAll(_ context: CGContext) {
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
    }

    private static let little = CGBitmapInfo.byteOrder32Little.rawValue
    private static let corner: @Sendable (Int, Int) -> Bool = { x, y in x == 0 && y == 0 }

    @Test func withoutARendererThereIsNoBitmap() {
        #expect(context(CGImageAlphaInfo.premultipliedLast.rawValue) == nil)
    }

    @Test func whatItCannotDrawIsRefused() {
        withRenderer(paint: [0, 0, 0, 0]) { _ in
            #expect(context(CGImageAlphaInfo.last.rawValue) == nil)
            #expect(context(CGImageAlphaInfo.alphaOnly.rawValue) == nil)
            #expect(
                CGContext(
                    data: nil, width: 2, height: 2, bitsPerComponent: 16, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: 1) == nil)
            #expect(
                context(
                    CGImageAlphaInfo.premultipliedLast.rawValue,
                    space: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!) == nil)
            #expect(
                CGContext(
                    data: nil, width: Int.max / 2, height: 2, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: 1) == nil)
            #expect(CGColorSpace(name: "no such space") == nil)
        }
    }

    @Test(
        arguments: [
            // (layout, the pixel in memory, the format the renderer is given)
            (CGImageAlphaInfo.premultipliedLast.rawValue, [10, 20, 30, 128], _CGRasterizer.Format.rgbaPremultiplied),
            (CGImageAlphaInfo.premultipliedFirst.rawValue | little, [30, 20, 10, 128], .bgraPremultiplied),
            (CGImageAlphaInfo.premultipliedFirst.rawValue, [128, 10, 20, 30], .rgbaPremultiplied),
            (CGImageAlphaInfo.premultipliedLast.rawValue | little, [128, 30, 20, 10], .rgbaPremultiplied),
            (CGImageAlphaInfo.noneSkipLast.rawValue, [10, 20, 30, 255], .rgbaPremultiplied),
            (CGImageAlphaInfo.noneSkipFirst.rawValue | little, [30, 20, 10, 255], .bgraPremultiplied),
            (CGImageAlphaInfo.noneSkipFirst.rawValue, [255, 10, 20, 30], .rgbaPremultiplied),
            (CGImageAlphaInfo.noneSkipLast.rawValue | little, [255, 30, 20, 10], .rgbaPremultiplied),
        ] as [(UInt32, [UInt8], _CGRasterizer.Format)])
    func pixelsComeInTheLayoutAsked(info: UInt32, pixel: [UInt8], format: _CGRasterizer.Format) throws {
        try withRenderer(paint: [10, 20, 30, 128]) { seen in
            let bitmap = try #require(context(info))
            fillAll(bitmap)
            let image = try #require(bitmap.makeImage())
            #expect(Array(image.pixels.prefix(4)) == pixel)
            #expect(seen.formats == [format])
            #expect(image.width == 2 && image.height == 2 && image.bytesPerRow == 8)
        }
    }

    @Test func theCallersPixelsShowEachCallAndKeepWhatIsNotDrawnOver() throws {
        var pixels: [UInt8] = [10, 20, 30, 255, 40, 50, 60, 255, 70, 80, 90, 255, 1, 2, 3, 255]
        try withRenderer(paint: [0, 0, 255, 255], only: Self.corner) { seen in
            try pixels.withUnsafeMutableBytes { buffer in
                let bitmap = try #require(
                    context(CGImageAlphaInfo.premultipliedLast.rawValue, data: buffer.baseAddress))
                #expect(seen.lists.isEmpty)
                fillAll(bitmap)
                #expect(seen.lists.count == 1)
            }
        }
        #expect(pixels == [0, 0, 255, 255, 40, 50, 60, 255, 70, 80, 90, 255, 1, 2, 3, 255])
    }

    @Test func pixelsWrittenBetweenCallsStay() throws {
        try withRenderer(paint: [9, 9, 9, 255], only: Self.corner) { seen in
            let bitmap = try #require(context(CGImageAlphaInfo.premultipliedLast.rawValue))
            let pixels = try #require(bitmap.data).assumingMemoryBound(to: UInt8.self)
            pixels[4] = 77
            fillAll(bitmap)
            // (once `data` is out, each call is drawn at once)
            #expect(seen.lists.count == 1)
            #expect(pixels[0] == 9 && pixels[4] == 77)
            // (and only what is new is drawn the next time)
            fillAll(bitmap)
            #expect(seen.lists.count == 2)
            #expect(seen.lists[1].count == seen.lists[0].count)
            _ = bitmap.makeImage()
            #expect(seen.lists.count == 2)
        }
    }

    @Test func aBitmapIsYUpFromTheBottomLeftAndItsTransformStartsAsTheIdentity() throws {
        try withRenderer(paint: [0, 0, 0, 0]) { seen in
            let bitmap = try #require(context(CGImageAlphaInfo.premultipliedLast.rawValue, size: 4))
            #expect(bitmap.ctm == .identity)
            bitmap.setFillColor(gray: 0, alpha: 1)
            bitmap.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
            _ = bitmap.makeImage()
            // (the list's first point, a fill's: command, path kind, verb count, verb, x, y)
            let list = try #require(seen.lists.last)
            func float(_ at: Int) -> Float {
                Float(bitPattern: list[at..<at + 4].enumerated().reduce(UInt32(0)) { $0 | UInt32($1.1) << (8 * $1.0) })
            }
            #expect(float(7) == 0)
            #expect(float(11) == 4)
            bitmap.translateBy(x: 1, y: 2)
            #expect(bitmap.ctm == CGAffineTransform(translationX: 1, y: 2))
        }
    }

    @Test func clipsStillOpenAreOpenedAgainAndClosedEachTime() throws {
        try withRenderer(paint: [0, 0, 0, 0]) { seen in
            let bitmap = try #require(context(CGImageAlphaInfo.premultipliedLast.rawValue))
            bitmap.saveGState()
            bitmap.clip(to: CGRect(x: 0, y: 0, width: 1, height: 1))
            fillAll(bitmap)
            _ = bitmap.makeImage()
            let first = try #require(seen.lists.last)
            #expect(first.last == Painter.unclipCommand)
            fillAll(bitmap)
            _ = bitmap.makeImage()
            // (the second starts with the clip again, and closes it)
            let second = try #require(seen.lists.last)
            #expect(second.first == first.first)
            #expect(second.last == Painter.unclipCommand)
            // (a clip closed by restoring the state is closed once, by the list itself)
            bitmap.restoreGState()
            fillAll(bitmap)
            _ = bitmap.makeImage()
            let third = try #require(seen.lists.last)
            #expect(third.filter { $0 == Painter.unclipCommand }.count >= 1)
            #expect(third.first == first.first)
        }
    }

    @Test func aBitmapKeepsTheRendererItWasMadeWith() throws {
        let bitmap: CGContext = try withRenderer(paint: [1, 2, 3, 255]) { _ in
            try #require(context(CGImageAlphaInfo.premultipliedLast.rawValue))
        }
        #expect(_CGRasterizer.draw == nil)
        fillAll(bitmap)
        #expect(try #require(bitmap.makeImage()).pixels.prefix(4) == [1, 2, 3, 255])
    }

    @Test func onlyWhatTheDrawingReachesIsDrawn() throws {
        try withRenderer(paint: [0, 0, 0, 0]) { seen in
            let bitmap = try #require(context(CGImageAlphaInfo.premultipliedLast.rawValue, size: 100))
            bitmap.setFillColor(gray: 0, alpha: 1)
            // (y up: the lower left 10 x 10 is rows 90 to 100 from the top; a pixel more round it)
            bitmap.fill(CGRect(x: 0, y: 0, width: 10, height: 10))
            _ = bitmap.makeImage()
            #expect(seen.regions.last == _CGRasterizer.Region(x: 0, y: 89, width: 11, height: 11))
            // (a stroke reaches its mitred corners)
            bitmap.setStrokeColor(gray: 0, alpha: 1)
            bitmap.setLineWidth(2)
            bitmap.stroke(CGRect(x: 50, y: 50, width: 10, height: 10))
            _ = bitmap.makeImage()
            #expect(seen.regions.last == _CGRasterizer.Region(x: 39, y: 29, width: 32, height: 32))
            // (what lies outside the bitmap draws nothing)
            bitmap.fill(CGRect(x: 200, y: 200, width: 10, height: 10))
            _ = bitmap.makeImage()
            #expect(seen.regions.count == 2)
        }
    }

    @Test func aPathsQuadraticsAreDrawnAsCubics() throws {
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: 3, y: 0), control: CGPoint(x: 0, y: 3))
        let context = CGContext()
        context.addPath(path)
        context.setFillColor(gray: 0, alpha: 1)
        context.fillPath()
        #expect(context.painter.bytes.count > 0)
    }
}
