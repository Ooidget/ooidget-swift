import COoidgetApp
import Foundation

extension Application {
    /// A timer the app runs: its handler is called on the UI thread, in the run loop. A handle is cheap to keep and safe
    /// to use after the app is gone (it then does nothing).
    public final class Timer: @unchecked Sendable {
        private let token: UInt
        private weak var app: Application?

        fileprivate init(token: UInt, app: Application) {
            self.token = token
            self.app = app
        }

        /// Whether it can still tick: a one-shot that fired, or a cancelled one, cannot.
        public var isActive: Bool { TimerRegistry.shared.isActive(token) }

        /// Stops it. From the UI thread its handler is never called after this returns; from another thread a tick already
        /// handed over may still run once. Harmless to repeat.
        public func cancel() {
            guard let id = TimerRegistry.shared.remove(token), let app else { return }
            _ = oo_app_timer_stop(app.handle, id)
        }
    }

    /// `handler` on the UI thread after `ms` milliseconds, and then every `ms` while `repeats`. Needs no window to be
    /// started (its ticks wait for one). The app frees what it holds when it ends; a timer still running then is stopped.
    /// Callable from any thread.
    /// - Throws: for a `ms` of 0 or too large, or when the host refuses it.
    public func startTimer(ms: Int, repeats: Bool = false, handler: @escaping () -> Void) throws -> Timer {
        guard ms > 0, let period = UInt32(exactly: ms) else {
            throw OoidgetError(description: "a timer needs 1 to \(UInt32.max) ms, not \(ms)")
        }
        let token = try TimerRegistry.shared.add(owner: self, repeats: repeats, handler: handler) { token in
            oo_app_timer_start(
                handle, period, repeats ? 1 : 0, { ctx in TimerRegistry.shared.fire(UInt(bitPattern: ctx)) },
                UnsafeMutableRawPointer(bitPattern: token))
        }
        return Timer(token: token, app: self)
    }
}

/// Every running timer of every app, by a token the host carries as its context: a tick finds its handler here - or finds
/// nothing, for a timer cancelled or ended with its app - so no pointer to a freed object is ever followed.
final class TimerRegistry: @unchecked Sendable {
    static let shared = TimerRegistry()

    private struct Entry {
        let owner: ObjectIdentifier
        let repeats: Bool
        let handler: () -> Void
        var id: UInt64 = 0
    }

    private let lock = NSLock()
    private var entries: [UInt: Entry] = [:]
    private var lastToken: UInt = 0

    /// Registers the handler, then `start(token)` asks the host for the timer (its id, or 0): both under the lock, so a
    /// tick from the UI thread waits until its entry is complete.
    func add(
        owner: Application, repeats: Bool, handler: @escaping () -> Void, start: (UInt) -> UInt64
    ) throws -> UInt {
        try lock.withLock {
            lastToken += 1
            let token = lastToken
            let id = start(token)
            guard id != 0 else { throw OoidgetError.last("a timer") }
            entries[token] = Entry(owner: ObjectIdentifier(owner), repeats: repeats, handler: handler, id: id)
            return token
        }
    }

    func isActive(_ token: UInt) -> Bool { lock.withLock { entries[token] != nil } }

    /// Forgets the timer; its host id, when it was still running.
    func remove(_ token: UInt) -> UInt64? { lock.withLock { entries.removeValue(forKey: token)?.id } }

    /// A tick, on the UI thread: a one-shot is forgotten before it runs, so the handler may start the next.
    func fire(_ token: UInt) {
        let handler = lock.withLock { () -> (() -> Void)? in
            guard let entry = entries[token] else { return nil }
            if !entry.repeats { entries[token] = nil }
            return entry.handler
        }
        handler?()
    }

    /// The app is freed (the host stopped its timers): what it had here goes too.
    func dropAll(of owner: Application) {
        let key = ObjectIdentifier(owner)
        lock.withLock { entries = entries.filter { $0.value.owner != key } }
    }
}
