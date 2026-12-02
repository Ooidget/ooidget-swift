import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

/// Timers and file dialogs, on the app's run loop with a headless window; no panel is ever shown.
@Suite struct AppAsyncTests {
    private func withWindow(_ body: (Application) throws -> Void) throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: testBundle.text, root: "page")
            defer { window.close() }
            try body(app)
        }
    }

    @Test func aOneShotTimerTicksOnceOnTheUIThread() throws {
        try withWindow { app in
            let loop = ObjectIdentifier(Thread.current)
            var ticks = 0
            var onLoop = false
            let timer = try app.startTimer(ms: 5) {
                ticks += 1
                onLoop = ObjectIdentifier(Thread.current) == loop
            }
            #expect(runLoop(app) { ticks > 0 })
            // (a few more turns: it must not tick again)
            runLoop(app, seconds: 0.1) { false }
            #expect(ticks == 1 && onLoop && !timer.isActive)
            timer.cancel()  // (harmless after it fired)
        }
    }

    @Test func aRepeatingTimerTicksUntilCancelled() throws {
        try withWindow { app in
            var ticks = 0
            let timer = try app.startTimer(ms: 5, repeats: true) { ticks += 1 }
            #expect(runLoop(app) { ticks >= 3 })
            #expect(timer.isActive)
            timer.cancel()
            let seen = ticks
            runLoop(app, seconds: 0.15) { false }
            #expect(ticks == seen && !timer.isActive)
            timer.cancel()
        }
    }

    @Test func aTimerMayCancelItselfFromItsHandler() throws {
        try withWindow { app in
            var ticks = 0
            nonisolated(unsafe) var timer: Application.Timer?
            timer = try app.startTimer(ms: 5, repeats: true) {
                ticks += 1
                timer?.cancel()
            }
            runLoop(app, seconds: 0.2) { false }
            #expect(ticks == 1)
        }
    }

    @Test func aTimerNeedsAPeriod() throws {
        try withWindow { app in
            #expect(throws: OoidgetError.self) { try app.startTimer(ms: 0) {} }
            #expect(throws: OoidgetError.self) { try app.startTimer(ms: -3) {} }
        }
    }

    @Test func aHandleOutlivesItsApp() throws {
        // (an app of its own: the shared one is never freed)
        var timer: Application.Timer?
        try host.alone {
            var app: Application? = try Application(name: "ooidget-swift-timer-lifetime")
            timer = try app?.startTimer(ms: 1000, repeats: true) { Issue.record("ticked after the app ended") }
            #expect(timer?.isActive == true)
            app = nil
        }
        timer?.cancel()  // (the app is gone: nothing to stop, nothing to crash)
        #expect(timer?.isActive == false)
    }

    @Test func aDialogIsAnsweredByTheResponderLaterAndOnce() throws {
        try withWindow { app in
            var asked: [FileDialogRequest] = []
            app.setFileDialogResponder {
                asked.append($0)
                return .chosen(paths: ["/tmp/a.json"], filter: 1)
            }
            defer { app.setFileDialogResponder(nil) }
            let request = FileDialogRequest(
                kind: .save, title: "Save", name: "a.json", filters: [.init(name: "JSON", patterns: ["*.json"])])
            var answers: [FileDialogAnswer] = []
            try app.fileDialog(request) { answers.append($0) }
            #expect(answers.isEmpty)  // (never from inside the call)
            #expect(runLoop(app) { !answers.isEmpty })
            #expect(answers == [.chosen(paths: ["/tmp/a.json"], filter: 1)])
            #expect(asked == [request])
        }
    }

    @Test func aDialogTheResponderCancelsOrHasNoneIsCancelledOrUnavailable() throws {
        try withWindow { app in
            var answers: [FileDialogAnswer] = []
            try app.fileDialog(.init(kind: .open)) { answers.append($0) }  // (headless, no responder)
            #expect(runLoop(app) { answers.count == 1 })
            guard case .unavailable = answers[0] else {
                Issue.record("not unavailable: \(answers[0])")
                return
            }
            app.setFileDialogResponder { _ in .cancelled() }
            defer { app.setFileDialogResponder(nil) }
            try app.fileDialog(.init(kind: .folder, multiple: false)) { answers.append($0) }
            #expect(runLoop(app) { answers.count == 2 })
            #expect(answers[1] == .cancelled())
        }
    }

    @Test func aBadDialogRequestIsRefusedAtOnce() throws {
        try host.with { app, _ in
            #expect(throws: OoidgetError.self) { try app.fileDialog(.init(kind: .open)) { _ in } }
        }
    }

    @Test func theAnswerAndRequestRoundTripThroughTheirJSON() {
        let request = FileDialogRequest(
            kind: .open, title: "t", directory: "/d", filters: [.init(name: "n", patterns: ["*.x"])], multiple: true)
        #expect(FileDialogRequest(json: request.json) == request)
        for answer: FileDialogAnswer in [
            .chosen(paths: ["/a", "/b"], filter: 0), .chosen(paths: []), .cancelled(reason: "busy"),
            .unavailable(reason: "headless"),
        ] {
            #expect(FileDialogAnswer(json: answer.json) == answer)
        }
        #expect(FileDialogAnswer(json: nil) == .cancelled())
        #expect(FileDialogAnswer(json: ["status": "weird"]) == .unavailable())
    }
}
