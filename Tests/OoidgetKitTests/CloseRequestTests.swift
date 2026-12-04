import Foundation
import OoidgetKit
import Testing

/// A close asked from outside the app - the window's own request, a quit, a screen's back from the bottom - and the say
/// the app has in it. Headless windows: nothing is shown.
@Suite struct CloseRequestTests {
    /// What a window or a delegate answers, and what it heard.
    final class Say: ScreenWindowDelegate {
        var may = false
        var asked = 0
        var closed = 0
        var whenAsked: ((ScreenWindow) -> Void)?

        func screenWindowShouldClose(_ screenWindow: ScreenWindow) -> Bool {
            asked += 1
            whenAsked?(screenWindow)
            return may
        }
        func screenWindowClosed(_ screenWindow: ScreenWindow) { closed += 1 }
    }

    /// A bare window's say and what it heard.
    private final class Heard {
        var may = false
        var asked = 0
        var closed = 0

        func say() -> Bool {
            asked += 1
            return may
        }
    }

    private func window(_ app: Application) throws -> Window {
        try Window(headless: app, width: 200, height: 100, bundle: testBundle.text, root: "page")
    }

    private func showing(_ screen: FakeScreen, _ body: (Application, ScreenWindow, Say) throws -> Void) throws {
        try host.with { app, _ in
            let say = Say()
            let shown = try ScreenWindow(
                headless: app, showing: screen, width: 200, height: 100, bundle: testBundle.text, delegate: say)
            defer { shown.window.close() }
            try body(app, shown, say)
        }
    }

    @Test func withNoSayARequestCloses() throws {
        try host.with { app, _ in
            let shown = try window(app)
            #expect(shown.requestClose() && shown.isOpen, "answered from the run loop, not from inside the call")
            #expect(runLoop(app) { !shown.isOpen })
            #expect(!shown.requestClose())
        }
    }

    @Test func aSayKeepsTheWindowUntilItLetsGo() throws {
        try host.with { app, _ in
            let shown = try window(app)
            let heard = Heard()
            shown.onClose { heard.closed += 1 }
            shown.onCloseRequest(heard.say)
            shown.requestClose()
            #expect(runLoop(app) { heard.asked == 1 })
            #expect(shown.isOpen && heard.closed == 0)
            heard.may = true
            shown.requestClose()
            #expect(runLoop(app) { !shown.isOpen })
            #expect(heard.asked == 2 && heard.closed == 1)
        }
    }

    @Test func theAppsOwnCloseAndASayTakenBackAskNoOne() throws {
        try host.with { app, _ in
            let heard = Heard()
            let first = try window(app)
            first.onCloseRequest(heard.say)
            first.close()
            #expect(!first.isOpen && heard.asked == 0)
            let second = try window(app)
            second.onCloseRequest { false }
            second.onCloseRequest(nil)
            second.requestClose()
            #expect(runLoop(app) { !second.isOpen })
        }
    }

    @Test func theDelegateKeepsAScreenWindowAndWhatItsScreenThenShowsIsPushed() throws {
        let screen = FakeScreen(text: "work")
        try showing(screen) { app, shown, say in
            say.whenAsked = { _ in screen.text = "Save changes?" }
            shown.window.requestClose()
            #expect(runLoop(app) { say.asked == 1 })
            #expect(shown.window.isOpen && say.closed == 0 && shown.window.state["text"] == "Save changes?")
            say.may = true
            shown.window.requestClose()
            #expect(runLoop(app) { say.closed == 1 })
            #expect(!shown.window.isOpen && say.asked == 2)
        }
    }

    @Test func backFromTheBottomScreenAsksToo() throws {
        let screen = FakeScreen()
        screen.answers["done"] = [.back]
        try showing(screen) { app, shown, say in
            shown.command("done", [:])
            #expect(say.asked == 0, "asked from the run loop, an edit under way committed first")
            let asked = runLoop(app) { say.asked == 1 }
            #expect(asked && shown.window.isOpen)
            say.may = true
            shown.command("done", [:])
            let closed = runLoop(app) { !shown.window.isOpen }
            #expect(closed && say.asked == 2 && say.closed == 1)
        }
    }

    @Test func aQuitClosesEveryWindowOrNone() throws {
        try host.with { app, _ in
            let (first, second) = (try window(app), try window(app))
            defer {
                first.close()
                second.close()
            }
            let heard = Heard()
            first.onCloseRequest { true }
            second.onCloseRequest(heard.say)
            let asked = app.requestQuit()
            #expect(asked && heard.asked == 0, "asked from the run loop, not from inside the call")
            #expect(runLoop(app) { heard.asked == 1 })
            #expect(first.isOpen && second.isOpen)
            heard.may = true
            #expect(app.requestQuit())
            #expect(runLoop(app) { !first.isOpen && !second.isOpen })
        }
    }
}
