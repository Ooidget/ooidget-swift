public import Foundation
import Synchronization

/// The pictures the lists name: each decoded image kept under a name made from its pixels, until what shows a list has taken
/// its file. The name is the same for the same pixels, so a picture is given to a window once.
public enum _CGPictures {
    private struct Entry {
        var image: CGImage
        var file: Data?
        var used: UInt64
    }

    private struct Table {
        var entries: [String: Entry] = [:]
        var clock: UInt64 = 0
        /// The most pictures kept: the least recently named go (a window that has one keeps its own copy).
        static let capacity = 256
    }

    private static let table = Mutex(Table())

    /// The name of one change of a picture that changes often (what a GPU draws into, frame after frame): only its
    /// latest change is kept, its file is quick to make (an uncompressed TGA), and a window lets go of it once its list
    /// no longer names it.
    public static func liveName(_ source: UInt32, _ change: UInt32) -> String { "live-\(source)-\(change)" }
    /// Whether a name is a live picture's (`liveName`).
    public static func isLive(_ name: String) -> Bool { name.hasPrefix("live-") }

    /// The name of a picture, kept for its file to be asked for. Made once for each image (its pixels do not change).
    public static func register(_ image: CGImage) -> String {
        let name = image._pictureName
        table.withLock { table in
            table.clock += 1
            if table.entries[name] != nil {
                table.entries[name]!.used = table.clock
            } else {
                if isLive(name), let cut = name.lastIndex(of: "-") {
                    // (the source's earlier changes go)
                    let source = name[...cut]
                    for old in table.entries.keys where old.hasPrefix(source) { table.entries[old] = nil }
                }
                table.entries[name] = Entry(image: image, file: nil, used: table.clock)
                if table.entries.count > Table.capacity {
                    let oldest = table.entries.min { $0.value.used < $1.value.used }!.key
                    table.entries[oldest] = nil
                }
            }
        }
        return name
    }

    /// The picture's file (PNG, or TGA for a live one), made once; nil for a name not registered (or let go of), or
    /// where the host does not encode.
    public static func file(named name: String) -> Data? {
        table.withLock { table in
            guard var entry = table.entries[name] else { return nil }
            if entry.file == nil {
                entry.file = isLive(name) ? entry.image._tgaFile() : entry.image._encoded(.png)
                table.entries[name] = entry
            }
            return entry.file
        }
    }

    /// Forgets what is kept (the files of windows that closed are theirs to drop).
    public static func removeAll() { table.withLock { $0.entries.removeAll() } }
}

extension CGImage {
    /// The picture as an uncompressed 32-bit TGA, straight alpha, rows from the top: no compression, so it is made and
    /// read in about the time a copy takes. Nil for a picture wider or taller than a TGA holds.
    public func _tgaFile() -> Data? {
        guard width <= 65535, height <= 65535, let layout = Bitmap.Layout(bitmapInfo) else { return nil }
        var file = Data(count: 18 + width * height * 4)
        file.withUnsafeMutableBytes { (out: UnsafeMutableRawBufferPointer) in
            let header: [UInt8] = [
                0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(width & 255), UInt8(width >> 8), UInt8(height & 255),
                UInt8(height >> 8), 32, 0x28,
            ]
            for (index, byte) in header.enumerated() { out[index] = byte }
            pixels.withUnsafeBufferPointer { from in
                var to = 18
                for y in 0..<height {
                    var at = y * bytesPerRow
                    for _ in 0..<width {
                        let alpha = layout.skipsAlpha ? 255 : Int(from[at + layout.alpha])
                        func part(_ index: Int) -> UInt8 {
                            let value = Int(from[at + index])
                            guard !layout.skipsAlpha, alpha < 255 else { return UInt8(value) }
                            return alpha == 0 ? 0 : UInt8(min(255, (value * 255 + alpha / 2) / alpha))
                        }
                        out[to] = part(layout.blue)
                        out[to + 1] = part(layout.green)
                        out[to + 2] = part(layout.red)
                        out[to + 3] = UInt8(alpha)
                        to += 4
                        at += 4
                    }
                }
            }
        }
        return file
    }

    /// A name made of the picture's size, layout and pixels: equal for pictures that are the same, whatever object holds
    /// them, and made once for each (its pixels do not change).
    package var _pictureName: String {
        if let name = _kept { return name }
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        func mix(_ byte: UInt8) { hash = (hash ^ UInt64(byte)) &* 0x1_0000_01b3 }
        for value in [width, height, bytesPerRow, Int(bitmapInfo.rawValue)] {
            for shift in stride(from: 0, to: 32, by: 8) { mix(UInt8((value >> shift) & 255)) }
        }
        for byte in pixels { mix(byte) }
        let name = "img-" + String(hash, radix: 16)
        // (two threads may make it at once: they make the same)
        _kept = name
        return name
    }
}
