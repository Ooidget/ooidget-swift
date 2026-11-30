import Foundation
import OoidgetKit
import Testing

/// Calls onto the UI thread: a serial queue stands in for it, or the app's own run loop.
@Suite struct UIThreadTests {
    struct Refused: Error, Equatable {}

    /// A UI thread under the test's control: posted work is kept until `runAll`.
    final class PostedWork: @unchecked Sendable {
        private let lock = NSLock()
        private var work: [@Sendable () -> Void] = []

        var keep: UIThread.Post {
            { [self] item in
                lock.withLock { work.append(item) }
                return true
            }
        }
        var count: Int { lock.withLock { work.count } }

        /// Runs what was posted; how much.
        func runAll() -> Int {
            let now = lock.withLock { () -> [@Sendable () -> Void] in
                defer { work = [] }
                return work
            }
            for item in now { item() }
            return now.count
        }
    }

    private func onQueue() -> UIThread {
        let queue = DispatchQueue(label: "ooidget.tests.ui")
        return UIThread {
            queue.async(execute: $0)
            return true
        }
    }

    @Test func aCallGivesItsResultOrItsError() throws {
        let ui = onQueue()
        #expect(try ui.run { 6 * 7 } == 42)
        #expect(throws: Refused.self) { try ui.run { () -> Int in throw Refused() } }
    }

    @Test func aCallNotTakenInTimeNeverRuns() {
        let late = PostedWork()
        let ui = UIThread(timeout: 0.2, post: late.keep)
        var ran = false
        #expect(throws: UIThread.Failure.timedOut(seconds: 0)) { try ui.run { ran = true } }
        #expect(late.runAll() == 1 && !ran)
    }

    @Test func withNoUIThreadACallIsRefusedAtOnce() throws {
        let none = UIThread(post: { _ in false })
        #expect(throws: UIThread.Failure.notRunning) { try none.run {} }
        let ui = onQueue()
        try ui.run {}
        ui.shutDown()
        #expect(throws: UIThread.Failure.notRunning) { try ui.run {} }
    }

    @Test func shuttingDownFailsACallStillWaitingAndItNeverRuns() async throws {
        let queued = PostedWork()
        let ui = UIThread(timeout: 30, post: queued.keep)
        let ran = NSLock()
        nonisolated(unsafe) var did = false
        let caller = Task.detached { Result { try ui.run { ran.withLock { did = true } } } }
        while queued.count == 0 { try await Task.sleep(for: .milliseconds(5)) }
        ui.shutDown()  // (the run loop ended)
        let outcome = await caller.value
        #expect(throws: UIThread.Failure.notRunning) { try outcome.get() }
        #expect(queued.runAll() == 1)  // (the UI thread runs it after all: it does nothing)
        #expect(ran.withLock { !did })
    }

    @Test func aCallFromAnotherThreadRunsOnTheAppsRunLoop() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: testBundle.text, root: "page")
            defer { window.close() }
            let ui = UIThread(app)
            let loop = ObjectIdentifier(Thread.current)
            let done = DispatchSemaphore(value: 0)
            nonisolated(unsafe) var onLoop = false
            DispatchQueue.global().async {
                onLoop = (try? ui.run { ObjectIdentifier(Thread.current) == loop }) ?? false
                done.signal()
            }
            var ended = false
            #expect(
                runLoop(app) {
                    if !ended { ended = done.wait(timeout: .now()) == .success }
                    return ended
                })
            #expect(onLoop)
        }
    }
}
