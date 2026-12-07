// CryptoKit's hashes under its name: SHA-256 and MD5 as the app uses them (a digest is a sequence of bytes). Not over
// swift-crypto: that package takes the name CryptoKit for Apple's own where it finds a module of it, and so cannot be built
// beside this one.
public import Foundation

public protocol Digest: Sequence, Equatable, Hashable, Sendable, CustomStringConvertible where Element == UInt8 {
    static var byteCount: Int { get }
}

public protocol HashFunction {
    associatedtype Digest: CryptoKit.Digest
    init()
    mutating func update(bufferPointer: UnsafeRawBufferPointer)
    func finalize() -> Digest
}

extension HashFunction {
    public mutating func update(data: some DataProtocol) {
        for chunk in data.regions {
            chunk.withUnsafeBytes { update(bufferPointer: $0) }
        }
    }
    public static func hash(data: some DataProtocol) -> Digest {
        var hasher = Self()
        hasher.update(data: data)
        return hasher.finalize()
    }
}

/// The bytes of a digest.
public struct DigestBytes: Sequence, Equatable, Hashable, Sendable, CustomStringConvertible {
    public let bytes: [UInt8]
    public func makeIterator() -> IndexingIterator<[UInt8]> { bytes.makeIterator() }
    public var description: String { bytes.map { String(format: "%02x", $0) }.joined() }
    public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        try bytes.withUnsafeBytes(body)
    }
}

public struct SHA256Digest: Digest {
    public static var byteCount: Int { 32 }
    var inner: DigestBytes
    public func makeIterator() -> IndexingIterator<[UInt8]> { inner.makeIterator() }
    public var description: String { "SHA256 digest: \(inner.description)" }
    public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        try inner.withUnsafeBytes(body)
    }
}

public struct SHA256: HashFunction {
    public typealias Digest = SHA256Digest
    private var state: [UInt32] = [
        0x6a09_e667, 0xbb67_ae85, 0x3c6e_f372, 0xa54f_f53a, 0x510e_527f, 0x9b05_688c, 0x1f83_d9ab, 0x5be0_cd19,
    ]
    private var pending: [UInt8] = []
    private var length: UInt64 = 0

    private static let k: [UInt32] = [
        0x428a_2f98, 0x7137_4491, 0xb5c0_fbcf, 0xe9b5_dba5, 0x3956_c25b, 0x59f1_11f1, 0x923f_82a4, 0xab1c_5ed5,
        0xd807_aa98, 0x1283_5b01, 0x2431_85be, 0x550c_7dc3, 0x72be_5d74, 0x80de_b1fe, 0x9bdc_06a7, 0xc19b_f174,
        0xe49b_69c1, 0xefbe_4786, 0x0fc1_9dc6, 0x240c_a1cc, 0x2de9_2c6f, 0x4a74_84aa, 0x5cb0_a9dc, 0x76f9_88da,
        0x983e_5152, 0xa831_c66d, 0xb003_27c8, 0xbf59_7fc7, 0xc6e0_0bf3, 0xd5a7_9147, 0x06ca_6351, 0x1429_2967,
        0x27b7_0a85, 0x2e1b_2138, 0x4d2c_6dfc, 0x5338_0d13, 0x650a_7354, 0x766a_0abb, 0x81c2_c92e, 0x9272_2c85,
        0xa2bf_e8a1, 0xa81a_664b, 0xc24b_8b70, 0xc76c_51a3, 0xd192_e819, 0xd699_0624, 0xf40e_3585, 0x106a_a070,
        0x19a4_c116, 0x1e37_6c08, 0x2748_774c, 0x34b0_bcb5, 0x391c_0cb3, 0x4ed8_aa4a, 0x5b9c_ca4f, 0x682e_6ff3,
        0x748f_82ee, 0x78a5_636f, 0x84c8_7814, 0x8cc7_0208, 0x90be_fffa, 0xa450_6ceb, 0xbef9_a3f7, 0xc671_78f2,
    ]

    public init() {}

    private mutating func compress(_ block: ArraySlice<UInt8>) {
        var w = [UInt32](repeating: 0, count: 64)
        let base = block.startIndex
        for i in 0..<16 {
            let at = base + i * 4
            w[i] =
                UInt32(block[at]) << 24 | UInt32(block[at + 1]) << 16 | UInt32(block[at + 2]) << 8
                | UInt32(block[at + 3])
        }
        func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { x >> n | x << (32 - n) }
        for i in 16..<64 {
            let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
            let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
            w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
        }
        var (a, b, c, d, e, f, g, h) = (state[0], state[1], state[2], state[3], state[4], state[5], state[6], state[7])
        for i in 0..<64 {
            let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
            let choice = (e & f) ^ (~e & g)
            let t1 = h &+ s1 &+ choice &+ Self.k[i] &+ w[i]
            let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
            let majority = (a & b) ^ (a & c) ^ (b & c)
            let t2 = s0 &+ majority
            (h, g, f, e, d, c, b, a) = (g, f, e, d &+ t1, c, b, a, t1 &+ t2)
        }
        for (i, v) in [a, b, c, d, e, f, g, h].enumerated() { state[i] = state[i] &+ v }
    }

    public mutating func update(bufferPointer: UnsafeRawBufferPointer) {
        length &+= UInt64(bufferPointer.count)
        pending.append(contentsOf: bufferPointer)
        var at = 0
        while pending.count - at >= 64 {
            compress(pending[at..<at + 64])
            at += 64
        }
        pending.removeFirst(at)
    }

    public func finalize() -> SHA256Digest {
        var copy = self
        var tail = copy.pending
        tail.append(0x80)
        while tail.count % 64 != 56 { tail.append(0) }
        let bits = length &* 8
        for shift in stride(from: 56, through: 0, by: -8) {
            tail.append(UInt8(truncatingIfNeeded: bits >> UInt64(shift)))
        }
        var at = 0
        while at < tail.count {
            copy.compress(tail[at..<at + 64])
            at += 64
        }
        let bytes = copy.state.flatMap { v in (0..<4).map { UInt8(truncatingIfNeeded: v >> UInt32(24 - 8 * $0)) } }
        return SHA256Digest(inner: DigestBytes(bytes: bytes))
    }
}

public enum Insecure {}

extension Insecure {
    public struct MD5Digest: Digest {
        public static var byteCount: Int { 16 }
        var inner: DigestBytes
        public func makeIterator() -> IndexingIterator<[UInt8]> { inner.makeIterator() }
        public var description: String { "MD5 digest: \(inner.description)" }
    }

    public struct MD5: HashFunction {
        public typealias Digest = MD5Digest
        private var state: [UInt32] = [0x6745_2301, 0xefcd_ab89, 0x98ba_dcfe, 0x1032_5476]
        private var pending: [UInt8] = []
        private var length: UInt64 = 0
        private static let shifts: [UInt32] = [
            7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9,
            14, 20,
            4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6,
            10, 15, 21,
        ]
        private static let table: [UInt32] = (0..<64).map {
            UInt32(truncatingIfNeeded: Int64(abs(sin(Double($0 + 1))) * 4_294_967_296))
        }

        public init() {}

        private mutating func compress(_ block: ArraySlice<UInt8>) {
            var m = [UInt32](repeating: 0, count: 16)
            let base = block.startIndex
            for i in 0..<16 {
                let at = base + i * 4
                m[i] =
                    UInt32(block[at]) | UInt32(block[at + 1]) << 8 | UInt32(block[at + 2]) << 16 | UInt32(block[at + 3])
                    << 24
            }
            var (a, b, c, d) = (state[0], state[1], state[2], state[3])
            for i in 0..<64 {
                var f: UInt32
                var g: Int
                switch i {
                case 0..<16: (f, g) = ((b & c) | (~b & d), i)
                case 16..<32: (f, g) = ((d & b) | (~d & c), (5 * i + 1) % 16)
                case 32..<48: (f, g) = (b ^ c ^ d, (3 * i + 5) % 16)
                default: (f, g) = (c ^ (b | ~d), (7 * i) % 16)
                }
                f = f &+ a &+ Self.table[i] &+ m[g]
                a = d
                d = c
                c = b
                b = b &+ (f << Self.shifts[i] | f >> (32 - Self.shifts[i]))
            }
            state[0] = state[0] &+ a
            state[1] = state[1] &+ b
            state[2] = state[2] &+ c
            state[3] = state[3] &+ d
        }

        public mutating func update(bufferPointer: UnsafeRawBufferPointer) {
            length &+= UInt64(bufferPointer.count)
            pending.append(contentsOf: bufferPointer)
            var at = 0
            while pending.count - at >= 64 {
                compress(pending[at..<at + 64])
                at += 64
            }
            pending.removeFirst(at)
        }

        public func finalize() -> MD5Digest {
            var copy = self
            var tail = copy.pending
            tail.append(0x80)
            while tail.count % 64 != 56 { tail.append(0) }
            let bits = length &* 8
            for shift in stride(from: 0, through: 56, by: 8) {
                tail.append(UInt8(truncatingIfNeeded: bits >> UInt64(shift)))
            }
            var at = 0
            while at < tail.count {
                copy.compress(tail[at..<at + 64])
                at += 64
            }
            let bytes = copy.state.flatMap { v in (0..<4).map { UInt8(truncatingIfNeeded: v >> UInt32(8 * $0)) } }
            return MD5Digest(inner: DigestBytes(bytes: bytes))
        }
    }
}
