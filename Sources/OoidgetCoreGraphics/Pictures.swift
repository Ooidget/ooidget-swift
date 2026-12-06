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

    /// The name of a picture, kept for its file to be asked for. Made once for each image (its pixels do not change).
    public static func register(_ image: CGImage) -> String {
        let name = image._pictureName
        table.withLock { table in
            table.clock += 1
            if table.entries[name] != nil {
                table.entries[name]!.used = table.clock
            } else {
                table.entries[name] = Entry(image: image, file: nil, used: table.clock)
                if table.entries.count > Table.capacity {
                    let oldest = table.entries.min { $0.value.used < $1.value.used }!.key
                    table.entries[oldest] = nil
                }
            }
        }
        return name
    }

    /// The picture's file (PNG), made once; nil for a name not registered (or let go of), or where the host does not encode.
    public static func file(named name: String) -> Data? {
        table.withLock { table in
            guard var entry = table.entries[name] else { return nil }
            if entry.file == nil {
                entry.file = entry.image._encoded(.png)
                table.entries[name] = entry
            }
            return entry.file
        }
    }

    /// Forgets what is kept (the files of windows that closed are theirs to drop).
    public static func removeAll() { table.withLock { $0.entries.removeAll() } }
}

extension CGImage {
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
