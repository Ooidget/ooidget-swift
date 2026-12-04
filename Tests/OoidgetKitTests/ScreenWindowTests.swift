import Foundation
import OoidgetKit
import Testing

/// The app loop on a headless window (nothing is shown).
@Suite struct ScreenWindowTests {
    enum Request: Hashable { case details }

    final class Delegate: ScreenWindowDelegate {
        var requests: [AnyHashable] = []
        var failures: [String] = []
        var instead: FakeScreen?
        var themed = 0
        var closed = 0

        func themes(of screenWindow: ScreenWindow) -> [String] {
            themed += 1
            return []
        }
        func screenWindow(_ screenWindow: ScreenWindow, perform request: AnyHashable, of origin: Screen) {
            requests.append(request)
        }
        func screenWindow(_ screenWindow: ScreenWindow, screenFor failure: Error) -> Screen? { instead }
        func screenWindow(_ screenWindow: ScreenWindow, met failure: Error) { failures.append("\(failure)") }
        func screenWindowClosed(_ screenWindow: ScreenWindow) { closed += 1 }
    }

    /// A headless window showing `screen`, closed when `body` is done.
    private func showing(
        _ screen: FakeScreen, _ body: (Application, ScreenWindow, Delegate) throws -> Void
    ) throws {
        try host.with { app, _ in
            let delegate = Delegate()
            let shown = try ScreenWindow(
                headless: app, showing: screen, width: 200, height: 100, bundle: testBundle.text, delegate: delegate)
            defer { shown.window.close() }
            try body(app, shown, delegate)
        }
    }

    @Test func onlyTheMembersThatChangedArePushed() throws {
        let screen = FakeScreen(text: "one")
        try showing(screen) { _, shown, delegate in
            #expect(delegate.themed == 1)
            #expect(screen.sizes.count == 1 && screen.sizes[0] == (200, 100))
            #expect(shown.window.state["text"] == "one" && screen.changes == [["count", "text"]])
            // (what the window holds of its own stays while the screen's member does not change)
            shown.window.update(["text": "typed"])
            screen.count = 2
            shown.push()
            #expect(shown.window.state["text"] == "typed" && shown.window.state["count"] == 2)
            #expect(screen.changes.last == ["count"])
            shown.push()
            #expect(screen.changes.count == 2, "nothing changed: nothing pushed")
        }
    }

    @Test func theWindowsTitleFollowsTheScreensOnPush() throws {
        let screen = FakeScreen(text: "one")
        try showing(screen) { _, shown, _ in
            #expect(shown.window.title == "page")
            screen.title = "page \u{2014} Edited"
            shown.push()
            #expect(shown.window.title == "page \u{2014} Edited")
        }
    }

    /// A patch the host refuses is refused whole, and not taken as the window's: sent again once it fits.
    @Test func aRefusedPushIsSentAgain() throws {
        let screen = FakeScreen("checked", text: "one")
        try showing(screen) { _, shown, _ in
            screen.text = "two"
            screen.count = -1
            shown.push()
            #expect(shown.window.state["text"] == "one")
            screen.count = 5
            shown.push()
            #expect(shown.window.state["text"] == "two" && shown.window.state["count"] == 5)
        }
    }

    @Test func workIsDoneInSlicesOnTheRunLoopThenPushed() throws {
        let screen = FakeScreen()
        try showing(screen) { app, shown, _ in
            screen.slices = 3
            shown.push()
            #expect(screen.worked == 0, "posted, not done in place")
            #expect(runLoop(app) { screen.worked == 3 })
            #expect(screen.worked == 3 && shown.window.state["count"] == 3)
        }
    }

    @Test func aCommandLaterReachesItsScreenWhileItShows() throws {
        let screen = FakeScreen()
        screen.answers["copy"] = [.later(seconds: 0.05, command: "ended", params: ["n": 1])]
        try showing(screen) { app, shown, _ in
            shown.command("copy", [:])
            #expect(runLoop(app) { screen.heard.count == 2 })
            #expect(screen.heard == ["copy {}", "ended {\"n\":1}"])
            // (another screen over it meanwhile: not told)
            shown.command("copy", [:])
            shown.open { FakeScreen("other") }
            let waited = ContinuousClock.now + .milliseconds(400)
            #expect(runLoop(app) { ContinuousClock.now >= waited })
            #expect(screen.heard.count == 3)
        }
    }

    @Test func screensOpenOverEachOtherAndBackRestoresTheState() throws {
        let first = FakeScreen(text: "first")
        first.answers["next"] = [.app(Request.details)]
        try showing(first) { app, shown, delegate in
            shown.command("next", [:])
            #expect(delegate.requests == [AnyHashable(Request.details)])
            shown.window.update(["extra": 7])
            let second = FakeScreen("other", text: "second")
            second.answers["close"] = [.back]
            shown.open { second }
            #expect(shown.screen === second && shown.stack.shown === second)
            #expect(shown.window.state["text"] == "second" && shown.window.state["extra"] == nil)
            shown.command("close", [:])
            #expect(shown.screen === first && shown.window.state["extra"] == 7)
            // (back from the bottom: the window goes, and the delegate hears it once)
            first.answers["close"] = [.back]
            shown.command("close", [:])
            let gone = runLoop(app) { !shown.window.isOpen }
            #expect(gone && delegate.closed == 1)
            // (a window gone takes no text: its screen is told)
            shown.perform([.copy("x")], of: first)
            #expect(first.heard.last == "clipboardFailed {}")
        }
    }

    @Test func aFailureIsSaidByTheScreenShowing() throws {
        let first = FakeScreen()
        try showing(first) { _, shown, _ in
            let second = FakeScreen("other")
            second.answers["close"] = [.failed("not stored")]
            shown.open { second }
            shown.command("close", [:])
            #expect(second.reported.isEmpty, "the screen showing is the one that failed: it says so itself")
            shown.perform([.failed("not stored")], of: first)
            #expect(second.reported == ["not stored"])
        }
    }

    @Test func aScreenThatCannotBeShownIsReplacedByTheDelegates() throws {
        let first = FakeScreen()
        try showing(first) { _, shown, delegate in
            struct Broken: Error {}
            shown.open { throw Broken() }
            #expect(delegate.failures.count == 1 && shown.screen === first, "no screen offered: the one shown stays")
            // (made, but its root is not in the bundle: not left on top of the screen the window still shows)
            shown.open { FakeScreen("missing") }
            #expect(delegate.failures.count == 2 && shown.screen === first && shown.stack.screens.count == 1)
            let message = FakeScreen("other", text: "why")
            delegate.instead = message
            shown.open { FakeScreen("missing") }
            #expect(delegate.failures.count == 3 && delegate.failures[2].contains("missing"))
            #expect(shown.screen === message && shown.window.state["text"] == "why")
        }
    }
}

@Suite struct ScreenStackTests {
    @Test func theScreenUnderIsReturnedToOnlyWhenWanted() {
        let first = FakeScreen("a")
        let second = FakeScreen("b")
        var stack = ScreenStack(first)
        let atBottom = stack.returnToScreenUnder { _ in true }
        #expect(!atBottom && !stack.back())
        stack.open(second, leaving: ["scroll": 4])
        #expect(stack.shown === first && stack.top === second)
        stack.showedTop()
        let unwanted = stack.returnToScreenUnder { $0 === second }
        #expect(!unwanted && stack.screens.count == 2)
        let returned = stack.returnToScreenUnder { $0 === first }
        #expect(returned && stack.top === first && stack.topSaved == ["scroll": 4])
        let third = FakeScreen("c")
        stack.replaceTop(with: third)
        #expect(stack.top === third && stack.topSaved == nil && stack.screens.count == 1)
    }
}
