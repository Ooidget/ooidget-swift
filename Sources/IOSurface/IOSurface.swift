// swift-format-ignore-file: AlwaysUseLowerCamelCase

// IOSurface's shared pictures: none can be made here (they back GPU textures), so making one says no.
public import Foundation

public struct IOSurfacePropertyKey: Hashable, RawRepresentable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { rawValue = value }
    public static let width = IOSurfacePropertyKey(rawValue: "IOSurfaceWidth")
    public static let height = IOSurfacePropertyKey(rawValue: "IOSurfaceHeight")
    public static let bytesPerElement = IOSurfacePropertyKey(rawValue: "IOSurfaceBytesPerElement")
    public static let bytesPerRow = IOSurfacePropertyKey(rawValue: "IOSurfaceBytesPerRow")
    public static let pixelFormat = IOSurfacePropertyKey(rawValue: "IOSurfacePixelFormat")
}

public final class IOSurface: NSObject, @unchecked Sendable {
    public init?(properties: [IOSurfacePropertyKey: Any]) { nil }
    public var width: Int { 0 }
    public var height: Int { 0 }
}
public typealias IOSurfaceRef = IOSurface

public let kIOSurfaceColorSpace: String = "IOSurfaceColorSpace"
public func IOSurfaceSetValue(_ buffer: IOSurfaceRef, _ key: String, _ value: AnyObject) {}
