import Foundation
public import OoidgetKit

/// A view in a window: each command its controls send is given to the view, and when its state changes the window's
/// bundle is replaced, focus and edits going on (`Window.replaceBundle`: a host with this package's patches).
@MainActor public final class LiveWindow<Root: View> {
    public let window: Window
    public let view: ViewHost<Root>
    private let application: Application
    private var shown: String
    private var refreshAsked = false

    /// A window shown on screen. Its view's tasks run while `application` does.
    public convenience init(_ application: Application, title: String, view root: Root, size: CGSize) throws {
        try self.init(application, view: root, size: size) { bundle in
            try Window(
                application, title: title, width: Int(size.width), height: Int(size.height), bundle: bundle,
                root: SceneBundle.root)
        }
        // (after the window: with none the app takes no posted work)
        try MainQueue.serve(through: application)
    }

    /// A window never shown (tests): `refresh` it after waiting for the view (`ViewHost.settle`).
    public convenience init(headless application: Application, view root: Root, size: CGSize) throws {
        try self.init(application, view: root, size: size) { bundle in
            try Window(
                headless: application, width: Int(size.width), height: Int(size.height), bundle: bundle,
                root: SceneBundle.root)
        }
    }

    private init(
        _ application: Application, view root: Root, size: CGSize, open: (String) throws -> Window
    ) throws {
        guard Window.canReplaceBundle else {
            throw OoidgetError(description: "a live view needs a host built with ooidget-swift's host/patches")
        }
        self.application = application
        view = ViewHost(root, size: size, measure: HostTextMeasure(application))
        shown = view.bundle()
        window = try open(shown)
        view.stateChanged = { [weak self] in self?.askRefresh() }
        window.onAnyCommand { [weak self] method, params in
            // (the host calls on the thread that made the app: the main one)
            MainActor.assumeIsolated { self?.heard(method, params) }
        }
        // (what the first render left to be done: a change made before anyone listened)
        askRefresh()
    }

    /// The window brought up to the view as it is now.
    public func refresh() throws {
        refreshAsked = false
        guard !view.isDismissed else { return window.close() }
        let next = view.bundle()
        guard next != shown else { return }
        try window.replaceBundle(next)
        shown = next
    }

    private func heard(_ method: String, _ params: JSON) {
        guard view.send(method, params) else { return report("a command for nothing shown: \(method)") }
        if view.isDismissed { return window.close() }
        refreshNow()
    }

    /// A refresh once the loop is free; one for any number of changes made before it.
    private func askRefresh() {
        guard !refreshAsked else { return }
        refreshAsked = application.post { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.refreshAsked else { return }
                self.refreshNow()
            }
        }
    }

    private func refreshNow() {
        do { try refresh() } catch { report("\(error)") }
    }

    private func report(_ what: String) {
        FileHandle.standardError.write(Data("ooidget-swiftui: \(what)\n".utf8))
    }
}
