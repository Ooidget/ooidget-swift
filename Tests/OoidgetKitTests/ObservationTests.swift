import Observation
import OoidgetKit
import Testing

@Observable final class Note {
    var text = "one"
}

/// A screen whose state reads `@Observable` values: its own and a model's.
@Observable final class ModelScreen: Screen {
    @ObservationIgnored let root = "page"
    @ObservationIgnored let title = "page"
    var count = 0
    var other = 100
    let note = Note()
    /// Which of `count` and `other` the state reads: a switch Observation does not see.
    @ObservationIgnored var showsOther = false
    /// The members each push changed.
    @ObservationIgnored private(set) var pushes: [[String]] = []
    @ObservationIgnored var slices = 0

    var state: JSON {
        ["text": .string(note.text), "count": .number(Double(showsOther ? other : count))]
    }
    func handle(_ command: String, _ params: JSON) -> [ScreenAction] {
        if command == "count" { count += 1 }
        return []
    }
    var hasWork: Bool { slices > 0 }
    func work(for budget: Duration) { slices -= 1 }
    func keepsSelection(across changed: [String: JSON]) -> Bool {
        pushes.append(changed.keys.sorted())
        return true
    }
}

/// Changes to `@Observable` values pushed by the app loop, on a headless window.
@Suite struct ObservationTests {
    private func showing(_ screen: ModelScreen, _ body: (Application, ScreenWindow) throws -> Void) throws {
        try host.with { app, _ in
            let shown = try ScreenWindow(
                headless: app, showing: screen, width: 200, height: 100, bundle: testBundle.text)
            defer { shown.window.close() }
            try body(app, shown)
        }
    }

    /// The run loop for `time`.
    private func wait(_ app: Application, _ time: Duration = .milliseconds(100)) {
        let end = ContinuousClock.now + time
        runLoop(app) { ContinuousClock.now >= end }
    }

    @Test func aChangeOutsideACommandIsPushedOnTheRunLoop() throws {
        let screen = ModelScreen()
        try showing(screen) { app, shown in
            screen.count = 5
            #expect(shown.window.state["count"] == 0, "posted, not done in place")
            #expect(runLoop(app) { shown.window.state["count"] == 5 })
            #expect(screen.pushes == [["count", "text"], ["count"]])
        }
    }

    @Test func changesBeforeThePushGoWithIt() throws {
        let screen = ModelScreen()
        try showing(screen) { app, shown in
            screen.count = 1
            screen.note.text = "two"
            screen.count = 2
            wait(app)
            #expect(shown.window.state["count"] == 2 && shown.window.state["text"] == "two")
            #expect(screen.pushes.dropFirst() == [["count", "text"]])
        }
    }

    @Test func aStreamOfChangesIsPushedAtMostOnceAFrame() throws {
        let screen = ModelScreen()
        try showing(screen) { app, shown in
            // (a change on every turn of the run loop)
            let start = ContinuousClock.now
            let end = start + .milliseconds(320)
            nonisolated(unsafe) var change: () -> Void = {}
            change = {
                screen.count += 1
                if ContinuousClock.now < end { app.post { change() } }
            }
            change()
            runLoop(app) { ContinuousClock.now >= end && shown.window.state["count"]?.number == Double(screen.count) }
            let frames = Int((ContinuousClock.now - start) / ScreenWindow.frame)
            #expect(shown.window.state["count"]?.number == Double(screen.count))
            #expect(screen.count > 100, "the changes outran the frames")
            #expect(screen.pushes.count >= 3 && screen.pushes.count <= frames + 2)
        }
    }

    @Test func aCommandsChangeIsPushedAtOnceAndOnlyOnce() throws {
        let screen = ModelScreen()
        try showing(screen) { app, shown in
            shown.command("count", [:])
            #expect(shown.window.state["count"] == 1)
            wait(app)
            #expect(screen.pushes.dropFirst() == [["count"]])
        }
    }

    @Test func whatTheStateReadsNowIsWatched() throws {
        let screen = ModelScreen()
        try showing(screen) { app, shown in
            screen.showsOther = true
            shown.push()
            #expect(shown.window.state["count"] == 100)
            screen.other = 101
            #expect(runLoop(app) { shown.window.state["count"] == 101 })
        }
    }

    @Test func onlyTheScreenShowingIsWatched() throws {
        let first = ModelScreen()
        try showing(first) { app, shown in
            let second = FakeScreen("other", text: "second")
            shown.open { second }
            first.note.text = "behind"
            wait(app)
            #expect(shown.window.state["text"] == "second" && second.changes.count == 1)
            shown.perform([.back], of: second)
            #expect(shown.window.state["text"] == "behind")
            first.note.text = "again"
            #expect(runLoop(app) { shown.window.state["text"] == "again" })
        }
    }

    @Test func aChangeThatBringsWorkStartsIt() throws {
        let screen = ModelScreen()
        try showing(screen) { app, shown in
            screen.slices = 2
            screen.count = 1
            #expect(runLoop(app) { screen.slices == 0 && shown.window.state["count"] == 1 })
            screen.count = 2
            #expect(runLoop(app) { shown.window.state["count"] == 2 }, "watched again once the work is done")
        }
    }

    @Test func aChangeAfterTheWindowClosedPushesNothing() throws {
        let screen = ModelScreen()
        try showing(screen) { app, shown in
            // (another window: the loop needs one)
            let other = try Window(headless: app, width: 10, height: 10, bundle: testBundle.text, root: "other")
            defer { other.close() }
            screen.count = 1
            shown.window.close()
            wait(app)
            #expect(screen.pushes.count == 1)
        }
    }
}
