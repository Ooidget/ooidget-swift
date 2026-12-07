// swift-format-ignore-file: AlwaysUseLowerCamelCase

// Core Video's pixel buffers: 32-bit BGRA over an IOSurface, as a video's frames are given. A pool gives none.
public import Foundation
public import IOSurface

public typealias CVReturn = Int32
public let kCVReturnSuccess: CVReturn = 0
public let kCVReturnError: CVReturn = -6660

public let kCVPixelFormatType_32BGRA: UInt32 = 0x4247_5241
public let kCVPixelFormatType_32ARGB: UInt32 = 0x0000_0020
public let kCVPixelBufferPixelFormatTypeKey: String = "PixelFormatType"
public let kCVPixelBufferWidthKey: String = "Width"
public let kCVPixelBufferHeightKey: String = "Height"
public let kCVPixelBufferIOSurfacePropertiesKey: String = "IOSurfaceProperties"

public struct CVPixelBufferLockFlags: OptionSet, Sendable {
    public let rawValue: UInt64
    public init(rawValue: UInt64) { self.rawValue = rawValue }
    public static let readOnly = CVPixelBufferLockFlags(rawValue: 1)
}

public final class CVPixelBuffer: @unchecked Sendable {
    let width: Int
    let height: Int
    let surface: IOSurface?
    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        surface = nil
    }
    /// A buffer over a surface's memory.
    public init(_surface: IOSurface) {
        width = _surface.width
        height = _surface.height
        surface = _surface
    }
}
public typealias CVImageBuffer = CVPixelBuffer
public typealias CVBuffer = CVPixelBuffer

public final class CVPixelBufferPool: @unchecked Sendable {}

@discardableResult public func CVPixelBufferLockBaseAddress(_ buffer: CVPixelBuffer, _ flags: CVPixelBufferLockFlags)
    -> CVReturn
{ buffer.surface == nil ? kCVReturnError : kCVReturnSuccess }
@discardableResult public func CVPixelBufferUnlockBaseAddress(_ buffer: CVPixelBuffer, _ flags: CVPixelBufferLockFlags)
    -> CVReturn
{ buffer.surface == nil ? kCVReturnError : kCVReturnSuccess }
public func CVPixelBufferGetBaseAddress(_ buffer: CVPixelBuffer) -> UnsafeMutableRawPointer? {
    buffer.surface?.baseAddress
}
public func CVPixelBufferGetBytesPerRow(_ buffer: CVPixelBuffer) -> Int { buffer.surface?.bytesPerRow ?? 0 }
public func CVPixelBufferGetWidth(_ buffer: CVPixelBuffer) -> Int { buffer.width }
public func CVPixelBufferGetHeight(_ buffer: CVPixelBuffer) -> Int { buffer.height }
public func CVPixelBufferGetIOSurface(_ buffer: CVPixelBuffer) -> Unmanaged<IOSurfaceRef>? {
    buffer.surface.map { Unmanaged.passUnretained($0) }
}
@discardableResult public func CVPixelBufferPoolCreatePixelBuffer(
    _ allocator: AnyObject?, _ pool: CVPixelBufferPool, _ buffer: UnsafeMutablePointer<CVPixelBuffer?>
) -> CVReturn { kCVReturnError }
