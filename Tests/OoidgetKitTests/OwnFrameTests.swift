import OoidgetTesting
import Testing

@testable import OoidgetKit

/// An app's own window frame, asked for before its windows: what their roots are told (headless: nothing shown).
@Suite struct OwnFrameTests {
    @Test func anOwnFrameIsAskedForBeforeAnyWindow() throws {
        try host.alone {
            let app = try Application(name: "ooidget-swift-frame")
            #expect(app.environment["windowFrame"] == "system")
            #expect(throws: OoidgetError.self) { try app.useOwnFrame(titlebar: 0) }
            try app.useOwnFrame(titlebar: 52)
            #if os(macOS)
                #expect(app.environment["windowFrame"] == "overlay")
            #else
                #expect(app.environment["windowFrame"] == "app")
            #endif
            let window = try Window(headless: app, width: 400, height: 300, bundle: testBundle.text, root: "page")
            #expect(throws: OoidgetError.self) { try app.useOwnFrame(titlebar: 40) }
            window.close()
        }
    }
}
