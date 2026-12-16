import Foundation
import OoidgetKit
import Synchronization

/// The host's loop holds the main thread and does not run the main queue, which a view's tasks come on (`.task`, a
/// button's `Task`). This waits for the queue's own wakeup beside the loop and has the loop serve it, so an idle window
/// costs nothing.
enum MainQueue {
    #if os(Linux)
        private typealias Handle = @convention(c) () -> Int32

        /// The apps a thread is serving the queue for.
        private static let served = Mutex<Set<ObjectIdentifier>>([])

        /// Serves the main queue while `application` has a window; asked again after its last one closed, it starts
        /// anew. The app needs a window already.
        @MainActor static func serve(through application: Application) throws {
            let app = ObjectIdentifier(application)
            guard !served.withLock({ $0.contains(app) }) else { return }
            // (what CFRunLoop itself waits on; libdispatch exports it for run loops)
            guard let symbol = dlsym(dlopen(nil, RTLD_NOW), "_dispatch_get_main_queue_handle_4CF") else {
                throw OoidgetError(description: "this system's libdispatch does not say when its main queue has work")
            }
            guard application.post({}) else {
                throw OoidgetError(description: "the main queue is served only once the app has a window")
            }
            _ = served.withLock { $0.insert(app) }
            let descriptor = unsafeBitCast(symbol, to: Handle.self)()
            Thread.detachNewThread {
                wait(on: descriptor, for: application) { _ = RunLoop.main.run(mode: .default, before: Date()) }
            }
        }

        /// A `turn` of the UI thread each time `descriptor` says there is work, until the app takes no more.
        static func wait(on descriptor: Int32, for application: Application, turn: @escaping @Sendable () -> Void) {
            defer { _ = served.withLock { $0.remove(ObjectIdentifier(application)) } }
            let done = DispatchSemaphore(value: 0)
            var waited = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
            while application.post({
                turn()
                done.signal()
            }) {
                done.wait()
                // (the host takes posted work before it paints: with work still queued, the next turn is posted a
                //  moment later, so that a frame that waits is painted first)
                usleep(1000)
                while poll(&waited, 1, -1) < 0 {
                    guard errno == EINTR else {
                        FileHandle.standardError.write(
                            Data("ooidget-swiftui: the main queue is no longer served\n".utf8))
                        return
                    }
                }
            }
        }
    #else
        /// (macOS's host runs on the main run loop, which serves the queue itself)
        @MainActor static func serve(through application: Application) throws {}
    #endif
}
