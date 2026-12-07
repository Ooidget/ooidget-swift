import Foundation
import Testing

@testable import OoidgetDrawnUI

@Suite struct SVGCurveTests {
    /// Smooth and quadratic curves, which icon sets write: all of the data must be read.
    @Test func smoothAndQuadraticCurvesAreReadWhole() {
        for data in ["M2 2C4 2 6 4 6 6S8 10 10 10", "M2 12q4-8 8 0t8 0", "m4 4c1 0 2 1 2 2s1 2 2 2Q10 10 12 8T16 8Z"] {
            let (path, rest) = SVGPath.parsed(data, scale: 1, origin: .zero)
            #expect(rest.isEmpty, "\(data): \(rest)")
            #expect(path.verbs.count >= 3)
        }
    }

    /// `S` starts from the last curve's far control point, mirrored.
    @Test func aSmoothCurveMirrorsTheControlBeforeIt() {
        let smooth = SVGPath.parsed("M0 0C1 0 2 1 2 2S3 4 4 4", scale: 1, origin: .zero)
        let whole = SVGPath.parsed("M0 0C1 0 2 1 2 2C2 3 3 4 4 4", scale: 1, origin: .zero)
        #expect(smooth.path.verbs == whole.path.verbs)
    }
}
