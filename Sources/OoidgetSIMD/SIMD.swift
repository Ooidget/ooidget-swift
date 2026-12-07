// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// (Apple's own names)
// The part of Apple's `simd` module the engine and its tests use, over the standard
// library's `SIMD3` and `SIMD4`. Matrices are by column, as there.
import Foundation

public func simd_min(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> { pointwiseMin(a, b) }
public func simd_max(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> { pointwiseMax(a, b) }
public func simd_clamp(_ x: SIMD3<Float>, _ low: SIMD3<Float>, _ high: SIMD3<Float>) -> SIMD3<Float> {
    pointwiseMin(pointwiseMax(x, low), high)
}
public func simd_reduce_min(_ x: SIMD3<Float>) -> Float { x.min() }
public func simd_reduce_max(_ x: SIMD3<Float>) -> Float { x.max() }
public func simd_dot(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float { (a * b).sum() }
public func simd_dot(_ a: SIMD4<Float>, _ b: SIMD4<Float>) -> Float { (a * b).sum() }
public func simd_length(_ x: SIMD3<Float>) -> Float { simd_dot(x, x).squareRoot() }
public func simd_normalize(_ x: SIMD3<Float>) -> SIMD3<Float> { x / simd_length(x) }
public func simd_cross(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
    SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

/// A turn, as a quaternion.
public struct simd_quatf: Hashable, Sendable {
    /// x, y, z of the axis part, then the real part.
    public var vector: SIMD4<Float>

    public init(angle: Float, axis: SIMD3<Float>) {
        let sine = sin(angle / 2)
        vector = SIMD4(axis.x * sine, axis.y * sine, axis.z * sine, cos(angle / 2))
    }
}

public struct simd_float4x4: Sendable, Equatable {
    public var columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)

    public init(columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)) {
        self.columns = columns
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
        switch column {
        case 0: columns.0
        case 1: columns.1
        case 2: columns.2
        case 3: columns.3
        default: preconditionFailure("A 4x4 matrix has four columns.")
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
}

public let matrix_identity_float4x4 = simd_float4x4(diagonal: SIMD4(1, 1, 1, 1))

public func simd_distance_squared(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float { simd_dot(a - b, a - b) }
public func simd_distance(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float { simd_distance_squared(a, b).squareRoot() }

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
