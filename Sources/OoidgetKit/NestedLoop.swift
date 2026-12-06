import COoidgetApp
import Foundation

extension Application {
    private typealias RunNested =
        @convention(c) (OpaquePointer?, @convention(c) (UnsafeMutableRawPointer?) -> Int32, UnsafeMutableRawPointer?) ->
        Int32
    private static let runNestedCall = hostSymbol("oo_app_run_nested", as: RunNested.self)

    /// Whether this host can run its loop from inside a call (host/patches/05).
    public var canRunNested: Bool { Self.runNestedCall != nil }

    /// Runs the host's loop, as a modal dialog does, until `done` says it is time (asked first and after each message the
    /// loop handles: an answer to a dialog, a timer, work posted). Returns false where the host cannot, or the app is
    /// quitting. The UI thread's: from another it would wait for messages that are not its to take (the host cannot tell
    /// which thread is the UI's; tests run the main actor elsewhere than on the main thread). Not from inside the loop's own
    /// handling of a draw.
    @discardableResult public func runNested(until done: @escaping () -> Bool) -> Bool {
        guard let call = Self.runNestedCall else { return false }
        final class Box {
            let done: () -> Bool
            init(_ done: @escaping () -> Bool) { self.done = done }
        }
        let box = Unmanaged.passRetained(Box(done))
        defer { box.release() }
        return call(
            handle, { Unmanaged<Box>.fromOpaque($0!).takeUnretainedValue().done() ? 1 : 0 }, box.toOpaque()) != 0
    }
}
