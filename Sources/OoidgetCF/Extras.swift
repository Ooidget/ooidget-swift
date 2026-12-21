// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

import CZlib
// What Foundation and the C library have on Apple's systems that this one has not: a list said in words, the processes' table
// (`libproc`), and raw deflate of a Data (`NSData.compressed`), over zlib.
@_exported public import Foundation

#if os(Linux)
    public func autoreleasepool<Result>(invoking body: () throws -> Result) rethrows -> Result {
        try body()
    }

    extension URL {
        public static var applicationSupportDirectory: URL {
            FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".local/share")
        }
        public static var documentsDirectory: URL {
            FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents")
        }
    }
#endif

public final class ListFormatter: @unchecked Sendable {
    public init() {}
    /// "a, b, and c": each word joined as English does.
    public static func localizedString(byJoining strings: [String]) -> String {
        switch strings.count {
        case 0: return ""
        case 1: return strings[0]
        case 2: return strings[0] + " and " + strings[1]
        default: return strings.dropLast().joined(separator: ", ") + ", and " + strings[strings.count - 1]
        }
    }
}

// MARK: libproc over /proc

public struct proc_bsdinfo {
    public var pbi_start_tvsec: UInt64 = 0
    public var pbi_start_tvusec: UInt64 = 0
    public var pbi_pid: UInt32 = 0
    public var pbi_pgid: UInt32 = 0
    public init() {}
}
public let PROC_ALL_PIDS: Int32 = 1
public let PROC_PGRP_ONLY: Int32 = 2
public let PROC_PIDTBSDINFO: Int32 = 3

/// The fields of `/proc/<pid>/stat` after the program's name: the name may hold spaces and parentheses.
private func stat(_ pid: Int32) -> [Substring]? {
    guard let text = try? String(contentsOfFile: "/proc/\(pid)/stat", encoding: .utf8),
        let close = text.lastIndex(of: ")")
    else { return nil }
    return text[text.index(after: close)...].split(separator: " ")
}

/// The process ids in a group (or all of them): how many bytes of ids were written.
public func proc_listpids(_ type: UInt32, _ typeinfo: UInt32, _ buffer: UnsafeMutableRawPointer?, _ size: Int32)
    -> Int32
{
    guard let buffer, let names = try? FileManager.default.contentsOfDirectory(atPath: "/proc") else { return 0 }
    var found: [Int32] = []
    for name in names {
        guard let pid = Int32(name) else { continue }
        if Int32(type) == PROC_PGRP_ONLY {
            // (fields after the name: state, ppid, pgrp)
            guard let fields = stat(pid), fields.count > 2, UInt32(fields[2]) == typeinfo else { continue }
        }
        found.append(pid)
    }
    let room = Int(size) / MemoryLayout<Int32>.size
    let kept = found.prefix(room)
    kept.withUnsafeBytes { buffer.copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
    return Int32(kept.count * MemoryLayout<Int32>.size)
}

/// A process's start time and ids: the size written, or 0 for no such process.
public func proc_pidinfo(
    _ pid: Int32, _ flavor: Int32, _ arg: UInt64, _ buffer: UnsafeMutableRawPointer?, _ size: Int32
) -> Int32 {
    guard flavor == PROC_PIDTBSDINFO, let buffer, Int(size) >= MemoryLayout<proc_bsdinfo>.size, let fields = stat(pid),
        fields.count > 19, let ticks = UInt64(fields[19]),
        let boot = (try? String(contentsOfFile: "/proc/stat", encoding: .utf8))?.split(separator: "\n")
            .first(where: { $0.hasPrefix("btime ") }).flatMap({ UInt64($0.dropFirst(6)) })
    else { return 0 }
    let hertz = UInt64(max(sysconf(Int32(_SC_CLK_TCK)), 1))
    var info = proc_bsdinfo()
    info.pbi_start_tvsec = boot + ticks / hertz
    info.pbi_start_tvusec = (ticks % hertz) * 1_000_000 / hertz
    info.pbi_pid = UInt32(pid)
    info.pbi_pgid = UInt32(fields[2]) ?? 0
    buffer.storeBytes(of: info, as: proc_bsdinfo.self)
    return Int32(MemoryLayout<proc_bsdinfo>.size)
}

// MARK: NSData.compressed

extension NSData {
    public enum CompressionAlgorithm: Int, Sendable {
        case lzfse = 0
        case lz4, lzma, zlib
    }
    public struct CompressionError: Error { public let code: Int32 }

    /// Raw deflate, which is what Apple's `.zlib` is.
    public func compressed(using algorithm: CompressionAlgorithm) throws -> Self {
        guard algorithm == .zlib else { throw CompressionError(code: -1) }
        var stream = z_stream()
        guard
            deflateInit2_(
                &stream, 6, Z_DEFLATED, -15, 8, Z_DEFAULT_STRATEGY, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
                == Z_OK
        else { throw CompressionError(code: -2) }
        defer { deflateEnd(&stream) }
        var output = Data()
        var chunk = [UInt8](repeating: 0, count: 64 << 10)
        let input = Data(referencing: self)
        var failed: Int32?
        input.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
            stream.next_in = UnsafeMutablePointer(mutating: source.bindMemory(to: UInt8.self).baseAddress)
            stream.avail_in = UInt32(source.count)
            repeat {
                chunk.withUnsafeMutableBytes { out in
                    stream.next_out = out.bindMemory(to: UInt8.self).baseAddress
                    stream.avail_out = UInt32(out.count)
                    let status = deflate(&stream, Z_FINISH)
                    if status != Z_OK && status != Z_STREAM_END && status != Z_BUF_ERROR { failed = status }
                    output.append(out.bindMemory(to: UInt8.self).baseAddress!, count: out.count - Int(stream.avail_out))
                }
            } while stream.avail_out == 0 && failed == nil
        }
        if let failed { throw CompressionError(code: failed) }
        return unsafeDowncast(NSData(data: output), to: Self.self)
    }

    /// Raw inflate, the inverse of `compressed(using: .zlib)`.
    public func decompressed(using algorithm: CompressionAlgorithm) throws -> Self {
        guard algorithm == .zlib else { throw CompressionError(code: -1) }
        var stream = z_stream()
        guard
            inflateInit2_(
                &stream, -15, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
                == Z_OK
        else { throw CompressionError(code: -2) }
        defer { inflateEnd(&stream) }
        var output = Data()
        var chunk = [UInt8](repeating: 0, count: 64 << 10)
        let input = Data(referencing: self)
        var failed: Int32?
        input.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
            stream.next_in = UnsafeMutablePointer(mutating: source.bindMemory(to: UInt8.self).baseAddress)
            stream.avail_in = UInt32(source.count)
            var finished = false
            while !finished && failed == nil {
                chunk.withUnsafeMutableBytes { out in
                    stream.next_out = out.bindMemory(to: UInt8.self).baseAddress
                    stream.avail_out = UInt32(out.count)
                    let status = inflate(&stream, Z_NO_FLUSH)
                    if status == Z_STREAM_END {
                        finished = true
                    } else if status != Z_OK && status != Z_BUF_ERROR {
                        failed = status
                    } else if stream.avail_out == UInt32(out.count) && stream.avail_in == 0 {
                        failed = Z_BUF_ERROR
                    }
                    output.append(out.bindMemory(to: UInt8.self).baseAddress!, count: out.count - Int(stream.avail_out))
                }
            }
        }
        if let failed { throw CompressionError(code: failed) }
        return unsafeDowncast(NSData(data: output), to: Self.self)
    }
}
