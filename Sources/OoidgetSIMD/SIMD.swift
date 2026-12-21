// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// (Apple's own names)
// The part of Apple's `simd` module the engine, Tango and its tests use, over the standard
// library's `SIMD2`, `SIMD3` and `SIMD4`. Matrices are by column, as there.
import Foundation

public func simd_dot<Scalar: FloatingPoint>(_ a: SIMD2<Scalar>, _ b: SIMD2<Scalar>) -> Scalar {
    a.x * b.x + a.y * b.y
}
public func simd_dot<Scalar: FloatingPoint>(_ a: SIMD3<Scalar>, _ b: SIMD3<Scalar>) -> Scalar {
    a.x * b.x + a.y * b.y + a.z * b.z
}
public func simd_dot<Scalar: FloatingPoint>(_ a: SIMD4<Scalar>, _ b: SIMD4<Scalar>) -> Scalar {
    a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w
}

public func simd_length_squared<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> Scalar { simd_dot(x, x) }
public func simd_length_squared<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> Scalar { simd_dot(x, x) }
public func simd_length_squared<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> Scalar { simd_dot(x, x) }

public func simd_length<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> Scalar { simd_length_squared(x).squareRoot() }
public func simd_length<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> Scalar { simd_length_squared(x).squareRoot() }
public func simd_length<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> Scalar { simd_length_squared(x).squareRoot() }

public func simd_distance_squared<Scalar: FloatingPoint>(_ a: SIMD2<Scalar>, _ b: SIMD2<Scalar>) -> Scalar {
    simd_length_squared(a - b)
}
public func simd_distance_squared<Scalar: FloatingPoint>(_ a: SIMD3<Scalar>, _ b: SIMD3<Scalar>) -> Scalar {
    simd_length_squared(a - b)
}
public func simd_distance_squared<Scalar: FloatingPoint>(_ a: SIMD4<Scalar>, _ b: SIMD4<Scalar>) -> Scalar {
    simd_length_squared(a - b)
}

public func simd_distance<Scalar: FloatingPoint>(_ a: SIMD2<Scalar>, _ b: SIMD2<Scalar>) -> Scalar {
    simd_distance_squared(a, b).squareRoot()
}
public func simd_distance<Scalar: FloatingPoint>(_ a: SIMD3<Scalar>, _ b: SIMD3<Scalar>) -> Scalar {
    simd_distance_squared(a, b).squareRoot()
}
public func simd_distance<Scalar: FloatingPoint>(_ a: SIMD4<Scalar>, _ b: SIMD4<Scalar>) -> Scalar {
    simd_distance_squared(a, b).squareRoot()
}

public func simd_normalize<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> SIMD2<Scalar> {
    let length = simd_length(x)
    return length == 0 ? x : x / length
}
public func simd_normalize<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> SIMD3<Scalar> {
    let length = simd_length(x)
    return length == 0 ? x : x / length
}
public func simd_normalize<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> SIMD4<Scalar> {
    let length = simd_length(x)
    return length == 0 ? x : x / length
}

public func simd_cross<Scalar: FloatingPoint>(_ a: SIMD3<Scalar>, _ b: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

public func simd_min<Scalar: Comparable>(_ a: SIMD2<Scalar>, _ b: SIMD2<Scalar>) -> SIMD2<Scalar> {
    SIMD2(Swift.min(a.x, b.x), Swift.min(a.y, b.y))
}
public func simd_min<Scalar: Comparable>(_ a: SIMD3<Scalar>, _ b: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(Swift.min(a.x, b.x), Swift.min(a.y, b.y), Swift.min(a.z, b.z))
}
public func simd_min<Scalar: Comparable>(_ a: SIMD4<Scalar>, _ b: SIMD4<Scalar>) -> SIMD4<Scalar> {
    SIMD4(Swift.min(a.x, b.x), Swift.min(a.y, b.y), Swift.min(a.z, b.z), Swift.min(a.w, b.w))
}
public func simd_max<Scalar: Comparable>(_ a: SIMD2<Scalar>, _ b: SIMD2<Scalar>) -> SIMD2<Scalar> {
    SIMD2(Swift.max(a.x, b.x), Swift.max(a.y, b.y))
}
public func simd_max<Scalar: Comparable>(_ a: SIMD3<Scalar>, _ b: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(Swift.max(a.x, b.x), Swift.max(a.y, b.y), Swift.max(a.z, b.z))
}
public func simd_max<Scalar: Comparable>(_ a: SIMD4<Scalar>, _ b: SIMD4<Scalar>) -> SIMD4<Scalar> {
    SIMD4(Swift.max(a.x, b.x), Swift.max(a.y, b.y), Swift.max(a.z, b.z), Swift.max(a.w, b.w))
}
public func simd_clamp<Scalar: Comparable>(
    _ x: SIMD2<Scalar>, _ low: SIMD2<Scalar>, _ high: SIMD2<Scalar>
) -> SIMD2<Scalar> { simd_min(simd_max(x, low), high) }
public func simd_clamp<Scalar: Comparable>(
    _ x: SIMD3<Scalar>, _ low: SIMD3<Scalar>, _ high: SIMD3<Scalar>
) -> SIMD3<Scalar> { simd_min(simd_max(x, low), high) }
public func simd_clamp<Scalar: Comparable>(
    _ x: SIMD4<Scalar>, _ low: SIMD4<Scalar>, _ high: SIMD4<Scalar>
) -> SIMD4<Scalar> { simd_min(simd_max(x, low), high) }

public func simd_reduce_min<Scalar: Comparable>(_ x: SIMD2<Scalar>) -> Scalar { Swift.min(x.x, x.y) }
public func simd_reduce_min<Scalar: Comparable>(_ x: SIMD3<Scalar>) -> Scalar {
    Swift.min(x.x, Swift.min(x.y, x.z))
}
public func simd_reduce_min<Scalar: Comparable>(_ x: SIMD4<Scalar>) -> Scalar {
    Swift.min(Swift.min(x.x, x.y), Swift.min(x.z, x.w))
}
public func simd_reduce_max<Scalar: Comparable>(_ x: SIMD2<Scalar>) -> Scalar { Swift.max(x.x, x.y) }
public func simd_reduce_max<Scalar: Comparable>(_ x: SIMD3<Scalar>) -> Scalar {
    Swift.max(x.x, Swift.max(x.y, x.z))
}
public func simd_reduce_max<Scalar: Comparable>(_ x: SIMD4<Scalar>) -> Scalar {
    Swift.max(Swift.max(x.x, x.y), Swift.max(x.z, x.w))
}

public func abs<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> SIMD2<Scalar> {
    SIMD2(Swift.abs(x.x), Swift.abs(x.y))
}
public func abs<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(Swift.abs(x.x), Swift.abs(x.y), Swift.abs(x.z))
}
public func abs<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> SIMD4<Scalar> {
    SIMD4(Swift.abs(x.x), Swift.abs(x.y), Swift.abs(x.z), Swift.abs(x.w))
}

public func floor<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> SIMD2<Scalar> {
    SIMD2(x.x.rounded(.down), x.y.rounded(.down))
}
public func floor<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(x.x.rounded(.down), x.y.rounded(.down), x.z.rounded(.down))
}
public func floor<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> SIMD4<Scalar> {
    SIMD4(x.x.rounded(.down), x.y.rounded(.down), x.z.rounded(.down), x.w.rounded(.down))
}
public func ceil<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> SIMD2<Scalar> {
    SIMD2(x.x.rounded(.up), x.y.rounded(.up))
}
public func ceil<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(x.x.rounded(.up), x.y.rounded(.up), x.z.rounded(.up))
}
public func ceil<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> SIMD4<Scalar> {
    SIMD4(x.x.rounded(.up), x.y.rounded(.up), x.z.rounded(.up), x.w.rounded(.up))
}
public func round<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> SIMD2<Scalar> {
    SIMD2(x.x.rounded(.toNearestOrAwayFromZero), x.y.rounded(.toNearestOrAwayFromZero))
}
public func round<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(
        x.x.rounded(.toNearestOrAwayFromZero), x.y.rounded(.toNearestOrAwayFromZero),
        x.z.rounded(.toNearestOrAwayFromZero))
}
public func round<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> SIMD4<Scalar> {
    SIMD4(
        x.x.rounded(.toNearestOrAwayFromZero), x.y.rounded(.toNearestOrAwayFromZero),
        x.z.rounded(.toNearestOrAwayFromZero), x.w.rounded(.toNearestOrAwayFromZero))
}
public func trunc<Scalar: FloatingPoint>(_ x: SIMD2<Scalar>) -> SIMD2<Scalar> {
    SIMD2(x.x.rounded(.towardZero), x.y.rounded(.towardZero))
}
public func trunc<Scalar: FloatingPoint>(_ x: SIMD3<Scalar>) -> SIMD3<Scalar> {
    SIMD3(x.x.rounded(.towardZero), x.y.rounded(.towardZero), x.z.rounded(.towardZero))
}
public func trunc<Scalar: FloatingPoint>(_ x: SIMD4<Scalar>) -> SIMD4<Scalar> {
    SIMD4(x.x.rounded(.towardZero), x.y.rounded(.towardZero), x.z.rounded(.towardZero), x.w.rounded(.towardZero))
}

/// A turn, as a quaternion.
public struct simd_quatf: Hashable, Sendable {
    /// x, y, z of the axis part, then the real part.
    public var vector: SIMD4<Float>

    public init(vector: SIMD4<Float>) {
        self.vector = vector
    }

    public init(angle: Float, axis: SIMD3<Float>) {
        let length = simd_length(axis)
        let unit = length == 0 ? SIMD3<Float>(0, 0, 1) : axis / length
        let sine = sin(angle / 2)
        vector = SIMD4(unit.x * sine, unit.y * sine, unit.z * sine, cos(angle / 2))
    }

    public init(_ matrix: simd_float4x4) {
        let x = SIMD3<Float>(matrix.columns.0.x, matrix.columns.0.y, matrix.columns.0.z)
        let y = SIMD3<Float>(matrix.columns.1.x, matrix.columns.1.y, matrix.columns.1.z)
        let z = SIMD3<Float>(matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z)
        let sx = simd_length(x)
        let sy = simd_length(y)
        let sz = simd_length(z)
        let r00 = sx == 0 ? 1 : x.x / sx
        let r10 = sx == 0 ? 0 : x.y / sx
        let r20 = sx == 0 ? 0 : x.z / sx
        let r01 = sy == 0 ? 0 : y.x / sy
        let r11 = sy == 0 ? 1 : y.y / sy
        let r21 = sy == 0 ? 0 : y.z / sy
        let r02 = sz == 0 ? 0 : z.x / sz
        let r12 = sz == 0 ? 0 : z.y / sz
        let r22 = sz == 0 ? 1 : z.z / sz
        let trace = r00 + r11 + r22
        if trace > 0 {
            let s = (trace + 1).squareRoot() * 2
            vector = SIMD4((r21 - r12) / s, (r02 - r20) / s, (r10 - r01) / s, s / 4)
        } else if r00 > r11 && r00 > r22 {
            let s = (1 + r00 - r11 - r22).squareRoot() * 2
            vector = SIMD4(s / 4, (r01 + r10) / s, (r02 + r20) / s, (r21 - r12) / s)
        } else if r11 > r22 {
            let s = (1 + r11 - r00 - r22).squareRoot() * 2
            vector = SIMD4((r01 + r10) / s, s / 4, (r12 + r21) / s, (r02 - r20) / s)
        } else {
            let s = (1 + r22 - r00 - r11).squareRoot() * 2
            vector = SIMD4((r02 + r20) / s, (r12 + r21) / s, s / 4, (r10 - r01) / s)
        }
    }

    public var real: Float { vector.w }
    public var imag: SIMD3<Float> { SIMD3(vector.x, vector.y, vector.z) }

    public static func * (a: simd_quatf, b: simd_quatf) -> simd_quatf {
        let w = a.vector.w * b.vector.w - simd_dot(a.imag, b.imag)
        let v = a.imag * b.vector.w + b.imag * a.vector.w + simd_cross(a.imag, b.imag)
        return simd_quatf(vector: SIMD4(v.x, v.y, v.z, w))
    }

    public func act(_ vector: SIMD3<Float>) -> SIMD3<Float> {
        let t = 2 * simd_cross(imag, vector)
        return vector + self.vector.w * t + simd_cross(imag, t)
    }
}

/// A turn, as a double-precision quaternion.
public struct simd_quatd: Hashable, Sendable {
    /// x, y, z of the axis part, then the real part.
    public var vector: SIMD4<Double>

    public init(vector: SIMD4<Double>) {
        self.vector = vector
    }

    public init(angle: Double, axis: SIMD3<Double>) {
        let length = simd_length(axis)
        let unit = length == 0 ? SIMD3<Double>(0, 0, 1) : axis / length
        let sine = sin(angle / 2)
        vector = SIMD4(unit.x * sine, unit.y * sine, unit.z * sine, cos(angle / 2))
    }

    public var real: Double { vector.w }
    public var imag: SIMD3<Double> { SIMD3(vector.x, vector.y, vector.z) }

    public static func * (a: simd_quatd, b: simd_quatd) -> simd_quatd {
        let w = a.vector.w * b.vector.w - simd_dot(a.imag, b.imag)
        let v = a.imag * b.vector.w + b.imag * a.vector.w + simd_cross(a.imag, b.imag)
        return simd_quatd(vector: SIMD4(v.x, v.y, v.z, w))
    }

    public func act(_ vector: SIMD3<Double>) -> SIMD3<Double> {
        let t = 2 * simd_cross(imag, vector)
        return vector + self.vector.w * t + simd_cross(imag, t)
    }
}

public func simd_slerp(_ q0: simd_quatf, _ q1: simd_quatf, _ t: Float) -> simd_quatf {
    let a = q0.vector
    var b = q1.vector
    var dot = simd_dot(a, b)
    if dot < 0 {
        b = -b
        dot = -dot
    }
    if dot > 0.9995 {
        let result = simd_normalize(a + (b - a) * t)
        return simd_quatf(vector: result)
    }
    let angle = acos(min(1, max(-1, dot)))
    let sine = sin(angle)
    let wa = sin((1 - t) * angle) / sine
    let wb = sin(t * angle) / sine
    return simd_quatf(vector: a * wa + b * wb)
}

public func simd_slerp(_ q0: simd_quatd, _ q1: simd_quatd, _ t: Double) -> simd_quatd {
    let a = q0.vector
    var b = q1.vector
    var dot = simd_dot(a, b)
    if dot < 0 {
        b = -b
        dot = -dot
    }
    if dot > 0.9995 {
        let result = simd_normalize(a + (b - a) * t)
        return simd_quatd(vector: result)
    }
    let angle = acos(min(1, max(-1, dot)))
    let sine = sin(angle)
    let wa = sin((1 - t) * angle) / sine
    let wb = sin(t * angle) / sine
    return simd_quatd(vector: a * wa + b * wb)
}

public struct simd_float4x4: Sendable, Equatable {
    public var columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)

    public init(columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)) {
        self.columns = columns
    }

    public init(_ scalar: Float) {
        let column = SIMD4<Float>(repeating: scalar)
        self.init(columns: (column, column, column, column))
    }

    public init(diagonal d: SIMD4<Float>) {
        self.init(columns: (SIMD4(d.x, 0, 0, 0), SIMD4(0, d.y, 0, 0), SIMD4(0, 0, d.z, 0), SIMD4(0, 0, 0, d.w)))
    }

    public init(rows: [SIMD4<Float>]) {
        precondition(rows.count == 4, "A 4x4 matrix has four rows.")
        func column(_ i: Int) -> SIMD4<Float> { SIMD4(rows[0][i], rows[1][i], rows[2][i], rows[3][i]) }
        self.init(columns: (column(0), column(1), column(2), column(3)))
    }

    public init(_ turn: simd_quatf) {
        let (x, y, z, w) = (turn.vector.x, turn.vector.y, turn.vector.z, turn.vector.w)
        self.init(rows: [
            SIMD4(1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0),
            SIMD4(2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0),
            SIMD4(2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0),
            SIMD4(0, 0, 0, 1),
        ])
    }

    public subscript(column: Int) -> SIMD4<Float> {
        get {
            switch column {
            case 0: columns.0
            case 1: columns.1
            case 2: columns.2
            case 3: columns.3
            default: preconditionFailure("A 4x4 matrix has four columns.")
            }
        }
        set {
            switch column {
            case 0: columns.0 = newValue
            case 1: columns.1 = newValue
            case 2: columns.2 = newValue
            case 3: columns.3 = newValue
            default: preconditionFailure("A 4x4 matrix has four columns.")
            }
        }
    }

    public static func == (a: simd_float4x4, b: simd_float4x4) -> Bool {
        a.columns == b.columns
    }

    public static func * (m: simd_float4x4, v: SIMD4<Float>) -> SIMD4<Float> {
        m.columns.0 * v.x + m.columns.1 * v.y + m.columns.2 * v.z + m.columns.3 * v.w
    }

    public static func * (a: simd_float4x4, b: simd_float4x4) -> simd_float4x4 {
        simd_float4x4(columns: (a * b.columns.0, a * b.columns.1, a * b.columns.2, a * b.columns.3))
    }

    public var determinant: Float {
        let m = self
        func minor(_ r0: Int, _ r1: Int, _ r2: Int, _ c0: Int, _ c1: Int, _ c2: Int) -> Float {
            let a = m[c0][r0]
            let b = m[c1][r0]
            let c = m[c2][r0]
            let d = m[c0][r1]
            let e = m[c1][r1]
            let f = m[c2][r1]
            let g = m[c0][r2]
            let h = m[c1][r2]
            let i = m[c2][r2]
            return a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
        }
        let cofactor0 = minor(1, 2, 3, 1, 2, 3)
        let cofactor1 = minor(1, 2, 3, 0, 2, 3)
        let cofactor2 = minor(1, 2, 3, 0, 1, 3)
        let cofactor3 = minor(1, 2, 3, 0, 1, 2)
        return columns.0.x * cofactor0 - columns.1.x * cofactor1 + columns.2.x * cofactor2
            - columns.3.x * cofactor3
    }
}

public let matrix_identity_float4x4 = simd_float4x4(diagonal: SIMD4(1, 1, 1, 1))

extension simd_float4x4 {
    public var transpose: simd_float4x4 {
        simd_float4x4(rows: [columns.0, columns.1, columns.2, columns.3])
    }

    /// The matrix that undoes this one (Gauss-Jordan); all NaN where a pivot is exactly zero. A matrix singular only up to roundoff gives a huge finite one.
    public var inverse: simd_float4x4 {
        var a = [[Float]](repeating: [Float](repeating: 0, count: 8), count: 4)
        for c in 0..<4 { for row in 0..<4 { a[row][c] = self[c][row] } }
        for i in 0..<4 { a[i][4 + i] = 1 }
        for column in 0..<4 {
            var pivot = column
            for row in column..<4 where abs(a[row][column]) > abs(a[pivot][column]) { pivot = row }
            a.swapAt(column, pivot)
            let divisor = a[column][column]
            if divisor == 0 {
                let nan = SIMD4<Float>(repeating: .nan)
                return simd_float4x4(columns: (nan, nan, nan, nan))
            }
            for k in 0..<8 { a[column][k] /= divisor }
            for row in 0..<4 where row != column {
                let factor = a[row][column]
                if factor != 0 { for k in 0..<8 { a[row][k] -= factor * a[column][k] } }
            }
        }
        return simd_float4x4(rows: (0..<4).map { SIMD4(a[$0][4], a[$0][5], a[$0][6], a[$0][7]) })
    }
}

public struct simd_double3x3: Sendable, Equatable {
    public var columns: (SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)

    public init(columns: (SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)) {
        self.columns = columns
    }

    public init(rows: [SIMD3<Double>]) {
        precondition(rows.count == 3, "A 3x3 matrix has three rows.")
        func column(_ i: Int) -> SIMD3<Double> { SIMD3(rows[0][i], rows[1][i], rows[2][i]) }
        self.init(columns: (column(0), column(1), column(2)))
    }

    public init(diagonal: SIMD3<Double>) {
        self.init(columns: (SIMD3(diagonal.x, 0, 0), SIMD3(0, diagonal.y, 0), SIMD3(0, 0, diagonal.z)))
    }

    public subscript(column: Int) -> SIMD3<Double> {
        get {
            switch column {
            case 0: columns.0
            case 1: columns.1
            case 2: columns.2
            default: preconditionFailure("A 3x3 matrix has three columns.")
            }
        }
        set {
            switch column {
            case 0: columns.0 = newValue
            case 1: columns.1 = newValue
            case 2: columns.2 = newValue
            default: preconditionFailure("A 3x3 matrix has three columns.")
            }
        }
    }

    public static func == (a: simd_double3x3, b: simd_double3x3) -> Bool {
        a.columns == b.columns
    }

    public var transpose: simd_double3x3 {
        simd_double3x3(rows: [columns.0, columns.1, columns.2])
    }

    public static func * (m: simd_double3x3, v: SIMD3<Double>) -> SIMD3<Double> {
        m.columns.0 * v.x + m.columns.1 * v.y + m.columns.2 * v.z
    }

    public static func * (a: simd_double3x3, b: simd_double3x3) -> simd_double3x3 {
        simd_double3x3(columns: (a * b.columns.0, a * b.columns.1, a * b.columns.2))
    }
}
