import Foundation
import Testing

@testable import OoidgetDrawnUI

/// A view that says whether its window has the desktop's focus.
private struct Activeness: View {
    @Environment(\.appearsActive) private var active
    var body: some View { Text(active ? "in front" : "left") }
}

@MainActor @Suite struct AppearsActiveTests {
    @Test func aWindowThatIsLeftSaysSoToItsViews() throws {
        let view = try Driven(Activeness())
        #expect(view.texts.contains("in front"))
        view.host.appearsActive = false
        #expect(view.texts.contains("left"))
        view.host.appearsActive = true
        #expect(view.texts.contains("in front"))
    }
}
