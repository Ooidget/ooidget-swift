import OoidgetCoreGraphics
import OoidgetSIMD
import Testing

@Suite struct GeometryTests {
    func near(_ a: CGPoint, _ b: CGPoint) -> Bool { abs(a.x - b.x) < 1e-9 && abs(a.y - b.y) < 1e-9 }

    @Test func transformsComposeAsCoreGraphicsDoes() {
        let turned = CGAffineTransform(rotationAngle: .pi / 2)
        #expect(near(CGPoint(x: 1, y: 0).applying(turned), CGPoint(x: 0, y: 1)))
        // `translatedBy` happens before what it is applied to; `concatenating` after.
        let scaled = CGAffineTransform(scaleX: 2, y: 3)
        #expect(CGPoint(x: 1, y: 1).applying(scaled.translatedBy(x: 1, y: 0)) == CGPoint(x: 4, y: 3))
        #expect(
            CGPoint(x: 1, y: 1).applying(scaled.concatenating(CGAffineTransform(translationX: 1, y: 0)))
                == CGPoint(x: 3, y: 3))
        let mixed = turned.scaledBy(x: 2, y: 5).translatedBy(x: -3, y: 7)
        #expect(near(CGPoint(x: 4, y: 9).applying(mixed).applying(mixed.inverted()), CGPoint(x: 4, y: 9)))
        #expect(CGAffineTransform(scaleX: 0, y: 1).inverted() == CGAffineTransform(scaleX: 0, y: 1))
        #expect(
            CGRect(x: 0, y: 0, width: 2, height: 1).applying(CGAffineTransform(scaleX: -1, y: 1))
                == CGRect(x: -2, y: 0, width: 2, height: 1))
    }

    @Test func aPathsBoxFollowsItsCurvesNotTheirControls() {
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addCurve(to: CGPoint(x: 4, y: 0), control1: CGPoint(x: 0, y: 4), control2: CGPoint(x: 4, y: 4))
        #expect(path.boundingBoxOfPath == CGRect(x: 0, y: 0, width: 4, height: 3))
        #expect(path.boundingBox == CGRect(x: 0, y: 0, width: 4, height: 4))
        #expect(CGMutablePath().boundingBoxOfPath.isNull)
    }

    @Test func roundShapesFillTheirBox() {
        for build: (CGMutablePath, CGRect) -> Void in [
            { $0.addEllipse(in: $1) }, { $0.addRoundedRect(in: $1, cornerWidth: 3, cornerHeight: 2) },
            { $0.addRect($1) },
        ] {
            let path = CGMutablePath()
            let rect = CGRect(x: 2, y: 3, width: 10, height: 8)
            build(path, rect)
            let box = path.boundingBoxOfPath
            #expect(near(box.origin, rect.origin) && abs(box.width - 10) < 1e-9 && abs(box.height - 8) < 1e-9)
            #expect(path.elements.last == .close)
            // No line of no length where an arc starts at the current point.
            if case .move(let from) = path.elements[0], case .line(let to) = path.elements[1] { #expect(from != to) }
        }
    }

    @Test func anArcTurnsTheWayItIsTold() {
        func arc(clockwise: Bool) -> CGRect {
            let path = CGMutablePath()
            path.addArc(center: .zero, radius: 1, startAngle: 0, endAngle: .pi / 2, clockwise: clockwise)
            return path.boundingBoxOfPath
        }
        // A quarter turn one way, three quarters the other.
        #expect(abs(arc(clockwise: false).minX) < 1e-9)
        #expect(abs(arc(clockwise: true).minX + 1) < 1e-9)
    }

    @Test func aQuaternionTurnsAsItsAxisSays() {
        let turned = simd_float4x4(simd_quatf(angle: .pi / 2, axis: SIMD3(0, 1, 0))) * SIMD4(1, 0, 0, 1)
        #expect(abs(turned.x) < 1e-6 && abs(turned.z + 1) < 1e-6 && turned.w == 1)
    }

    @Test func aMatrixTimesItsInverseIsTheIdentity() {
        let m = simd_float4x4(rows: [SIMD4(2, 0, 1, 3), SIMD4(0, 3, 0, -1), SIMD4(1, 0, 4, 2), SIMD4(0, 0, 0, 1)])
        let product = m * m.inverse
        for c in 0..<4 { for r in 0..<4 { #expect(abs(product[c][r] - (c == r ? 1 : 0)) < 1e-5) } }
        #expect(simd_distance_squared(SIMD3(1, 2, 3), SIMD3(4, 6, 3)) == 25)
    }
}
