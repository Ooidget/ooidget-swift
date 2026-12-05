/// How much larger or smaller the substitute faces are set, so that lines come out as wide as in the Mac's: fitted to
/// the advances macOS 27 gives some hundreds of an app's labels, SF Pro against Inter and SF Mono against JetBrains
/// Mono (a line is then half a point off at the median; shapes still differ). Applied also where a substitute is not
/// installed and the host's own face stands in, which it was not fitted to.
enum SubstituteFit {
    private static let sizes: [Double] = [10, 11, 12, 13, 15, 17, 22, 26]
    private static let proportional: [(weight: Double, scales: [Double])] = [
        (400, [1.0191, 1.0072, 0.9953, 0.9834, 0.9635, 0.9436, 0.9065, 0.9002]),
        (600, [1.0386, 1.0269, 1.0152, 1.0035, 0.9841, 0.9646, 0.9324, 0.9293]),
        (700, [1.0512, 1.0397, 1.0281, 1.0165, 0.9973, 0.978, 0.9485, 0.9471]),
    ]
    private static let monospaced = 1.0303

    /// The size a substitute is set at to stand for the Mac's face at `font`'s.
    static func size(_ font: Font) -> Double {
        guard !font.mono else { return font.size * monospaced }
        let byWeight = proportional.map { ($0.weight, between(font.size, Array(zip(sizes, $0.scales)))) }
        return font.size * between(Double(font.weight), byWeight)
    }

    /// The value at `x` on the lines through `points` (in order of their x), level beyond the ends.
    private static func between(_ x: Double, _ points: [(Double, Double)]) -> Double {
        guard let after = points.firstIndex(where: { $0.0 >= x }) else { return points[points.count - 1].1 }
        guard after > 0 else { return points[0].1 }
        let (low, high) = (points[after - 1], points[after])
        return low.1 + (high.1 - low.1) * (x - low.0) / (high.0 - low.0)
    }
}
