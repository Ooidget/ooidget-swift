import Testing

@testable import OoidgetKit

/// A window's end, on a headless window (a message-only one: nothing is shown): the close handler runs once, the app
/// lets go of the window, and a closed window ignores every call.
@Suite struct WindowLifetimeTests {
    @Test func aClosedWindowIsLetGoAndIgnoresCalls() throws {
        try host.with { app, _ in
            let before = app.windows.count
            var closes = 0
            weak var gone: Window?
            try {
                let window = try Window(
                    headless: app, width: 400, height: 300, bundle: testBundle.text, root: "page")
                gone = window
                window.onClose { closes += 1 }
                window.update(["text": "salt"])
                #expect(window.state["text"] == "salt")
                #expect(
                    window.textWidth("ab", family: "Inter", size: 20) == app.textWidth("ab", family: "Inter", size: 20))
                #expect(app.windows.count == before + 1)
                #expect(app.textWidth("a", family: "Inter", size: 9) > 0, "measured: 0 is a closed window's")
                window.close()
                #expect(closes == 1 && !window.isOpen && app.windows.count == before)
                // (every call after the end does nothing)
                window.update(["text": "x"])
                window.close()
                #expect(
                    window.state == .object([:]) && window.size == nil
                        && window.textWidth("a", family: "Inter", size: 9) == 0)
                #expect(closes == 1)
            }()
            #expect(gone == nil, "nothing keeps a closed window")
        }
    }
}
