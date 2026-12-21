// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// The small part of Accelerate's vDSP that audio analysis uses, in Swift.
import Foundation

public enum vDSP {
    public enum DFTDirection: Sendable {
        case forward
        case inverse
    }
    public enum DFTTransformType: Sendable {
        case complexComplex
        case realComplex
        case complexReal
    }
    public enum WindowSequence: Sendable {
        case hanningDenormalized
        case hanningNormalized
        case hamming
    }

    public static func multiply(_ a: [Float], _ b: [Float]) -> [Float] {
        zip(a, b).map { $0 * $1 }
    }
    public static func multiply(_ a: [Double], _ b: [Double]) -> [Double] {
        zip(a, b).map { $0 * $1 }
    }
    public static func add(_ a: [Float], _ b: [Float]) -> [Float] {
        zip(a, b).map { $0 + $1 }
    }
    public static func add(_ a: [Double], _ b: [Double]) -> [Double] {
        zip(a, b).map { $0 + $1 }
    }
    public static func subtract(_ a: [Float], _ b: [Float]) -> [Float] {
        zip(a, b).map { $0 - $1 }
    }
    public static func subtract(_ a: [Double], _ b: [Double]) -> [Double] {
        zip(a, b).map { $0 - $1 }
    }

    public static func window<T: BinaryFloatingPoint>(
        ofType type: T.Type, usingSequence sequence: WindowSequence, count: Int, isHalfWindow: Bool
    ) -> [T] {
        guard count > 0 else { return [] }
        let n = isHalfWindow ? count * 2 : count
        return (0..<count).map { i in
            switch sequence {
            case .hanningDenormalized:
                if n == 1 { return T(1) }
                return T(0.5 - 0.5 * cos(2 * Double.pi * Double(i) / Double(n - 1)))
            case .hanningNormalized:
                if n == 1 { return T(1) }
                return T(0.5 * (1 - cos(2 * Double.pi * Double(i) / Double(n - 1))))
            case .hamming:
                if n == 1 { return T(1) }
                return T(0.54 - 0.46 * cos(2 * Double.pi * Double(i) / Double(n - 1)))
            }
        }
    }

    public final class DiscreteFourierTransform {
        let count: Int
        let direction: DFTDirection

        public init<T>(
            count: Int, direction: DFTDirection, transformType: DFTTransformType, ofType type: T.Type
        ) throws {
            guard count > 0 else { throw CocoaError(.featureUnsupported) }
            self.count = count
            self.direction = direction
        }

        public func transform<T: BinaryFloatingPoint>(
            real: [T], imaginary: [T]
        ) -> (real: [T], imaginary: [T])? {
            guard real.count == count, imaginary.count == count else { return nil }
            let sign: Double = direction == .forward ? -1 : 1
            var outReal = [T](repeating: 0, count: count)
            var outImag = [T](repeating: 0, count: count)
            let n = count
            if n > 1 && (n & (n - 1)) == 0 {
                // Iterative radix-2 FFT.
                var re = real.map { Double($0) }
                var im = imaginary.map { Double($0) }
                var j = 0
                for i in 1..<n {
                    var bit = n >> 1
                    while j & bit != 0 {
                        j ^= bit
                        bit >>= 1
                    }
                    j ^= bit
                    if i < j {
                        re.swapAt(i, j)
                        im.swapAt(i, j)
                    }
                }
                var len = 2
                while len <= n {
                    let angle = sign * 2 * Double.pi / Double(len)
                    let wRe = cos(angle)
                    let wIm = sin(angle)
                    var i = 0
                    while i < n {
                        var curRe = 1.0
                        var curIm = 0.0
                        for k in 0..<(len / 2) {
                            let uRe = re[i + k]
                            let uIm = im[i + k]
                            let vRe = re[i + k + len / 2] * curRe - im[i + k + len / 2] * curIm
                            let vIm = re[i + k + len / 2] * curIm + im[i + k + len / 2] * curRe
                            re[i + k] = uRe + vRe
                            im[i + k] = uIm + vIm
                            re[i + k + len / 2] = uRe - vRe
                            im[i + k + len / 2] = uIm - vIm
                            let nextRe = curRe * wRe - curIm * wIm
                            curIm = curRe * wIm + curIm * wRe
                            curRe = nextRe
                        }
                        i += len
                    }
                    len <<= 1
                }
                let factor: T = direction == .inverse ? T(1.0 / Double(n)) : T(1)
                for i in 0..<n {
                    outReal[i] = T(re[i]) * factor
                    outImag[i] = T(im[i]) * factor
                }
            } else {
                for k in 0..<n {
                    var sumRe = 0.0
                    var sumIm = 0.0
                    for t in 0..<n {
                        let angle = sign * 2 * Double.pi * Double(k * t) / Double(n)
                        let c = cos(angle)
                        let s = sin(angle)
                        sumRe += Double(real[t]) * c - Double(imaginary[t]) * s
                        sumIm += Double(real[t]) * s + Double(imaginary[t]) * c
                    }
                    outReal[k] = T(sumRe)
                    outImag[k] = T(sumIm)
                }
            }
            return (outReal, outImag)
        }
    }
}
