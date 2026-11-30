import Foundation
import OoidgetKit

/// An RGBA image read from the host's PNGs (oo_snapshot_png writes zlib's stored blocks: no inflating needed).
public struct StoredPNG {
    public let width: Int
    public let height: Int
    private let pixels: [UInt8]

    public init(contentsOf file: URL) throws {
        let bytes = [UInt8](try Data(contentsOf: file))
        var at = 8
        var idat: [UInt8] = []
        var size = (0, 0)
        while at + 8 <= bytes.count {
            let length = bytes[at..<(at + 4)].reduce(0) { $0 << 8 | Int($1) }
            let type = String(decoding: bytes[(at + 4)..<(at + 8)], as: UTF8.self)
            let body = bytes[(at + 8)..<(at + 8 + length)]
            if type == "IHDR" {
                size = (
                    body.prefix(4).reduce(0) { $0 << 8 | Int($1) },
                    body.dropFirst(4).prefix(4).reduce(0) { $0 << 8 | Int($1) }
                )
            } else if type == "IDAT" {
                idat += body
            }
            at += 12 + length
        }
        (width, height) = size
        var raw: [UInt8] = []
        var block = 2  // (past zlib's header)
        while block + 5 <= idat.count {
            let final = idat[block] & 1
            let length = Int(idat[block + 1]) | Int(idat[block + 2]) << 8
            raw += idat[(block + 5)..<(block + 5 + length)]
            block += 5 + length
            if final == 1 { break }
        }
        guard raw.count == height * (width * 4 + 1) else {
            throw OoidgetError(description: "\(file.path): not a stored PNG")
        }
        var rows: [UInt8] = []
        rows.reserveCapacity(width * height * 4)
        for y in 0..<height { rows += raw[(y * (width * 4 + 1) + 1)..<((y + 1) * (width * 4 + 1))] }
        pixels = rows
    }

    public func rgb(_ x: Int, _ y: Int) -> UInt32 {
        let at = (y * width + x) * 4
        return UInt32(pixels[at]) << 16 | UInt32(pixels[at + 1]) << 8 | UInt32(pixels[at + 2])
    }

    /// The pixel's darkest channel: 255 is white paper.
    public func darkness(_ x: Int, _ y: Int) -> UInt8 {
        let at = (y * width + x) * 4
        return min(pixels[at], pixels[at + 1], pixels[at + 2])
    }

    /// The rightmost x in `xs` of a pixel darker than `threshold` in rows `ys`; nil when there is none.
    public func rightmostInk(xs: Range<Int>, ys: Range<Int>, threshold: UInt8 = 200) -> Int? {
        for x in xs.reversed() where ys.contains(where: { darkness(x, $0) < threshold }) { return x }
        return nil
    }
}
