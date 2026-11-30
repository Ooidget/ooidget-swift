import Testing

@testable import OoidgetKit

@Suite struct PushedStateTests {
    /// What the window was last sent is kept as the screen's own values, so that comparing the next push with it takes
    /// no time for a member that has not changed - after going back too, when it starts from the window's copies.
    @Test func afterGoingBackTheScreensOwnValuesAreKept() throws {
        try host.with { app, _ in
            let screen = FakeScreen()
            screen.items = (0..<100).map { .number(Double($0)) }
            let shown = try ScreenWindow(
                headless: app, showing: screen, width: 200, height: 100, bundle: testBundle.text)
            defer { shown.window.close() }
            shown.open { FakeScreen("other") }
            shown.perform([.back], of: shown.screen)
            func address(_ value: JSON?) -> UnsafeRawPointer? {
                guard case .array(let items)? = value else { return nil }
                return items.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress) }
            }
            #expect(address(shown.pushed["items"]) == address(.array(screen.items)))
            #expect(screen.changes.count == 1, "and nothing was sent again")
        }
    }
}
