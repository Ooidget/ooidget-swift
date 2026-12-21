// swift-format-ignore-file: AlwaysUseLowerCamelCase

// ImageIO's readers and writers of pictures, over the host's codecs (PNG, JPEG and what stb_image reads). A picture's
// properties are those of its size; its orientation is not read (EXIF is not), so it is told as not turned.
@_exported public import CoreGraphics
@_exported public import OoidgetCF
public import OoidgetCoreGraphics

public final class CGImageSource: @unchecked Sendable {
    let data: Data
    private(set) var image: CGImage?
    init(data: Data) {
        self.data = data
        image = CGImage(encoded: data)
    }
}

public let kCGImageSourceShouldCache: CFString = "kCGImageSourceShouldCache"
public let kCGImageSourceShouldCacheImmediately: CFString = "kCGImageSourceShouldCacheImmediately"
public let kCGImageSourceCreateThumbnailFromImageAlways: CFString = "kCGImageSourceCreateThumbnailFromImageAlways"
public let kCGImageSourceCreateThumbnailFromImageIfAbsent: CFString = "kCGImageSourceCreateThumbnailFromImageIfAbsent"
public let kCGImageSourceCreateThumbnailWithTransform: CFString = "kCGImageSourceCreateThumbnailWithTransform"
public let kCGImageSourceThumbnailMaxPixelSize: CFString = "kCGImageSourceThumbnailMaxPixelSize"
public let kCGImagePropertyPixelWidth: CFString = "PixelWidth"
public let kCGImagePropertyPixelHeight: CFString = "PixelHeight"
public let kCGImagePropertyOrientation: CFString = "Orientation"
public let kCGImageDestinationLossyCompressionQuality: CFString = "kCGImageDestinationLossyCompressionQuality"

public func CGImageSourceCreateWithData(_ data: CFData, _ options: CFDictionary?) -> CGImageSource? {
    let source = CGImageSource(data: data as Data)
    return source.image == nil ? nil : source
}
public func CGImageSourceCreateWithURL(_ url: CFURL, _ options: CFDictionary?) -> CGImageSource? {
    guard let data = try? Data(contentsOf: url as URL) else { return nil }
    return CGImageSourceCreateWithData(data as CFData, options)
}
public func CGImageSourceGetCount(_ source: CGImageSource) -> Int { source.image == nil ? 0 : 1 }

public enum CGImageSourceStatus: Int32, Sendable {
    case statusUnexpectedEOF = -5
    case statusInvalidData = -4
    case statusUnknown = -3
    case statusReadingHeader = -2
    case statusIncomplete = -1
    case statusComplete = 0
}

public func CGImageSourceGetType(_ source: CGImageSource) -> CFString? {
    let bytes = [UInt8](source.data.prefix(8))
    if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "public.png" }
    if bytes.starts(with: [0xFF, 0xD8]) { return "public.jpeg" }
    return nil
}

public func CGImageSourceGetStatusAtIndex(_ source: CGImageSource, _ index: Int) -> CGImageSourceStatus {
    index == 0 && source.image != nil ? .statusComplete : .statusInvalidData
}

public func CGImageSourceCopyPropertiesAtIndex(_ source: CGImageSource, _ index: Int, _ options: CFDictionary?)
    -> CFDictionary?
{
    guard index == 0, let image = source.image else { return nil }
    return [kCGImagePropertyPixelWidth: image.width, kCGImagePropertyPixelHeight: image.height] as CFDictionary
}

public func CGImageSourceCreateImageAtIndex(_ source: CGImageSource, _ index: Int, _ options: CFDictionary?)
    -> CGImage?
{
    index == 0 ? source.image : nil
}

public func CGImageSourceCreateThumbnailAtIndex(_ source: CGImageSource, _ index: Int, _ options: CFDictionary?)
    -> CGImage?
{
    guard index == 0, let image = source.image else { return nil }
    let longest =
        ((options as? [String: Any])?[kCGImageSourceThumbnailMaxPixelSize] as? Int) ?? max(image.width, image.height)
    let scale = min(1, Double(longest) / Double(max(image.width, image.height, 1)))
    guard scale < 1 else { return image }
    let (width, height) = (max(1, Int(Double(image.width) * scale)), max(1, Int(Double(image.height) * scale)))
    guard
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()
}

public final class CGImageDestination: @unchecked Sendable {
    let data: NSMutableData
    let type: String
    var quality = 0.8
    var image: CGImage?
    var finished = false
    init(data: NSMutableData, type: String) {
        self.data = data
        self.type = type
    }
}

public func CGImageDestinationCreateWithData(
    _ data: CFMutableData, _ type: CFString, _ count: Int, _ options: CFDictionary?
)
    -> CGImageDestination?
{
    count == 1 ? CGImageDestination(data: data, type: type) : nil
}

public func CGImageDestinationAddImage(_ destination: CGImageDestination, _ image: CGImage, _ properties: CFDictionary?)
{
    destination.image = image
    if let quality = (properties as? [String: Any])?[kCGImageDestinationLossyCompressionQuality] as? Double {
        destination.quality = quality
    }
}

public func CGImageDestinationFinalize(_ destination: CGImageDestination) -> Bool {
    guard !destination.finished, let image = destination.image else { return false }
    let jpeg = destination.type.contains("jpeg")
    guard let bytes = image._encoded(jpeg ? .jpeg : .png, quality: Int((destination.quality * 100).rounded())) else {
        return false
    }
    destination.data.append(bytes)
    destination.finished = true
    return true
}
