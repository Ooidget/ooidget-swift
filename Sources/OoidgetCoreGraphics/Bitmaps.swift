// swift-format-ignore-file: AlwaysUseLowerCamelCase

public import Foundation
@_exported public import OoidgetCF
import Synchronization

/// A colour space, by name. Only sRGB, linear sRGB, Display P3, generic gray and device RGB are known; colours are drawn
/// as sRGB whatever their space says.
public final class CGColorSpace: @unchecked Sendable, Hashable {
    public let name: CFString?

    public static let sRGB: CFString = "kCGColorSpaceSRGB"
    public static let linearSRGB: CFString = "kCGColorSpaceLinearSRGB"
    public static let extendedSRGB: CFString = "kCGColorSpaceExtendedSRGB"
    public static let displayP3: CFString = "kCGColorSpaceDisplayP3"
    // swift-format-ignore: AlwaysUseLowerCamelCase
    public static let genericGrayGamma2_2: CFString = "kCGColorSpaceGenericGrayGamma2_2"
    public static let deviceGray: CFString = "kCGColorSpaceDeviceGray"
    public static let deviceRGB: CFString = "kCGColorSpaceDeviceRGB"

    private static let known: Set<CFString> = [
        sRGB, linearSRGB, extendedSRGB, displayP3, genericGrayGamma2_2, deviceGray, deviceRGB,
    ]

    /// Nil for a name not known here, as Apple's for one it does not know.
    public init?(name: CFString) {
        guard Self.known.contains(name) else { return nil }
        self.name = name
    }

    /// How many components a colour in it has, alpha not counted.
    public var numberOfComponents: Int {
        name == Self.genericGrayGamma2_2 || name == Self.deviceGray ? 1 : 3
    }

    public static func == (a: CGColorSpace, b: CGColorSpace) -> Bool { a.name == b.name }
    public func hash(into hasher: inout Hasher) { hasher.combine(name) }
}

// Core Foundation's types, as far as Core Graphics' callers name them (Apple's Core Graphics brings Core Foundation):
// Swift's own types stand for them.

// swift-format-ignore: AlwaysUseLowerCamelCase
public func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { CGColorSpace(name: CGColorSpace.deviceRGB)! }
public func CGColorSpaceCreateDeviceGray() -> CGColorSpace { CGColorSpace(name: CGColorSpace.deviceGray)! }

/// A colour: components in sRGB, 0...1 (outside it for extended colours), and alpha.
public final class CGColor: @unchecked Sendable, Hashable {
    public let components: [CGFloat]?
    public let colorSpace: CGColorSpace?

    /// (Apple's is in Generic RGB; here every colour is sRGB)
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        components = [red, green, blue, alpha]
        colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
    }

    public convenience init(srgbRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }

    public init(gray: CGFloat, alpha: CGFloat) {
        components = [gray, alpha]
        colorSpace = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)
    }

    public static let black = CGColor(gray: 0, alpha: 1)
    public static let white = CGColor(gray: 1, alpha: 1)
    public static let clear = CGColor(gray: 0, alpha: 0)

    public var alpha: CGFloat { components?.last ?? 1 }
    public var numberOfComponents: Int { components?.count ?? 0 }

    public func copy(alpha: CGFloat) -> CGColor? {
        guard var parts = components else { return nil }
        parts[parts.count - 1] = alpha
        return parts.count == 2
            ? CGColor(gray: parts[0], alpha: alpha)
            : CGColor(red: parts[0], green: parts[1], blue: parts[2], alpha: alpha)
    }

    /// The colour as a draw list paints it.
    package var _rgba: _RGBA {
        guard let parts = components else { return _RGBA(0, 0, 0, 0) }
        if parts.count == 2 { return _RGBA(Double(parts[0]), Double(parts[0]), Double(parts[0]), Double(parts[1])) }
        return _RGBA(Double(parts[0]), Double(parts[1]), Double(parts[2]), Double(parts[3]))
    }

    public static func == (a: CGColor, b: CGColor) -> Bool {
        a.components == b.components && a.colorSpace == b.colorSpace
    }
    public func hash(into hasher: inout Hasher) { hasher.combine(components) }
}

/// Where alpha is in a pixel and whether the colours are multiplied by it. Apple's raw values.
public enum CGImageAlphaInfo: UInt32, Sendable {
    case none = 0
    case premultipliedLast = 1
    case premultipliedFirst = 2
    case last = 3
    case first = 4
    case noneSkipLast = 5
    case noneSkipFirst = 6
    case alphaOnly = 7
}

/// How a bitmap's pixels are laid out: its alpha (the low bits) and byte order. Apple's raw values.
public struct CGBitmapInfo: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    package init(alphaInfo: CGImageAlphaInfo) { rawValue = alphaInfo.rawValue }

    public static let alphaInfoMask = CGBitmapInfo(rawValue: 0x1F)
    public static let byteOrderMask = CGBitmapInfo(rawValue: 0x7000)
    public static let byteOrderDefault = CGBitmapInfo([])
    public static let byteOrder32Little = CGBitmapInfo(rawValue: 2 << 12)
    public static let byteOrder32Big = CGBitmapInfo(rawValue: 4 << 12)

    package var alphaInfo: CGImageAlphaInfo? { CGImageAlphaInfo(rawValue: rawValue & Self.alphaInfoMask.rawValue) }
}

/// A picture of pixels: 8 bits a component, four components a pixel, in the order and alpha its bitmap info says.
public final class CGImage: @unchecked Sendable {
    public let width: Int
    public let height: Int
    public let bytesPerRow: Int
    public let bitsPerComponent = 8
    public let bitsPerPixel = 32
    public let bitmapInfo: CGBitmapInfo
    public let colorSpace: CGColorSpace?
    /// The pixels, row after row from the top.
    package let pixels: [UInt8]
    /// The picture's name, once made (`_CGPictures`).
    nonisolated(unsafe) package var _kept: String?

    package init(
        width: Int, height: Int, bytesPerRow: Int, bitmapInfo: CGBitmapInfo, colorSpace: CGColorSpace?, pixels: [UInt8]
    ) {
        self.width = width
        self.height = height
        self.bytesPerRow = bytesPerRow
        self.bitmapInfo = bitmapInfo
        self.colorSpace = colorSpace
        self.pixels = pixels
    }

    public var alphaInfo: CGImageAlphaInfo { bitmapInfo.alphaInfo ?? .premultipliedLast }
}

/// What draws a draw list into pixels: the host's renderer, installed by whoever links it (`OoidgetKit`). Given the
/// list's bytes (in pixels, from the top left), the bitmap's size, its pixels (premultiplied, rows `bytesPerRow` apart, in
/// `format`) and the region the list can reach, it draws the list over them as they are, there and nowhere else; false
/// when it could not. A bitmap context keeps the renderer there was when it was made.
public enum _CGRasterizer {
    /// The pixel formats a renderer is given: 8 bits a component, premultiplied, in memory order.
    public enum Format: Sendable { case rgbaPremultiplied, bgraPremultiplied }

    public typealias Draw =
        @Sendable (
            _ list: [UInt8], _ width: Int, _ height: Int, _ bytesPerRow: Int, _ pixels: UnsafeMutableRawPointer,
            _ format: Format, _ region: Region, _ pictures: Set<String>
        ) -> Bool

    /// Whole pixels from the top left.
    public struct Region: Equatable, Sendable {
        public var x, y, width, height: Int
        public init(x: Int, y: Int, width: Int, height: Int) {
            (self.x, self.y, self.width, self.height) = (x, y, width, height)
        }
    }

    private static let installed = Mutex<(draw: Draw?, generation: Int)>((nil, 0))

    public static var draw: Draw? {
        get { installed.withLock { $0.draw } }
        set { installed.withLock { $0 = (newValue, $0.generation + 1) } }
    }

    /// Grows when the same list may draw other pixels: another renderer, or faces it draws text with added.
    public static var generation: Int { installed.withLock { $0.generation } }
    public static func changed() { installed.withLock { $0.generation += 1 } }
}
