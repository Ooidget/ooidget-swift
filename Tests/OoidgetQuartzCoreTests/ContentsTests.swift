import Foundation
import IOSurface
import OoidgetMetal
import Testing

@testable import OoidgetCoreGraphics
@testable import OoidgetQuartzCore

/// A picture of `width` x `height` pixels, BGRA premultiplied, each pixel's bytes given by `pixel(x, y)`.
private func picture(_ width: Int, _ height: Int, _ pixel: (Int, Int) -> [UInt8]) -> CGImage {
    var bytes: [UInt8] = []
    for y in 0..<height { for x in 0..<width { bytes += pixel(x, y) } }
    let info = CGBitmapInfo(
        rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    return CGImage(
        width: width, height: height, bytesPerRow: width * 4, bitmapInfo: info, colorSpace: nil, pixels: bytes)
}

private func drawn(_ layer: CALayer) -> [Drawn] {
    let context = CGContext()
    layer.render(in: context)
    context.finish()
    return Drawn.read(context.painter.bytes)
}

@Suite struct ContentsTests {
    /// Core Animation's contents are upright on screen whether or not the layer's geometry is flipped.
    @Test func aPictureIsDrawnUprightInTheBoundsFlippedOrNot() throws {
        for flipped in [false, true] {
            let layer = CALayer()
            layer.bounds = CGRect(x: 0, y: 0, width: 40, height: 20)
            layer.anchorPoint = .zero
            layer.isGeometryFlipped = flipped
            layer.contents = picture(4, 2) { _, y in y == 0 ? [0, 0, 255, 255] : [255, 0, 0, 255] }
            // (in a plain layer, as on screen: `render(in:)` of a flipped layer itself is the screen turned over)
            let screen = CALayer()
            screen.bounds = layer.bounds
            screen.anchorPoint = .zero
            screen.addSublayer(layer)
            let image = try #require(drawn(screen).images.first)
            #expect(image.box == CGRect(x: 0, y: 0, width: 40, height: 20), "flipped: \(flipped)")
            // (the first row, red, at the top of the screen: the smaller y of a list, whose y goes down)
            #expect(image.firstRow == 0, "flipped: \(flipped)")
        }
    }

    @Test func gravityPlacesAndScalesThePicture() throws {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        layer.anchorPoint = .zero
        layer.contents = picture(20, 10) { _, _ in [0, 0, 0, 255] }
        layer.contentsGravity = .resizeAspect
        #expect(try #require(drawn(layer).images.first).box == CGRect(x: 0, y: 25, width: 100, height: 50))
        layer.contentsGravity = .resizeAspectFill
        #expect(try #require(drawn(layer).images.first).box == CGRect(x: -50, y: 0, width: 200, height: 100))
        layer.contentsGravity = .center
        layer.contentsScale = 2
        #expect(try #require(drawn(layer).images.first).box == CGRect(x: 45, y: 47.5, width: 10, height: 5))
        layer.contents = nil
        #expect(drawn(layer).images.isEmpty)
    }

    /// A surface's pixels are drawn under a name for each change of them, made once, and only the latest is kept.
    @Test func aSurfaceIsDrawnUnderANameForEachChange() throws {
        let surface = try #require(IOSurface(properties: [.width: 2, .height: 1, .bytesPerElement: 4]))
        surface.baseAddress.storeBytes(of: 0xFF00_00FF, as: UInt32.self)  // (blue, opaque: BGRA in memory)
        surface._contentsChanged()
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 2, height: 1)
        layer.contents = surface
        let first = try #require(drawn(layer).images.first).name
        #expect(_CGPictures.isLive(first) && drawn(layer).images.first?.name == first)
        let file = try #require(_CGPictures.file(named: first))
        // (an uncompressed TGA, rows from the top, its first pixel blue: B G R A)
        #expect(Array(file.prefix(3)) == [0, 0, 2] && file[16] == 32 && file[17] == 0x28)
        #expect(Array(file[18..<22]) == [255, 0, 0, 255] && file.count == 18 + 8)
        surface._contentsChanged()
        let second = try #require(drawn(layer).images.first).name
        #expect(second != first && _CGPictures.file(named: first) == nil && _CGPictures.file(named: second) != nil)
    }

    /// A live picture goes with what shows it: surfaces gone leave nothing behind.
    @Test func aSurfaceNothingShowsAnyMoreIsLetGoOf() throws {
        var name = ""
        try autoreleasing {
            let surface = try #require(IOSurface(properties: [.width: 2, .height: 1, .bytesPerElement: 4]))
            let layer = CALayer()
            layer.bounds = CGRect(x: 0, y: 0, width: 2, height: 1)
            layer.contents = surface
            name = try #require(drawn(layer).images.first).name
            #expect(_CGPictures.file(named: name) != nil)
            layer.contents = nil
        }
        #expect(_CGPictures.file(named: name) == nil)
    }

    private func autoreleasing(_ body: () throws -> Void) rethrows { try body() }

    /// Let go of and shown again with nothing changed, or shown by two layers, it is still there.
    @Test func aSurfaceShownAgainOrByTwoLayersKeepsItsPicture() throws {
        let surface = try #require(IOSurface(properties: [.width: 2, .height: 1, .bytesPerElement: 4]))
        let layers = [CALayer(), CALayer()]
        for layer in layers {
            layer.bounds = CGRect(x: 0, y: 0, width: 2, height: 1)
            layer.contents = surface
        }
        let name = try #require(drawn(layers[0]).images.first).name
        layers[0].contents = nil
        layers[0].contents = surface
        #expect(drawn(layers[0]).images.first?.name == name && _CGPictures.file(named: name) != nil)
        _ = drawn(layers[1])
        layers[0].contents = nil
        #expect(_CGPictures.file(named: name) != nil)
    }

    @Test func aTGAKeepsColoursStraight() throws {
        let file = try #require(picture(1, 1) { _, _ in [0, 64, 128, 128] }._tgaFile())
        // (half-transparent red-ish: premultiplied 128 of 128 alpha is 255 straight)
        #expect(Array(file[18..<22]) == [0, 128, 255, 128])
    }
}

/// A texture that keeps what it is given.
private final class KeptTexture: MTLTexture {
    var label: String?
    var device: any MTLDevice { fatalError("no device") }
    var storageMode: MTLStorageMode { .shared }
    var allocatedSize: Int { 0 }
    var textureType: MTLTextureType { .type2D }
    var pixelFormat: MTLPixelFormat { .bgra8Unorm }
    let width: Int
    let height: Int
    var depth: Int { 1 }
    var mipmapLevelCount: Int { 1 }
    var sampleCount: Int { 1 }
    var arrayLength: Int { 1 }
    var usage: MTLTextureUsage { .shaderRead }
    var isFramebufferOnly: Bool { false }
    var given: [UInt8]?
    init(width: Int, height: Int) { (self.width, self.height) = (width, height) }
    func replace(region: MTLRegion, mipmapLevel level: Int, withBytes pixelBytes: UnsafeRawPointer, bytesPerRow: Int) {
        given = [UInt8](UnsafeRawBufferPointer(start: pixelBytes, count: bytesPerRow * region.size.height))
    }
    func replace(
        region: MTLRegion, mipmapLevel level: Int, slice: Int, withBytes pixelBytes: UnsafeRawPointer,
        bytesPerRow: Int, bytesPerImage: Int
    ) {}
    func getBytes(
        _ pixelBytes: UnsafeMutableRawPointer, bytesPerRow: Int, from region: MTLRegion, mipmapLevel level: Int
    ) {}
    func makeTextureView(pixelFormat: MTLPixelFormat) -> (any MTLTexture)? { nil }
    func makeTextureView(
        pixelFormat: MTLPixelFormat, textureType: MTLTextureType, levels levelRange: Range<Int>,
        slices sliceRange: Range<Int>
    ) -> (any MTLTexture)? { nil }
}

// (in the suite whose other test installs a rasterizer: there is one, and the suite is serialized)
extension GroupTests {
    /// The tree is drawn as a bitmap (its first row the top) and given to the texture the other way up, as Core
    /// Animation's renderer gives its bottom row first.
    @Test func aRendererGivesTheTextureItsRowsBottomFirst() throws {
        let texture = KeptTexture(width: 2, height: 2)
        // (a stand-in rasterizer: the top row of every bitmap it draws red, opaque)
        final class Calls: @unchecked Sendable { var count = 0 }
        let calls = Calls()
        _CGRasterizer.draw = { _, width, _, bytesPerRow, pixels, _, _, _ in
            calls.count += 1
            for x in 0..<width { pixels.storeBytes(of: 0xFFFF_0000, toByteOffset: x * 4, as: UInt32.self) }
            _ = bytesPerRow
            return true
        }
        defer { _CGRasterizer.draw = nil }
        let root = CALayer()
        root.bounds = CGRect(x: 0, y: 0, width: 2, height: 2)
        let renderer = CARenderer(mtlTexture: texture)
        renderer.layer = root
        renderer.bounds = root.bounds
        renderer.render()
        #expect(texture.given == nil, "a tree that draws nothing leaves the texture as it was")
        root.backgroundColor = CGColor(red: 1, green: 0, blue: 0, alpha: 1)
        renderer.render()
        let given = try #require(texture.given)
        // (drawn again unchanged, it is given the same pixels without rasterizing them again; not so once what the
        //  renderer draws with has changed)
        let drawnOnce = calls.count
        texture.given = nil
        renderer.render()
        #expect(texture.given == given && calls.count == drawnOnce)
        _CGRasterizer.changed()
        renderer.render()
        #expect(calls.count > drawnOnce)
        #expect(
            Array(given[8..<16]) == [0, 0, 255, 255, 0, 0, 255, 255] && Array(given[0..<8]) == [0, 0, 0, 0, 0, 0, 0, 0])
    }
}
