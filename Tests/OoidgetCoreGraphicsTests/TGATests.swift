import Foundation
import Testing

@testable import OoidgetCoreGraphics

@Suite struct TGATests {
    /// The TGA's pixels of an image `width` wide over `bytes`, rows of `bytesPerRow`.
    private func pixels(_ bytes: [UInt8], width: Int, height: Int, bytesPerRow: Int, info: UInt32) throws -> [UInt8] {
        let provider = try #require(CGDataProvider(data: Data(bytes) as CFData))
        let image = try #require(
            CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: info), provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent))
        let file = try #require(image._tgaFile())
        #expect(file.count == 18 + width * height * 4)
        return Array(file.dropFirst(18))
    }

    /// Each layout a bitmap comes in, with the bytes of one premultiplied pixel (red 64, green 32, blue 16 at alpha
    /// 128) in it, and what a TGA of it holds: blue, green, red, alpha, the colors straight.
    @Test(
        arguments: [
            (
                CGImageAlphaInfo.premultipliedFirst, CGBitmapInfo.byteOrder32Little, [16, 32, 64, 128],
                [32, 64, 128, 128]
            ),
            (.premultipliedFirst, .byteOrder32Big, [128, 64, 32, 16], [32, 64, 128, 128]),
            (.premultipliedLast, .byteOrder32Little, [128, 16, 32, 64], [32, 64, 128, 128]),
            (.premultipliedLast, .byteOrder32Big, [64, 32, 16, 128], [32, 64, 128, 128]),
            (.noneSkipFirst, .byteOrder32Little, [16, 32, 64, 7], [16, 32, 64, 255]),
            (.noneSkipLast, .byteOrder32Big, [64, 32, 16, 7], [16, 32, 64, 255]),
        ] as [(CGImageAlphaInfo, CGBitmapInfo, [UInt8], [UInt8])])
    func eachLayoutComesOutStraight(
        alpha: CGImageAlphaInfo, order: CGBitmapInfo, pixel: [UInt8], straight: [UInt8]
    ) throws {
        // (two rows of two, each with bytes after it that are not the picture's)
        let row = pixel + pixel + [9, 9, 9, 9]
        let made = try pixels(
            row + row, width: 2, height: 2, bytesPerRow: 12, info: alpha.rawValue | order.rawValue)
        #expect(made == straight + straight + straight + straight)
    }

    @Test func aClearPixelIsNothingAndAnOpaqueOneAsItIs() throws {
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let made = try pixels([5, 5, 5, 0, 1, 2, 3, 255], width: 2, height: 1, bytesPerRow: 8, info: info)
        #expect(made == [0, 0, 0, 0, 1, 2, 3, 255])
    }

    @Test func aPictureWithFewerPixelsThanItSaysHasNoFile() {
        func image(_ count: Int) -> CGImage {
            // (two rows of two, 12 bytes apart: the last row's end is at 20)
            CGImage(
                width: 2, height: 2, bytesPerRow: 12,
                bitmapInfo: CGBitmapInfo(alphaInfo: .premultipliedFirst).union(.byteOrder32Little), colorSpace: nil,
                pixels: [UInt8](repeating: 255, count: count))
        }
        #expect(image(19)._tgaFile() == nil)
        #expect(image(20)._tgaFile() != nil)
    }
}
