#if os(Linux)
    import Foundation
    import Glibc
    import OoidgetKit
    import Testing

    @testable import OoidgetDrawnUI

    private let environment = ProcessInfo.processInfo.environment
    /// Where the host writes each frame it paints (host/patches/08-draw-list-glass).
    private let dump = environment["OOIDGET_UI_FRAME_DUMP"]

    /// Turns of a main queue that always has work, each a change of state that takes longer than a frame.
    @MainActor private final class Stream {
        private(set) var turns = 0
        /// Shows another state: what the window's content does when an app's state changes.
        var change: ((Text) -> Void)?
        /// The most turns in a row with no frame painted, from the first painted one on; nil with none painted.
        private(set) var longest: Int?
        private var unpainted = 0
        private let path: String
        private let work: Int32
        private weak var application: Application?

        init(path: String, work: Int32, application: Application) {
            self.path = path
            self.work = work
            self.application = application
        }

        func turn() {
            if FileManager.default.fileExists(atPath: path) {
                try? FileManager.default.removeItem(atPath: path)
                unpainted = 0
                longest = longest ?? 0
            } else if longest != nil {
                unpainted += 1
                longest = max(longest ?? 0, unpainted)
            }
            turns += 1
            change?(Text("\(turns)"))
            Thread.sleep(forTimeInterval: 0.02)
            guard turns == 40 else { return }
            // (the work is done: the thread that serves it waits from now on)
            var left: UInt8 = 0
            _ = read(work, &left, 1)
            application?.quit()
        }
    }

    /// Run by test.sh under a headless compositor: a window on screen, painted by the host's loop.
    @MainActor @Suite(.enabled(if: dump != nil && environment["WAYLAND_DISPLAY"] != nil)) struct LiveWindowTests {
        @Test func aMainQueueThatAlwaysHasWorkLeavesTheWindowPainted() throws {
            let path = try #require(dump)
            // (a frame left by an earlier window is not one of this one's)
            try? FileManager.default.removeItem(atPath: path)
            let application = try Driven<Text>.application()
            // (a pipe with a byte in it is readable until that is read: work that is always waiting)
            var ends: [Int32] = [0, 0]
            var byte: UInt8 = 1
            try #require(pipe(&ends) == 0 && write(ends[1], &byte, 1) == 1)
            let work = ends[0]
            let stream = Stream(path: path, work: work, application: application)
            let scene = try SceneWindow(
                application, title: "stream", view: Text("0"), size: CGSize(width: 100, height: 100))
            let content = try #require(scene.appKitWindow.contentView as? NSHostingView<Text>)
            stream.change = { content.rootView = $0 }
            Thread.detachNewThread {
                MainQueue.wait(on: work, for: application) { MainActor.assumeIsolated { stream.turn() } }
            }
            let end = try application.startTimer(ms: 10_000) { application.quit() }
            application.run()
            withExtendedLifetime(end) {}
            scene.window.close()
            #expect(stream.turns == 40)
            #expect(try #require(stream.longest) <= 2)
        }
    }
#endif
