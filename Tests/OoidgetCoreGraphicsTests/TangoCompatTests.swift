import Foundation
import Testing
import simd

@testable import OoidgetCoreGraphics

@Suite struct TangoCompatTests {
    @Test func doublePrecisionVectorAndQuaternionMath() {
        let a = SIMD3<Double>(1, 2, 2)
        let b = SIMD3<Double>(-1, 0, 3)
        #expect(simd_length_squared(a) == 9)
        #expect(simd_length(a) == 3)
        #expect(simd_dot(a, b) == 5)
        #expect(simd_cross(a, b) == SIMD3<Double>(6, -5, 2))
        #expect(simd_normalize(a) == SIMD3<Double>(1.0 / 3, 2.0 / 3, 2.0 / 3))
        #expect(simd_reduce_max(a) == 2)
        #expect(simd_clamp(a, SIMD3<Double>(repeating: 0), SIMD3<Double>(repeating: 1)) == SIMD3<Double>(1, 1, 1))

        let q = simd_quatd(angle: .pi / 2, axis: SIMD3<Double>(0, 0, 1))
        let acted = q.act(SIMD3<Double>(1, 0, 0))
        #expect(abs(acted.x) < 1e-12)
        #expect(abs(acted.y - 1) < 1e-12)
        #expect(abs(acted.z) < 1e-12)
        let half = simd_slerp(simd_quatd(angle: 0, axis: SIMD3<Double>(0, 0, 1)), q, 0.5)
        #expect(abs(half.act(SIMD3<Double>(1, 0, 0)).y - sin(.pi / 4)) < 1e-12)

        let m = simd_double3x3(rows: [SIMD3<Double>(0, -1, 0), SIMD3<Double>(1, 0, 0), SIMD3<Double>(0, 0, 1)])
        #expect(m * SIMD3<Double>(1, 0, 0) == SIMD3<Double>(0, 1, 0))
        #expect(m.transpose * SIMD3<Double>(0, 1, 0) == SIMD3<Double>(1, 0, 0))
    }

    @Test func matrixAndGeometryTransforms() {
        var m = simd_float4x4(diagonal: SIMD4<Float>(2, 3, 4, 1))
        m.columns.3 = SIMD4<Float>(5, 6, 7, 1)
        #expect(m.determinant == 24)
        let inverse = m.inverse
        #expect(abs(inverse.columns.0.x - 0.5) < 1e-6)
        #expect(abs((m * inverse).columns.3.x) < 1e-6)
        #expect(m * SIMD4<Float>(1, 1, 1, 1) == SIMD4<Float>(7, 9, 11, 1))

        let q = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
        let rotated = simd_float4x4(q) * SIMD4<Float>(1, 0, 0, 1)
        #expect(abs(rotated.x) < 1e-6)
        #expect(abs(rotated.y - 1) < 1e-6)

        let combined = CATransform3DConcat(
            CATransform3DMakeTranslation(10, 0, 0), CATransform3DMakeScale(2, 2, 2))
        #expect(combined.m41 == 10)
        #expect(combined.m11 == 2)
        #expect(CATransform3DIdentity == CATransform3D())

        let size = CGSize(width: 3, height: 4).applying(CGAffineTransform(scaleX: 2, y: 3))
        #expect(size == CGSize(width: 6, height: 12))
        #expect(CGColorSpaceCreateDeviceGray().numberOfComponents == 1)
    }

    @Test func zlibRoundTrip() throws {
        let original = Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 31 % 251) })
        let compressed = try (original as NSData).compressed(using: .zlib) as Data
        #expect(compressed.count < original.count)
        let restored = try (compressed as NSData).decompressed(using: .zlib) as Data
        #expect(restored == original)
    }
}
