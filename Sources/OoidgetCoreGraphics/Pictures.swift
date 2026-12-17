public import Foundation
import Synchronization

/// The pictures the lists name: each decoded image kept under a name made from its pixels, until what shows a list has taken
/// its file. The name is the same for the same pixels, so a picture is given to a window once.
public enum _CGPictures {
    private struct Entry {
        /// Held here for a picture that does not change; a live one is held by what shows it, and goes with that.
        var kept: CGImage?
        weak var shown: CGImage?
        var file: Data?
        var used: UInt64
        var image: CGImage? { kept ?? shown }
    }

    private struct Table {
        var entries: [String: Entry] = [:]
        var clock: UInt64 = 0
        /// The most pictures kept: the least recently named go (a window that has one keeps its own copy).
        static let capacity = 256
    }

    private static let table = Mutex(Table())

    /// The name of one change of a picture that changes often (what a GPU draws into, frame after frame): it is kept
    /// only while whoever made it keeps its image (a layer, that of its surface now), its file is quick to make (an
    /// uncompressed TGA) and never kept, and a window lets go of it once its list no longer names it.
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
                // (made anew by a layer that let go of it, or by a second one showing the same surface)
                if isLive(name) { table.entries[name]!.shown = image }
            } else {
                let live = isLive(name)
                if live {
                    // (the live pictures nothing shows any more)
                    for (old, entry) in table.entries where entry.image == nil { table.entries[old] = nil }
                }
                table.entries[name] = Entry(
                    kept: live ? nil : image, shown: live ? image : nil, file: nil, used: table.clock)
                if table.entries.count > Table.capacity {
                    let oldest = table.entries.min { $0.value.used < $1.value.used }!.key
                    table.entries[oldest] = nil
                }
            }
        }
        return name
    }

    /// The picture's file: a PNG, made once, or a live one's TGA, made each time it is asked for. Nil for a name not
    /// registered (or let go of), or where the host does not encode.
    public static func file(named name: String) -> Data? {
        let live = isLive(name)
        let found: (Data?, CGImage?) = table.withLock { table in (table.entries[name]?.file, table.entries[name]?.image)
        }
        if let file = found.0 { return file }
        guard let image = found.1 else { return nil }
        let file = live ? image._tgaFile() : image._encoded(.png)
        if !live { table.withLock { $0.entries[name]?.file = file } }
        return file
    }

    /// Forgets what is kept (the files of windows that closed are theirs to drop).
    public static func removeAll() { table.withLock { $0.entries.removeAll() } }
}

extension CGImage {
    /// The picture as an uncompressed 32-bit TGA, straight alpha, rows from the top: no compression, so it is made and
    /// read in about the time a copy takes. Nil for a picture wider or taller than a TGA holds.
    ///
    /// A live picture is made into one at each change, so this is written to be quick without optimization too: a debug
    /// build's checks on closures and buffers made a pixel-by-pixel copy take 80 ms a megapixel.
    public func _tgaFile() -> Data? {
        guard width <= 65535, height <= 65535, let layout = Bitmap.Layout(bitmapInfo) else { return nil }
        // (the rows are read straight from memory: a picture with fewer pixels than it says is no picture)
        guard width > 0, height > 0, pixels.count >= (height - 1) * bytesPerRow + width * 4 else { return nil }
        var file = Data(count: 18 + width * height * 4)
        file.withUnsafeMutableBytes { (out: UnsafeMutableRawBufferPointer) in
            let header: [UInt8] = [
                0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(width & 255), UInt8(width >> 8), UInt8(height & 255),
                UInt8(height >> 8), 32, 0x28,
            ]
            out.copyBytes(from: header)
            pixels.withUnsafeBufferPointer { from in
                guard let pixels = from.baseAddress else { return }
                let rows = out.bindMemory(to: UInt8.self).baseAddress! + header.count
                for y in 0..<height {
                    Self.writeRow(rows + y * width * 4, from: pixels + y * bytesPerRow, count: width * 4, layout)
                }
            }
        }
        return file
    }

    /// A row of `count` bytes into a TGA's order (blue, green, red, alpha), its colors straight.
    private static func writeRow(
        _ to: UnsafeMutablePointer<UInt8>, from: UnsafePointer<UInt8>, count: Int, _ layout: Bitmap.Layout
    ) {
        let (blue, green, red, alpha) = (layout.blue, layout.green, layout.red, layout.alpha)
        // (in the file's order already, as what a GPU draws is: copied whole)
        if (blue, green, red, alpha) == (0, 1, 2, 3) {
            to.update(from: from, count: count)
        } else {
            var at = 0
            while at < count {
                to[at] = from[at + blue]
                to[at + 1] = from[at + green]
                to[at + 2] = from[at + red]
                to[at + 3] = from[at + alpha]
                at &+= 4
            }
        }
        // (then only what is not opaque is made straight)
        let skipsAlpha = layout.skipsAlpha
        var at = 0
        while at < count {
            let cover = to[at + 3]
            if cover != 255 {
                if skipsAlpha {
                    to[at + 3] = 255
                } else if cover == 0 {
                    // (all around a shape: no loop and no division for it)
                    to[at] = 0
                    to[at + 1] = 0
                    to[at + 2] = 0
                } else {
                    let cover = Int(cover)
                    to[at] = straight(to[at], cover)
                    to[at + 1] = straight(to[at + 1], cover)
                    to[at + 2] = straight(to[at + 2], cover)
                }
            }
            at &+= 4
        }
    }

    /// A premultiplied channel of a pixel as covered as `cover` (1...254), straight.
    private static func straight(_ value: UInt8, _ cover: Int) -> UInt8 {
        UInt8(min(255, (Int(value) * 255 + cover / 2) / cover))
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
