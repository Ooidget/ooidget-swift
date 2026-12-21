// swift-format-ignore-file: AlwaysUseLowerCamelCase

// Core Image with one filter, the Gaussian blur that what is behind a view is softened with. Any other filter makes
// nothing (`outputImage` is nil), so what would draw a code is left as it was, or says it could not.
@_exported public import CoreGraphics
public import Foundation

/// A picture and what is to be done to it. Coordinates are y up from the bottom left, as Core Image's.
public final class CIImage: @unchecked Sendable {
    let picture: CGImage?
    /// The blur's standard deviation in pixels, and the part of the picture that is wanted.
    let sigma: Double
    public let extent: CGRect

    public init(cgImage: CGImage) {
        picture = cgImage
        sigma = 0
        extent = CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height)
    }
    private init(_ picture: CGImage?, sigma: Double, extent: CGRect) {
        self.picture = picture
        self.sigma = sigma
        self.extent = extent
    }
    /// The edges are carried on past the picture when it is blurred, whether this is asked or not.
    public func clampedToExtent() -> CIImage { self }
    public func cropped(to rect: CGRect) -> CIImage { CIImage(picture, sigma: sigma, extent: rect) }
    public func applyingGaussianBlur(sigma more: Double) -> CIImage {
        CIImage(picture, sigma: (sigma * sigma + max(0, more) * max(0, more)).squareRoot(), extent: extent)
    }
}

public struct CIFormat: Hashable, Sendable {
    let name: String
    public static let RGBA8 = CIFormat(name: "RGBA8")
    public static let BGRA8 = CIFormat(name: "BGRA8")
}

public let kCIInputImageKey = "inputImage"
public let kCIInputCenterKey = "inputCenter"
public let kCIInputRadiusKey = "inputRadius"
public let kCIInputIntensityKey = "inputIntensity"

public struct CIVector: @unchecked Sendable {
    public var x: CGFloat
    public var y: CGFloat
    public var z: CGFloat
    public var w: CGFloat
    public init(x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0, w: CGFloat = 0) {
        self.x = x
        self.y = y
        self.z = z
        self.w = w
    }
    public init(x: CGFloat, y: CGFloat) {
        self.init(x: x, y: y, z: 0, w: 0)
    }
}

public class CIFilter: @unchecked Sendable {
    public let name: String
    public var outputImage: CIImage? { nil }
    public var message = Data()
    public var correctionLevel = "M"
    public class func qrCodeGenerator() -> CIFilter { CIFilter() }
    public init() { name = "" }
    public init?(name: String) {
        guard
            [
                "CIPerspectiveTransform", "CIGaussianBlur", "CIQRCodeGenerator", "CIColorControls",
                "CIColorMatrix", "CISaturationBlendMode",
            ].contains(name)
        else { return nil }
        self.name = name
    }
    public func setValue(_ value: Any?, forKey key: String) {}
    public func value(forKey key: String) -> Any? { nil }
}

public final class CIContext: @unchecked Sendable {
    public struct Option: Hashable, RawRepresentable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let cacheIntermediates = Option(rawValue: "kCIContextCacheIntermediates")
        public static let useSoftwareRenderer = Option(rawValue: "kCIContextUseSoftwareRenderer")
    }
    public init(options: [Option: Any]? = nil) {}
    public func createCGImage(_ image: CIImage, from rect: CGRect) -> CGImage? {
        guard let picture = image.picture else { return nil }
        let width = picture.width
        let height = picture.height
        var pixels = picture._straightRGBA
        guard pixels.count == width * height * 4 else { return nil }
        GaussianBlur.blur(&pixels, width: width, height: height, sigma: image.sigma)
        // (rows run down from the top; the rectangle's y runs up from the bottom)
        let wanted = rect.integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard !wanted.isNull, wanted.width >= 1, wanted.height >= 1 else { return nil }
        let (left, top) = (Int(wanted.minX), height - Int(wanted.maxY))
        let (across, down) = (Int(wanted.width), Int(wanted.height))
        var part = [UInt8]()
        part.reserveCapacity(across * down * 4)
        for row in top..<top + down {
            part += pixels[(row * width + left) * 4..<(row * width + left + across) * 4]
        }
        return CGImage(straightRGBA: part, width: across, height: down)
    }
    public func createCGImage(_ image: CIImage, from rect: CGRect, format: CIFormat, colorSpace: CGColorSpace?)
        -> CGImage?
    {
        createCGImage(image, from: rect)
    }
}

/// A Gaussian blur as three box blurs along each axis (the box sizes Filter Effects 1 gives), on colors premultiplied
/// by their opacity, the picture's edges carried on past it.
enum GaussianBlur {
    static func blur(_ pixels: inout [UInt8], width: Int, height: Int, sigma: Double) {
        let size = Int((sigma * 3 * (2 * Double.pi).squareRoot() / 4 + 0.5).rounded(.down))
        guard size > 1, width > 0, height > 0 else { return }
        var values = [Float](repeating: 0, count: width * height * 4)
        for pixel in 0..<width * height {
            let alpha = Float(pixels[pixel * 4 + 3]) / 255
            for channel in 0..<3 { values[pixel * 4 + channel] = Float(pixels[pixel * 4 + channel]) * alpha }
            values[pixel * 4 + 3] = Float(pixels[pixel * 4 + 3])
        }
        // (an even box leans half a pixel: one way, then the other, then one a pixel wider and centred)
        let half = size / 2
        let (odd, even) = ([(half, half), (half, half)], [(half, half - 1), (half - 1, half)])
        let boxes = (size % 2 == 1 ? odd : even) + [(half, half)]
        for reach in boxes {
            box(&values, lines: height, length: width, step: 4, stride: width * 4, reach: reach)
            box(&values, lines: width, length: height, step: width * 4, stride: 4, reach: reach)
        }
        for pixel in 0..<width * height {
            let alpha = values[pixel * 4 + 3] / 255
            for channel in 0..<3 {
                let straight = alpha > 0 ? values[pixel * 4 + channel] / alpha : 0
                pixels[pixel * 4 + channel] = UInt8(min(max(straight, 0), 255).rounded())
            }
            pixels[pixel * 4 + 3] = UInt8(min(max(values[pixel * 4 + 3], 0), 255).rounded())
        }
    }

    /// One box reaching `before` and `after` each pixel, along every line: `lines` of them, `stride` apart, each
    /// `length` pixels `step` apart.
    private static func box(
        _ values: inout [Float], lines: Int, length: Int, step: Int, stride: Int, reach: (before: Int, after: Int)
    ) {
        var line = [Float](repeating: 0, count: length * 4)
        let (before, after) = reach
        let size = before + after + 1
        for index in 0..<lines {
            let start = index * stride
            for at in 0..<length {
                for channel in 0..<4 { line[at * 4 + channel] = values[start + at * step + channel] }
            }
            for channel in 0..<4 {
                func sample(_ at: Int) -> Float { line[min(max(at, 0), length - 1) * 4 + channel] }
                var sum: Float = 0
                for at in -before...after { sum += sample(at) }
                for at in 0..<length {
                    values[start + at * step + channel] = sum / Float(size)
                    sum += sample(at + after + 1) - sample(at - before)
                }
            }
        }
    }
}
