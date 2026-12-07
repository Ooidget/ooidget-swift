import Foundation
import Testing

@testable import OoidgetDrawnUI

@Suite struct SVGArcTests {
    /// Minified path data runs an arc's two flags into the number after them.
    @Test func anArcsFlagsMayRunIntoWhatFollows() {
        let tight = SVGPath.parsed("M2 12a10 10 0 00-1.755-.325C15.833 5.5 1 1 2 2", scale: 1, origin: .zero)
        let spaced = SVGPath.parsed("M2 12a10 10 0 0 0 -1.755 -.325C15.833 5.5 1 1 2 2", scale: 1, origin: .zero)
        #expect(tight.rest.isEmpty && spaced.rest.isEmpty)
        #expect(tight.path.verbs == spaced.path.verbs && tight.path.verbs.count > 2)
    }
}
