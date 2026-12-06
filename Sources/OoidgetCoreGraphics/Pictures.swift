public import Foundation
import Synchronization

/// The pictures the lists name: each decoded image kept under a name made from its pixels, until what shows a list has taken
/// its file. The name is the same for the same pixels, so a picture is given to a window once.
public enum _CGPictures {
    private struct Entry {
        var image: CGImage
        var file: Data?
    }

    private static let table = Mutex<[String: Entry]>([:])

    /// The name of a picture, kept for its file to be asked for.
    public static func register(_ image: CGImage) -> String {
        // (FNV-1a over size and pixels: pictures are the same where their pixels are)
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        func mix(_ byte: UInt8) { hash = (hash ^ UInt64(byte)) &* 0x1_0000_01b3 }
        for value in [image.width, image.height] {
            for shift in stride(from: 0, to: 32, by: 8) { mix(UInt8((value >> shift) & 255)) }
        }
        for byte in image.pixels { mix(byte) }
        let name = "img-" + String(hash, radix: 16)
        table.withLock { if $0[name] == nil { $0[name] = Entry(image: image) } }
        return name
    }

    /// The picture's file (PNG), made once; nil for a name not registered, or where the host does not encode.
    public static func file(named name: String) -> Data? {
        table.withLock { entries in
            guard var entry = entries[name] else { return nil }
            if entry.file == nil {
                entry.file = entry.image._encoded(.png)
                entries[name] = entry
            }
            return entry.file
        }
    }

    /// Forgets what is kept (the files of windows that closed are theirs to drop).
    public static func removeAll() { table.withLock { $0.removeAll() } }
}
