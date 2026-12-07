// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

import CZlib
// Compression's stream calls as the app writes them, over zlib: raw deflate, as Apple's COMPRESSION_ZLIB is.
@_exported public import OoidgetCF

public enum compression_stream_operation: Int32, Sendable {
    case COMPRESSION_STREAM_ENCODE = 0
    case COMPRESSION_STREAM_DECODE
}
public enum compression_stream_flags: Int32, Sendable { case COMPRESSION_STREAM_FINALIZE = 1 }
public enum compression_algorithm: UInt32, Sendable { case COMPRESSION_ZLIB = 0x205 }
public typealias compression_status = Int32

public let COMPRESSION_STREAM_ENCODE = compression_stream_operation.COMPRESSION_STREAM_ENCODE
public let COMPRESSION_STREAM_DECODE = compression_stream_operation.COMPRESSION_STREAM_DECODE
public let COMPRESSION_STREAM_FINALIZE = compression_stream_flags.COMPRESSION_STREAM_FINALIZE
public let COMPRESSION_ZLIB = compression_algorithm.COMPRESSION_ZLIB
public let COMPRESSION_STATUS_OK: compression_status = 0
public let COMPRESSION_STATUS_ERROR: compression_status = -1
public let COMPRESSION_STATUS_END: compression_status = 1

public struct compression_stream {
    public var dst_ptr: UnsafeMutablePointer<UInt8>?
    public var dst_size: Int
    public var src_ptr: UnsafePointer<UInt8>?
    public var src_size: Int
    public var state: UnsafeMutableRawPointer?
    public init() { (dst_ptr, dst_size, src_ptr, src_size, state) = (nil, 0, nil, 0, nil) }
}

private final class Zlib {
    var stream = z_stream()
    var decoding: Bool
    init(decoding: Bool) { self.decoding = decoding }
}

public func compression_stream_init(
    _ stream: UnsafeMutablePointer<compression_stream>, _ operation: compression_stream_operation,
    _ algorithm: compression_algorithm
) -> compression_status {
    stream.initialize(to: compression_stream())
    let zlib = Zlib(decoding: operation == .COMPRESSION_STREAM_DECODE)
    let made =
        zlib.decoding
        ? inflateInit2_(&zlib.stream, -15, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        : deflateInit2_(
            &zlib.stream, 6, Z_DEFLATED, -15, 8, Z_DEFAULT_STRATEGY, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
    guard made == Z_OK else { return COMPRESSION_STATUS_ERROR }
    stream.pointee.state = Unmanaged.passRetained(zlib).toOpaque()
    return COMPRESSION_STATUS_OK
}

public func compression_stream_destroy(_ stream: UnsafeMutablePointer<compression_stream>) -> compression_status {
    guard let state = stream.pointee.state else { return COMPRESSION_STATUS_OK }
    let zlib = Unmanaged<Zlib>.fromOpaque(state).takeRetainedValue()
    if zlib.decoding { inflateEnd(&zlib.stream) } else { deflateEnd(&zlib.stream) }
    stream.pointee.state = nil
    return COMPRESSION_STATUS_OK
}

public func compression_stream_process(_ stream: UnsafeMutablePointer<compression_stream>, _ flags: Int32)
    -> compression_status
{
    guard let state = stream.pointee.state else { return COMPRESSION_STATUS_ERROR }
    let zlib = Unmanaged<Zlib>.fromOpaque(state).takeUnretainedValue()
    zlib.stream.next_in = UnsafeMutablePointer(mutating: stream.pointee.src_ptr)
    zlib.stream.avail_in = UInt32(stream.pointee.src_size)
    zlib.stream.next_out = stream.pointee.dst_ptr
    zlib.stream.avail_out = UInt32(stream.pointee.dst_size)
    let finishing = flags & compression_stream_flags.COMPRESSION_STREAM_FINALIZE.rawValue != 0
    let status =
        zlib.decoding ? inflate(&zlib.stream, Z_NO_FLUSH) : deflate(&zlib.stream, finishing ? Z_FINISH : Z_NO_FLUSH)
    stream.pointee.src_ptr = UnsafePointer(zlib.stream.next_in)
    stream.pointee.src_size = Int(zlib.stream.avail_in)
    stream.pointee.dst_ptr = zlib.stream.next_out
    stream.pointee.dst_size = Int(zlib.stream.avail_out)
    switch status {
    case Z_STREAM_END: return COMPRESSION_STATUS_END
    case Z_OK, Z_BUF_ERROR: return COMPRESSION_STATUS_OK
    default: return COMPRESSION_STATUS_ERROR
    }
}
