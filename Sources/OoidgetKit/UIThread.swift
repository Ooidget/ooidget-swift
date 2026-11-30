import Foundation

/// Calls from other threads (a server's) onto the app's UI thread: each is posted there, waited for, and its result (or
/// failure) handed back to the caller's thread. Never call `run` on the UI thread itself: it would wait for itself
/// until the time ran out.
public final class UIThread: @unchecked Sendable {
    /// Runs work on the UI thread, soon; false when it cannot.
    public typealias Post = (@escaping @Sendable () -> Void) -> Bool

    /// Why a call was not done.
    public enum Failure: Error, Equatable, CustomStringConvertible {
        /// There is no run loop to do it (no window, or `shutDown` was called).
        case notRunning
        /// The UI thread did not start it in time.
        case timedOut(seconds: Int)
        /// It ended without saying what it came to.
        case noResult

        public var description: String {
            switch self {
            case .notRunning: "the app is not running its windows: the call was not done"
            case .timedOut(let seconds): "the app did not take the call within \(seconds) s"
            case .noResult: "the call ended without a result"
            }
        }
    }

    private let post: Post
    private let timeout: TimeInterval
    private let lock = NSLock()
    private var waiting: [ObjectIdentifier: any Abandonable] = [:]
    private var closed = false

    /// - Parameters:
    ///   - timeout: how long a call waits for the UI thread to start it; one not started by then never runs.
    ///   - post: runs work on the UI thread (`Application.post`); false when it cannot.
    public init(timeout: TimeInterval = 30, post: @escaping Post) {
        self.post = post
        self.timeout = timeout
    }

    /// Calls onto `app`'s UI thread.
    public convenience init(_ app: Application, timeout: TimeInterval = 30) {
        self.init(timeout: timeout) { [app] work in app.post(work) }
    }

    /// `work` run on the UI thread, waited for: its result here, or its error; never run once abandoned.
    public func run<Value>(_ work: @escaping () throws -> Value) throws -> Value {
        let job = Job<Value>()
        guard
            lock.withLock({ () -> Bool in
                if !closed { waiting[ObjectIdentifier(job)] = job }
                return !closed
            })
        else { throw Failure.notRunning }
        defer { _ = lock.withLock { waiting.removeValue(forKey: ObjectIdentifier(job)) } }
        let posted = post {
            guard job.start() else { return }
            job.finish(Result { try work() })
        }
        guard posted else { throw Failure.notRunning }
        if job.done.wait(timeout: .now() + timeout) == .timedOut {
            if job.abandon(because: Failure.timedOut(seconds: Int(timeout))) { return try job.outcome.get() }
            job.done.wait()  // (started before the time ran out: it finishes)
        }
        return try job.outcome.get()
    }

    /// The UI thread stops: calls waiting for it fail now (they were never done), later ones at once. Call it when the
    /// run loop has ended, before stopping whatever calls `run`, so that stop does not wait for them.
    public func shutDown() {
        let jobs = lock.withLock { () -> [any Abandonable] in
            closed = true
            return Array(waiting.values)
        }
        for job in jobs { _ = job.abandon(because: Failure.notRunning) }
    }

    private protocol Abandonable: AnyObject {
        func abandon(because error: Error) -> Bool
    }

    /// One call between the threads: started at most once, never after it was abandoned.
    private final class Job<Value>: Abandonable, @unchecked Sendable {
        let done = DispatchSemaphore(value: 0)
        private let lock = NSLock()
        private var started = false
        private var result: Result<Value, Error>?

        /// What the call came to, once `done` was signalled.
        var outcome: Result<Value, Error> {
            lock.withLock { result ?? .failure(Failure.noResult) }
        }

        /// On the UI thread: true when the call may go ahead (it was not abandoned).
        func start() -> Bool {
            lock.withLock {
                guard result == nil, !started else { return false }
                started = true
                return true
            }
        }

        func finish(_ outcome: Result<Value, Error>) {
            lock.withLock { result = outcome }
            done.signal()
        }

        /// Fails the call with `error` unless the UI thread has started it: true when it did (it will never run).
        func abandon(because error: Error) -> Bool {
            let abandoned = lock.withLock { () -> Bool in
                guard !started, result == nil else { return false }
                result = .failure(error)
                return true
            }
            if abandoned { done.signal() }
            return abandoned
        }
    }
}
