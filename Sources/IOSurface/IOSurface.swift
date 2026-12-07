// swift-format-ignore-file: AlwaysUseLowerCamelCase

// IOSurface's shared pictures: memory of a size and layout that a GPU texture is drawn into (the Metal adapter reads
// its pictures back into it) and a layer shows (`CALayer.contents`). Not shared between processes.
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

public typealias IOSurfaceID = UInt32

/// A picture's memory: `height` rows of `bytesPerRow`, zeroed when made. Its `seed` grows each time what is in it is
/// changed through `_contentsChanged()`, as Apple's does when a GPU or a locked writer changes it.
public final class IOSurface: NSObject, @unchecked Sendable {
    public let width: Int
    public let height: Int
    public let bytesPerElement: Int
    public let bytesPerRow: Int
    public let pixelFormat: UInt32
    public let allocationSize: Int
    public let baseAddress: UnsafeMutableRawPointer
    /// Grows with every change of the contents.
    public private(set) var seed: UInt32 = 0
    /// Unique among the surfaces this process made.
    public let _id: IOSurfaceID

    private static let made = NSLock()
    nonisolated(unsafe) private static var lastID: IOSurfaceID = 0

    /// Nil for a size that is not 1 to 16384 a side, or an element of other than 1 to 16 bytes.
    public init?(properties: [IOSurfacePropertyKey: Any]) {
        func whole(_ key: IOSurfacePropertyKey) -> Int? {
            switch properties[key] {
            case let value as Int: value
            case let value as UInt32: Int(value)
            case let value as Int32: Int(value)
            case let value as NSNumber: value.intValue
            default: nil
            }
        }
        guard let width = whole(.width), let height = whole(.height), (1...16384).contains(width),
            (1...16384).contains(height)
        else { return nil }
        let element = whole(.bytesPerElement) ?? 4
        guard (1...16).contains(element) else { return nil }
        let least = width * element
        // (rows a multiple of 16 bytes apart unless asked otherwise, as Apple's are aligned)
        let row = max(whole(.bytesPerRow) ?? (least + 15) / 16 * 16, least)
        self.width = width
        self.height = height
        bytesPerElement = element
        bytesPerRow = row
        pixelFormat = UInt32(truncatingIfNeeded: whole(.pixelFormat) ?? 0)
        allocationSize = row * height
        baseAddress = .allocate(byteCount: allocationSize, alignment: 16)
        baseAddress.initializeMemory(as: UInt8.self, repeating: 0, count: allocationSize)
        _id = Self.made.withLock {
            Self.lastID &+= 1
            return Self.lastID
        }
        super.init()
    }

    deinit { baseAddress.deallocate() }

    /// Says the contents were changed (by a GPU's picture read back into them, or a writer).
    public func _contentsChanged() { seed &+= 1 }
}
public typealias IOSurfaceRef = IOSurface

public let kIOSurfaceColorSpace: String = "IOSurfaceColorSpace"
/// Values kept with a surface (a colour space): pictures are drawn as sRGB here, so none is kept.
public func IOSurfaceSetValue(_ buffer: IOSurfaceRef, _ key: String, _ value: AnyObject) {}
public func IOSurfaceGetID(_ buffer: IOSurfaceRef) -> IOSurfaceID { buffer._id }
public func IOSurfaceGetSeed(_ buffer: IOSurfaceRef) -> UInt32 { buffer.seed }
public func IOSurfaceGetWidth(_ buffer: IOSurfaceRef) -> Int { buffer.width }
public func IOSurfaceGetHeight(_ buffer: IOSurfaceRef) -> Int { buffer.height }
public func IOSurfaceGetBytesPerRow(_ buffer: IOSurfaceRef) -> Int { buffer.bytesPerRow }
public func IOSurfaceGetBaseAddress(_ buffer: IOSurfaceRef) -> UnsafeMutableRawPointer { buffer.baseAddress }
