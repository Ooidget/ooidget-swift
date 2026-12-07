// swift-format-ignore-file: AlwaysUseLowerCamelCase

// Core Image with no filters: an image made of a picture is kept, a filter makes nothing (`outputImage` is nil), so
// what blurs or draws a code is left as it was, or says it could not.
@_exported public import CoreGraphics
public import Foundation

public final class CIImage: @unchecked Sendable {
    let picture: CGImage?
    public init(cgImage: CGImage) { picture = cgImage }
    public var extent: CGRect { picture.map { CGRect(x: 0, y: 0, width: $0.width, height: $0.height) } ?? .zero }
    public func clampedToExtent() -> CIImage { self }
    public func cropped(to rect: CGRect) -> CIImage { self }
    /// Not blurred: no filter runs here.
    public func applyingGaussianBlur(sigma: Double) -> CIImage { self }
}

public struct CIFormat: Hashable, Sendable {
    let name: String
    public static let RGBA8 = CIFormat(name: "RGBA8")
    public static let BGRA8 = CIFormat(name: "BGRA8")
}

public class CIFilter: @unchecked Sendable {
    public var outputImage: CIImage? { nil }
    public var message = Data()
    public var correctionLevel = "M"
    public class func qrCodeGenerator() -> CIFilter { CIFilter() }
    public init() {}
}

public final class CIContext: @unchecked Sendable {
    public struct Option: Hashable, RawRepresentable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let cacheIntermediates = Option(rawValue: "kCIContextCacheIntermediates")
        public static let useSoftwareRenderer = Option(rawValue: "kCIContextUseSoftwareRenderer")
    }
    public init(options: [Option: Any]? = nil) {}
    public func createCGImage(_ image: CIImage, from rect: CGRect) -> CGImage? { nil }
    public func createCGImage(_ image: CIImage, from rect: CGRect, format: CIFormat, colorSpace: CGColorSpace?)
        -> CGImage?
    {
        nil
    }
}
