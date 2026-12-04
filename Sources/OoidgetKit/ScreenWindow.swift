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
    /// Someone other than the app asks for the window to go (its close button, the compositor, a quit, back from its
    /// bottom screen), its root's edit committed first: true lets it. False keeps it - the delegate has its screen ask
    /// the person, say - and the app closes it with `window.close()` once it may.
    func screenWindowShouldClose(_ screenWindow: ScreenWindow) -> Bool
    /// The window went (closed, or back from its bottom screen): the app lets go of the `ScreenWindow`.
    func screenWindowClosed(_ screenWindow: ScreenWindow)
}

extension ScreenWindowDelegate {
    public func themes(of screenWindow: ScreenWindow) -> [String] { [] }
    public func screenWindow(_ screenWindow: ScreenWindow, perform request: AnyHashable, of origin: Screen) {}
    public func screenWindow(_ screenWindow: ScreenWindow, screenFor failure: Error) -> Screen? { nil }
    public func screenWindow(_ screenWindow: ScreenWindow, met failure: Error) { print(failure) }
    public func screenWindowShouldClose(_ screenWindow: ScreenWindow) -> Bool { true }
    public func screenWindowClosed(_ screenWindow: ScreenWindow) {}
}

/// The app loop of a window that shows screens in turn: the screen showing hears the window's commands, writes and
/// sizes, the members of its state that changed are pushed to the window, and the work it has left is done in slices on
/// the run loop. Used on the UI thread.
///
/// A screen need not be told to push what is `@Observable`: when anything its `state` read changes, the window pushes
/// it on the run loop, at most once a frame. (Such values are changed on the UI thread.)
///
/// The app keeps it while the window is open, and one a process: it takes the app's environment handler
/// (`Application.onEnvironment`).
public final class ScreenWindow {
    public let window: Window
    public var stack: ScreenStack
    private let app: Application
    private weak var delegate: ScreenWindowDelegate?
    /// The state last pushed to the window (so only what changed is pushed).
    private(set) var pushed: [String: JSON] = [:]
    /// A slice of its screen's work is posted to the run loop.
    private var working = false
    /// When its screen's work state was last pushed.
    private var workPushed: ContinuousClock.Instant?
    /// What its screen's state read, for a change of it.
    private let watch = StateWatch()
    /// The pushes so far, and when the last was.
    private var pushes = 0
    private var lastPush = ContinuousClock.now

    /// The screen on top: the one the window shows, or is about to.
    public var screen: Screen { stack.top }

    /// A slice of a screen's work: well inside a frame at 60 Hz, with the frame's own drawing.
    public static let workSlice: Duration = .milliseconds(3)
    /// A frame at 60 Hz: how often, at most, an observed change is pushed.
    public static let frame: Duration = .milliseconds(16)
    /// How often, at most, the state a screen's work changes is pushed while it goes on.
    public static let workPushInterval = frame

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
        window.onCloseRequest { [weak self] in self?.mayClose() ?? true }
        window.onClose { [weak self] in
            guard let self else { return }
            delegate?.screenWindowClosed(self)
        }
        app.onEnvironment { [weak self] _ in self?.applyThemes() }
        window.onAnyCommand { [weak self] method, params in self?.command(method, params) }
        window.onChange { [weak self] patch in self?.wrote(patch) }
        window.onResize { [weak self] width, height in self?.resized(width: Double(width), height: Double(height)) }
    }

    /// The delegate's say on a close asked of the window; kept, what the screen now shows is pushed.
    private func mayClose() -> Bool {
        let may = delegate?.screenWindowShouldClose(self) ?? true
        if !may { push() }
        return may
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
        pushes += 1
        lastPush = .now
        let reading = pushes
        let state = watch.read(
            { screen.state },
            changed: { [weak self] in
                // (told before the value changes, so pushed from the run loop, after it did)
                _ = self?.app.post { [weak self] in self?.pushChange(of: reading) }
            })
        update(with: state)
        // (a title that follows the screen's state - a mark for unsaved changes - is the window's title too)
        if window.title != screen.title { window.title = screen.title }
        postWork()
    }

    /// The push for a change of what push number `reading` read: not needed once another push was made, left to the
    /// screen's work while that goes on (its end pushes everything), and a frame after the last at the soonest.
    private func pushChange(of reading: Int) {
        guard reading == pushes, window.isOpen, !working else { return }
        let early = lastPush + Self.frame - .now
        guard early <= .zero else { return after(early) { $0.pushChange(of: reading) } }
        push()
    }

    /// The members of `state` that differ from what the window has, sent to it.
    private func update(with state: JSON) {
        guard case .object(let members) = state else { return }
        let changed = members.filter { pushed[$0.key] != $0.value }
        // (the screen's own value of every member kept, equal ones too: it compares with itself in no time, an equal
        // copy - the window's, after going back - member by member)
        pushed.merge(members.filter { changed[$0.key] == nil }) { $1 }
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
                // (the bottom screen's own: the window is asked to close, as by its close button, so an edit under way is
                // committed before the delegate judges whether it may)
                if stack.back() { navigate {} } else { window.requestClose() }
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
        after(.seconds(seconds)) { shown in
            guard shown.window.isOpen, shown.screen === origin else { return }
            shown.perform(origin.handle(command, params), of: origin)
        }
    }

    /// `work` on the UI thread after `delay`, while the app keeps this.
    private func after(_ delay: Duration, _ work: @escaping (ScreenWindow) -> Void) {
        DispatchQueue.global().asyncAfter(deadline: .now() + delay / .seconds(1)) { [weak self] in
            _ = self?.app.post { [weak self] in
                if let self { work(self) }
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
