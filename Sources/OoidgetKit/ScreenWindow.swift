import Foundation

/// What an app adds to its `ScreenWindow`. Every call is on the UI thread.
public protocol ScreenWindowDelegate: AnyObject {
    /// The bundle's themes for the app's environment now (dark or light): asked as the window opens and each time the
    /// environment changes.
    func themes(of screenWindow: ScreenWindow) -> [String]
    /// A screen of the window's asked for `request` (`ScreenAction.app`).
    func screenWindow(_ screenWindow: ScreenWindow, perform request: AnyHashable, of origin: Screen)
    /// The screen to show in place of one that could not be made or shown (it says why); nil: none.
    func screenWindow(_ screenWindow: ScreenWindow, screenFor failure: Error) -> Screen?
    /// A failure the window met, to be logged.
    func screenWindow(_ screenWindow: ScreenWindow, met failure: Error)
    /// The window went (closed, or back from its bottom screen): the app lets go of the `ScreenWindow`.
    func screenWindowClosed(_ screenWindow: ScreenWindow)
}

extension ScreenWindowDelegate {
    public func themes(of screenWindow: ScreenWindow) -> [String] { [] }
    public func screenWindow(_ screenWindow: ScreenWindow, perform request: AnyHashable, of origin: Screen) {}
    public func screenWindow(_ screenWindow: ScreenWindow, screenFor failure: Error) -> Screen? { nil }
    public func screenWindow(_ screenWindow: ScreenWindow, met failure: Error) { print(failure) }
    public func screenWindowClosed(_ screenWindow: ScreenWindow) {}
}

/// The app loop of a window that shows screens in turn: the screen showing hears the window's commands, writes and
/// sizes, the members of its state that changed are pushed to the window, and the work it has left is done in slices on
/// the run loop. Used on the UI thread.
///
/// The app keeps it while the window is open, and one a process: it takes the app's environment handler
/// (`Application.onEnvironment`).
public final class ScreenWindow {
    public let window: Window
    public var stack: ScreenStack
    private let app: Application
    private weak var delegate: ScreenWindowDelegate?
    /// The state last pushed to the window (so only what changed is pushed).
    private var pushed: [String: JSON] = [:]
    /// A slice of its screen's work is posted to the run loop.
    private var working = false
    /// When its screen's work state was last pushed.
    private var workPushed: ContinuousClock.Instant?

    /// The screen on top: the one the window shows, or is about to.
    public var screen: Screen { stack.top }

    /// A slice of a screen's work: well inside a frame at 60 Hz, with the frame's own drawing.
    public static let workSlice: Duration = .milliseconds(3)
    /// How often, at most, the state a screen's work changes is pushed while it goes on: a frame at 60 Hz.
    public static let workPushInterval: Duration = .milliseconds(16)

    /// A window on screen showing `screen`, at `width` x `height` design units, its roots from `bundle`.
    public convenience init(
        _ app: Application, showing screen: Screen, width: Int, height: Int, bundle: String,
        delegate: ScreenWindowDelegate? = nil
    ) throws {
        let window = try Window(
            app, title: screen.title, width: width, height: height, bundle: bundle, root: screen.root)
        self.init(app, screen, window, delegate)
    }

    /// The same, never shown (tests, headless hosts).
    public convenience init(
        headless app: Application, showing screen: Screen, width: Int, height: Int, bundle: String,
        delegate: ScreenWindowDelegate? = nil
    ) throws {
        let window = try Window(headless: app, width: width, height: height, bundle: bundle, root: screen.root)
        self.init(app, screen, window, delegate)
    }

    private init(_ app: Application, _ screen: Screen, _ window: Window, _ delegate: ScreenWindowDelegate?) {
        self.app = app
        self.window = window
        self.delegate = delegate
        stack = ScreenStack(screen)
        applyThemes()
        listen()
        if let now = window.size { screen.resized(width: Double(now.width), height: Double(now.height)) }
        push()
    }

    /// The window's and the app's handlers. (Weak: the app lets go of this when its window closes.)
    private func listen() {
        window.onRoot { [weak self] _ in self?.stack.showedTop() }
        window.onClose { [weak self] in
            guard let self else { return }
            delegate?.screenWindowClosed(self)
        }
        app.onEnvironment { [weak self] _ in self?.applyThemes() }
        window.onAnyCommand { [weak self] method, params in self?.command(method, params) }
        window.onChange { [weak self] patch in self?.wrote(patch) }
        window.onResize { [weak self] width, height in self?.resized(width: Double(width), height: Double(height)) }
    }

    private func applyThemes() { window.themes(delegate?.themes(of: self) ?? []) }

    /// A command the window's root sent, done by the screen showing (tests send them to a headless window).
    public func command(_ method: String, _ params: JSON) {
        let screen = stack.shown
        perform(screen.handle(method, params), of: screen)
    }

    /// What the window's root wrote, told to the screen showing. The window's state is that screen's only while it is
    /// the top: a screen being left has the next one's state waiting there.
    private func wrote(_ patch: JSON) {
        let writer = stack.shown
        writer.wrote(patch)
        if writer === screen, case .object(let members) = patch { pushed.merge(members) { $1 } }
        push()
    }

    /// The window's new size (once a frame, before the frame that shows it), told to the screen showing.
    private func resized(width: Double, height: Double) {
        screen.resized(width: width, height: height)
        push()
    }

    /// The screen's state members that differ from what its window has; then its work left, if any, posted.
    public func push() {
        update(with: screen.state)
        postWork()
    }

    /// The members of `state` that differ from what the window has, sent to it.
    private func update(with state: JSON) {
        guard case .object(let members) = state else { return }
        let changed = members.filter { pushed[$0.key] != $0.value }
        guard !changed.isEmpty else { return }
        if !screen.keepsSelection(across: changed) { window.select(nil) }
        // (a refused patch is not the window's: sent again with the next push)
        if window.update(.object(changed)) { pushed.merge(changed) { $1 } }
    }

    /// A slice of the showing screen's work on the run loop, its state pushed after it (and the next slice posted,
    /// until none is left): the run loop's frames and input come between the slices.
    private func postWork() {
        guard !working, screen.hasWork else { return }
        working = true
        app.post { [weak self] in self?.work() }
    }

    /// A slice of the showing screen's work, then the next posted. Its whole state is pushed once the work is done;
    /// meanwhile only what the work changes (`workState`), at most once a frame - not the whole state after every
    /// slice.
    private func work() {
        working = false
        screen.work(for: Self.workSlice)
        guard screen.hasWork else {
            workPushed = nil
            return push()
        }
        let now = ContinuousClock.now
        if workPushed.map({ now - $0 >= Self.workPushInterval }) ?? true {
            workPushed = now
            update(with: screen.workState)
        }
        postWork()
    }

    /// What `origin`'s command asked for, done in the window.
    public func perform(_ actions: [ScreenAction], of origin: Screen) {
        for action in actions {
            switch action {
            case .back:
                // (the bottom screen's own: the window closes - the delegate lets go of this)
                if stack.back() { navigate {} } else { window.close() }
            case .copy(let text):
                // (the clipboard did not take it: the screen says so)
                if !window.copy(text) { perform(origin.handle("clipboardFailed", [:]), of: origin) }
            case .later(let seconds, let command, let params): later(seconds, command, params, to: origin)
            case .failed(let why):
                // (the screen showing is the origin: it says so itself)
                if origin !== screen { perform(screen.report(why), of: screen) }
            case .app(let request): delegate?.screenWindow(self, perform: request, of: origin)
            }
        }
        push()
    }

    /// `command` to `screen` after `seconds`, on the UI thread, if it still shows then.
    private func later(_ seconds: Double, _ command: String, _ params: JSON, to origin: Screen) {
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds) { [weak self] in
            _ = self?.app.post { [weak self] in
                guard let self, window.isOpen, screen === origin else { return }
                perform(origin.handle(command, params), of: origin)
            }
        }
    }

    /// The screen `make` gives, opened over the one showing, which keeps its window's state to come back to.
    public func open(_ make: () throws -> Screen) {
        navigate {
            let next = try make()
            stack.open(next, leaving: window.state)
        }
    }

    /// The stack changed by `change`, then its top shown in the window - as it was left, when it was. A screen that
    /// cannot be made or shown is replaced by the delegate's for the failure; with none to show, the stack stays as it
    /// was, with the screen the window shows on top.
    public func navigate(_ change: () throws -> Void) {
        let before = stack
        do {
            try change()
            try showTop()
        } catch {
            delegate?.screenWindow(self, met: error)
            if let instead = delegate?.screenWindow(self, screenFor: error) {
                stack.open(instead, leaving: window.state)
                do { return try showTop() } catch { delegate?.screenWindow(self, met: error) }
            }
            stack = before
        }
    }

    /// The stack's top in the window: its root with the state it was left with (or its own), its title, its size, then
    /// what its screen holds now pushed over that.
    private func showTop() throws {
        let top = screen
        let saved = stack.topSaved
        try window.show(root: top.root, state: saved)
        window.title = top.title
        if case .object(let members)? = saved { pushed = members } else { pushed = [:] }
        if let now = window.size { top.resized(width: Double(now.width), height: Double(now.height)) }
        push()
    }
}
