public import Foundation
import Synchronization

/// Pictures' encoding and decoding, as the host does it: installed by whoever links the host (`OoidgetKit`), as the bitmap
/// renderer and the text measure are. Without it, no picture is decoded or encoded.
public enum _CGCodec {
    /// A decoded picture: straight RGBA from the top, rows `width * 4` bytes.
    public struct Decoded: Sendable {
        public var width: Int
        public var height: Int
        public var rgba: [UInt8]
        public init(width: Int, height: Int, rgba: [UInt8]) {
            (self.width, self.height, self.rgba) = (width, height, rgba)
        }
    }

    public enum Format: Int32, Sendable {
        case png = 0
        case jpeg = 1
    }

    public typealias Decode = @Sendable (_ bytes: Data) -> Decoded?
    public typealias Encode =
        @Sendable (_ rgba: [UInt8], _ width: Int, _ height: Int, _ format: Format, _ quality: Int) -> Data?

    private static let installed = Mutex<(decode: Decode?, encode: Encode?)>((nil, nil))

    public static func install(decode: Decode?, encode: Encode?) { installed.withLock { $0 = (decode, encode) } }

    public static func decode(_ bytes: Data) -> Decoded? { installed.withLock { $0.decode }?(bytes) }

    public static func encode(_ rgba: [UInt8], width: Int, height: Int, format: Format, quality: Int = 80) -> Data? {
        installed.withLock { $0.encode }?(rgba, width, height, format, quality)
    }
}

extension CGImage {
    /// A picture of straight RGBA pixels from the top (rows `width * 4` bytes), kept as premultiplied RGBA.
    public convenience init?(straightRGBA rgba: [UInt8], width: Int, height: Int) {
        guard width > 0, height > 0, rgba.count >= width * height * 4 else { return nil }
        var pixels = rgba
        for at in stride(from: 0, to: width * height * 4, by: 4) {
            let alpha = Int(pixels[at + 3])
            guard alpha < 255 else { continue }
            for i in 0..<3 { pixels[at + i] = UInt8((Int(pixels[at + i]) * alpha + 127) / 255) }
        }
        self.init(
            width: width, height: height, bytesPerRow: width * 4,
            bitmapInfo: CGBitmapInfo(alphaInfo: .premultipliedLast), colorSpace: CGColorSpace(name: CGColorSpace.sRGB),
            pixels: pixels)
    }

    /// A picture decoded from its file's bytes (PNG, JPEG, GIF, BMP...); nil where none is read.
    public convenience init?(encoded bytes: Data) {
        guard let decoded = _CGCodec.decode(bytes) else { return nil }
        self.init(straightRGBA: decoded.rgba, width: decoded.width, height: decoded.height)
    }

    /// The pixels as straight RGBA from the top, whatever layout the picture keeps.
    public var _straightRGBA: [UInt8] {
        var out = [UInt8](repeating: 0, count: width * height * 4)
        guard let layout = Bitmap.Layout(bitmapInfo) else { return out }
        for y in 0..<height {
            for x in 0..<width {
                let from = y * bytesPerRow + x * 4
                let to = (y * width + x) * 4
                let alpha = layout.skipsAlpha ? 255 : Int(pixels[from + layout.alpha])
                func part(_ i: Int) -> UInt8 {
                    guard !layout.skipsAlpha, alpha < 255 else { return pixels[from + i] }
                    return alpha == 0 ? 0 : UInt8(min(255, (Int(pixels[from + i]) * 255 + alpha / 2) / alpha))
                }
                out[to] = part(layout.red)
                out[to + 1] = part(layout.green)
                out[to + 2] = part(layout.blue)
                out[to + 3] = UInt8(alpha)
            }
        }
        return out
    }

    /// One pixel as straight RGBA from the top left; nil outside the picture.
    public func _straightPixel(x: Int, y: Int) -> (UInt8, UInt8, UInt8, UInt8)? {
        guard x >= 0, y >= 0, x < width, y < height, let layout = Bitmap.Layout(bitmapInfo) else { return nil }
        let at = y * bytesPerRow + x * 4
        let alpha = layout.skipsAlpha ? 255 : Int(pixels[at + layout.alpha])
        func part(_ i: Int) -> UInt8 {
            guard !layout.skipsAlpha, alpha < 255 else { return pixels[at + i] }
            return alpha == 0 ? 0 : UInt8(min(255, (Int(pixels[at + i]) * 255 + alpha / 2) / alpha))
        }
        return (part(layout.red), part(layout.green), part(layout.blue), UInt8(alpha))
    }

    /// The picture as a file: a PNG, or a JPEG at `quality` (1 to 100); nil where the host does not encode.
    public func _encoded(_ format: _CGCodec.Format, quality: Int = 80) -> Data? {
        _CGCodec.encode(_straightRGBA, width: width, height: height, format: format, quality: quality)
    }

    /// A picture of the same pixels.
    public func copy() -> CGImage? {
        CGImage(
            width: width, height: height, bytesPerRow: bytesPerRow, bitmapInfo: bitmapInfo, colorSpace: colorSpace,
            pixels: pixels)
    }

    /// The part of the picture in `rect` (whole pixels from the top left, as Core Graphics': the rect is rounded out).
    public func cropping(to rect: CGRect) -> CGImage? {
        guard rect.origin.x.isFinite, rect.origin.y.isFinite, rect.width.isFinite, rect.height.isFinite else {
            return nil
        }
        let box = rect.integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard !box.isNull, box.width >= 1, box.height >= 1 else { return nil }
        let (x0, y0, w, h) = (Int(box.minX), Int(box.minY), Int(box.width), Int(box.height))
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for row in 0..<h {
            let from = (y0 + row) * bytesPerRow + x0 * 4
            out.replaceSubrange(row * w * 4..<(row + 1) * w * 4, with: pixels[from..<from + w * 4])
        }
        return CGImage(
            width: w, height: h, bytesPerRow: w * 4, bitmapInfo: bitmapInfo, colorSpace: colorSpace, pixels: out)
    }
}

extension CGImage {
    /// The picture in another colour space: colours are drawn as sRGB whatever the space says, so it is the same picture.
    public func copy(colorSpace: CGColorSpace) -> CGImage? { self }
}
