import Foundation
import OoidgetAppKit
public import OoidgetKit

/// A SwiftUI view in a window: an `NSWindow` whose content is an `NSHostingView` of it, shown by a host window that is
/// one slot over all of it. The slot is filled with the window's draw list, its input goes to the window as AppKit's
/// events, and a change asks for another frame.
@MainActor public final class SceneWindow<Root: View> {
    public let window: OoidgetKit.Window
    public let view: ViewHost<Root>
    /// The window as AppKit has it.
    public let appKitWindow: NSWindow
    private let hosting: NSHostingView<Root>
    private var input = _InputTranslator()
    private let application: Application
    private var shown: [UInt8] = []
    /// The pictures the host window has had.
    private var givenPictures: Set<String> = []
    /// When the last frame was made.
    private var refreshed: ContinuousClock.Instant?
    private var title = ""
    /// For a window of its content's size (`windowResizability(.contentSize)`): the size last asked of the host, so that
    /// a compositor that keeps another one is not asked again each frame.
    private var contentSize: CGSize?
    /// The times the host was asked for another size.
    private(set) var resizesAsked = 0
    /// Those in a row with nothing moving and no input between them.
    private var resizesInARow = 0
    private var saidGrowing = false
    private var refreshAsked = false
    /// What whoever holds the window does once it is closed.
    var onClosed: (() -> Void)?
    /// A say in the window's closing when asked from outside: true lets it close, false keeps it (to ask the person first).
    public func onCloseRequest(_ handler: (() -> Bool)?) { window.onCloseRequest(handler) }
    /// The wait before a frame that asked for another of itself is shown again.
    private var pacing: Application.Timer?
    private static var frameMs: Int { 16 }
    private static var unseenMs: Int { 250 }
    /// A frame is being made; another was asked for meanwhile, for after an interval.
    private var refreshing = false
    private var waitsInterval = false
    /// What is told at each of the display's frames.
    private var ticks: [Int: @MainActor () -> Void] = [:]
    private var ticksMade = 0
    /// When the display was asked to say that it can show a frame, until it has.
    private var displayAsked: ContinuousClock.Instant?
    private var displayWatch: Application.Timer?
    /// Resizes in a row after which a content's size is taken to follow the window's own: a loop in the view.
    private static var resizeLimit: Int { 8 }
    private var tooltip: Application.Timer?
    private var timers: Application.Timer?
    /// The seconds the pointer rests on a part before its tooltip shows.
    private static var tooltipDelay: Int { 700 }
    /// A run loop with no timer says it is due in an age: nothing to wake for.
    private static var farthestTimer: Double { 86_400 }
    private static var root: String { "scene" }
    private static var slot: String { "scene" }

    /// A panel of AppKit's as a request for the host's dialog.
    private static func filePanelRequest(_ panel: NSSavePanel) -> FileDialogRequest? {
        let open = panel as? NSOpenPanel
        let kind: FileDialogRequest.Kind =
            open == nil ? .save : (open!.canChooseDirectories && !open!.canChooseFiles ? .folder : .open)
        // (a kind allowed shows the extensions of its subkinds too: `.image` shows png, jpg...)
        let patterns = panel.allowedContentTypes.flatMap { $0._allExtensions }.map { "*.\($0)" }
        let filters = patterns.isEmpty ? [] : [FileDialogRequest.Filter(name: "Files", patterns: patterns)]
        return FileDialogRequest(
            kind: kind, title: panel.title ?? panel.message, name: kind == .save ? panel.nameFieldStringValue : nil,
            directory: panel.directoryURL?.path, filters: filters, multiple: open?.allowsMultipleSelection ?? false)
    }

    /// A panel as the host's dialog, waited for in the host's own loop, as `runModal` waits.
    private static func runFilePanel(_ application: Application, _ panel: NSSavePanel) -> [URL] {
        guard let request = filePanelRequest(panel) else { return [] }
        var answer: FileDialogAnswer?
        do {
            try application.fileDialog(request) { answer = $0 }
        } catch {
            _Desktop._report("no file dialog: \(error)")
            return []
        }
        guard application.runNested(until: { answer != nil }) else {
            _Desktop._report(
                "a file panel needs the host's loop run from inside a call, on the UI thread (host/patches/05)")
            return []
        }
        if case .unavailable(let reason)? = answer {
            _Desktop._report("no file dialog: \(reason ?? "none can be shown")")
        }
        if case .chosen(let paths, _)? = answer { return paths.map { URL(fileURLWithPath: $0) } }
        return []
    }

    private static func bundle(_ size: CGSize) -> String {
        let widget = #"{"size":[\#(Int(size.width)),\#(Int(size.height))],"fit":"fill","layers":[{"slot":"\#(slot)"}]}"#
        return #"{"components":{"\#(root)":{"widget":\#(widget)}}}"#
    }

    /// A window shown on screen, dark as the desktop is unless `dark` says. Its view's tasks run while `application`
    /// does.
    public convenience init(
        _ application: Application, title: String, view root: Root, size: CGSize, dark: Bool? = nil,
        chrome: WindowChrome? = nil
    ) throws {
        try self.init(application, view: root, size: size, dark: dark, chrome: chrome, isShown: true) { bundle in
            try OoidgetKit.Window(
                application, title: title, width: Int(size.width), height: Int(size.height), bundle: bundle,
                root: Self.root)
        }
        view.easesWheel = application.environment["reducedMotion"]?.bool != true
        // (after the window: with none the app takes no posted work)
        try MainQueue.serve(through: application)
    }

    /// A window never shown (tests): `refresh` it after waiting for the view.
    public convenience init(
        headless application: Application, view root: Root, size: CGSize, dark: Bool = false,
        chrome: WindowChrome? = nil
    ) throws {
        try self.init(application, view: root, size: size, dark: dark, chrome: chrome) { bundle in
            try OoidgetKit.Window(
                headless: application, width: Int(size.width), height: Int(size.height), bundle: bundle, root: Self.root
            )
        }
    }

    private init(
        _ application: Application, view root: Root, size: CGSize, dark: Bool?, chrome: WindowChrome?,
        isShown: Bool = false, open: (String) throws -> OoidgetKit.Window
    ) throws {
        guard DrawListHost.isAvailable else {
            throw OoidgetError(description: "a drawn view needs a host built with ooidget-swift's host/patches")
        }
        self.application = application
        let system = application.environment["dark"]?.bool ?? false
        view = ViewHost(application, view: root, size: size, dark: dark ?? system)
        window = try open(chrome?.bundle(root: Self.root, slot: Self.slot, size: size) ?? Self.bundle(size))
        appKitWindow = NSWindow(contentRect: CGRect(origin: .zero, size: size))
        appKitWindow._requestClose = { [weak window] in window?.requestClose() ?? false }
        appKitWindow._beginDrag = { [weak window] in window?.beginDrag() }
        appKitWindow._minimize = { [weak window] in window?.minimise() }
        appKitWindow._zoom = { [weak window] in window?.maximise() }
        hosting = NSHostingView(host: view)
        appKitWindow.contentView = hosting
        // (the desktop says each time the window is activated or left: its filled controls and titles draw by it)
        view.appearsActive = window.isActive
        window.onActivate { [weak view] active in view?.appearsActive = active }
        appKitWindow._displayWanted = { [weak self] in self?.askRefresh() }
        self.isShown = isShown
        if isShown {
            appKitWindow._scheduleFrames = { [weak self] tick in
                guard let self else { return {} }
                self.ticksMade += 1
                let id = self.ticksMade
                self.ticks[id] = tick
                self.askRefresh(after: Self.frameMs)
                return { [weak self] in self?.ticks[id] = nil }
            }
        }
        appKitWindow._displayAgain = { [weak self] in self?.askRefresh(after: Self.frameMs) }
        view.hoveredTooltip = { [weak self] id in self?.restOn(id) }
        _Desktop.copy = { [weak window] in window?.copy($0) ?? false }
        // (a display link's frames are ticks of the window's own loop)
        _Desktop.scheduleFrames = { [weak application] ms, tick in
            let pace = FramePace(application, ms: ms, tick: tick)
            pace.next()
            return { pace.stop() }
        }
        Symbols.install()
        _Desktop.showMenu = { menu, location, view, closed in
            // (in the window's own content, so that nothing cuts it off)
            guard let content = view.window?.contentView as? any MenuShowing else {
                _Desktop._report("a menu is not shown: the window's content cannot draw one")
                return closed()
            }
            content.show(menu, at: view.convert(location, to: content), closed: closed)
        }
        _Desktop.runFilePanel = { [weak application] panel in
            guard let application else { return [] }
            return Self.runFilePanel(application, panel)
        }
        _Desktop.beginFilePanel = { [weak application] panel, done in
            guard let application, let request = Self.filePanelRequest(panel) else { return done([]) }
            do {
                try application.fileDialog(request) { answer in
                    if case .chosen(let paths, _) = answer {
                        done(paths.map { URL(fileURLWithPath: $0) })
                    } else {
                        done([])
                    }
                }
            } catch {
                _Desktop._report("no file dialog: \(error)")
                done([])
            }
        }
        _Desktop.reveal = { [weak application] url in
            do {
                try application?.reveal(path: url.path, select: true) { answer in
                    if answer != .shown { _Desktop._report("\(url.path) is not shown in a file manager: \(answer)") }
                }
            } catch {
                _Desktop._report("\(error)")
            }
        }
        if dark == nil {
            application.onEnvironment { [weak self] environment in
                MainActor.assumeIsolated {
                    self?.view.isDark = environment["dark"]?.bool ?? false
                    if self?.isShown == true {
                        self?.view.easesWheel = environment["reducedMotion"]?.bool != true
                    }
                    self?.onEnvironment?(environment)
                }
            }
        }
        window.onSlots { [weak self] slots in
            MainActor.assumeIsolated {
                guard let self, let box = slots[Self.slot] else { return }
                self.appKitWindow.setContentSize(CGSize(width: box.width, height: box.height))
            }
        }
        window.onSlotInput { [weak self] _, event in
            // (the host calls on the thread that made the app: the main one)
            MainActor.assumeIsolated { self?.heard(event) }
        }
        window.onClose { [weak self] in
            MainActor.assumeIsolated {
                self?.timers?.cancel()
                self?.displayWatch?.cancel()
                self?.ticks = [:]
                self?.appKitWindow.close()
                self?.view.close()
                self?.onClosed?()
            }
        }
        do { try refresh() } catch {
            // (the host window is made and shows nothing: no one holds it to close it)
            window.close()
            throw error
        }
        window.takeKeys(Self.slot)
        if _Drive.isOn {
            _latestScriptWindow = window
            runScript()
        }
    }

    /// The first window a process opens starts the script (`OOIDGET_SCRIPT`); its steps go to the newest window.

    /// With `OOIDGET_SCRIPT` set to a file, its lines are done in turn on this window, as a person would: `wait <ms>`,
    /// `move <x> <y>`, `click <x> <y>`, `down <x> <y>`, `up <x> <y>`, `right <x> <y>`, `wheel <x> <y> <dx> <dy> [held]`, `type <text>`, `key <code> [held]`, and `snap <name>` (a PNG in `OOIDGET_SNAPSHOT_DIR`). For driving an app headless,
    /// with no input device and no capture of any screen.
    private func runScript() {
        let environment = ProcessInfo.processInfo.environment
        guard !_scriptTaken, let path = environment["OOIDGET_SCRIPT"],
            let text = try? String(contentsOfFile: path, encoding: .utf8)
        else { return }
        _scriptTaken = true
        let folder = environment["OOIDGET_SNAPSHOT_DIR"] ?? "."
        Task { @MainActor in
            for line in text.split(separator: "\n") {
                var found = _latestScriptWindow
                for _ in 0..<50 where found?.isOpen != true {
                    try? await Task.sleep(for: .milliseconds(200))
                    found = _latestScriptWindow
                }
                guard let target = found, target.isOpen else { return }
                let words = line.split(separator: " ").map(String.init)
                let numbers = words.dropFirst().compactMap(Double.init)
                switch words.first {
                case "wait":
                    try? await Task.sleep(for: .milliseconds(Int(exactly: (numbers.first ?? 100).rounded()) ?? 100))
                case "move" where numbers.count == 2:
                    let none = SlotEvent.Modifiers()
                    target.sendInput(.move(x: numbers[0], y: numbers[1], w: 0, h: 0, modifiers: none))
                case "click" where numbers.count == 2: target.sendClick(x: numbers[0], y: numbers[1])
                case "down" where numbers.count == 2:
                    target.sendInput(.down(x: numbers[0], y: numbers[1], w: 0, h: 0, modifiers: .init()))
                case "up" where numbers.count == 2:
                    target.sendInput(.up(x: numbers[0], y: numbers[1], w: 0, h: 0, modifiers: .init()))
                case "right" where numbers.count == 2:
                    target.sendInput(.context(x: numbers[0], y: numbers[1], w: 0, h: 0, modifiers: .init()))
                case "wheel" where numbers.count >= 4:
                    // (where, the notches right and up, then what is held as for a key)
                    let mask = numbers.count > 4 ? Int(exactly: numbers[4]) ?? 0 : 0
                    let held = SlotEvent.Modifiers(shift: mask & 2 != 0, ctrl: mask & 1 != 0, alt: mask & 4 != 0)
                    target.sendInput(
                        .wheel(
                            x: numbers[0], y: numbers[1], w: 0, h: 0, dx: numbers[2], dy: numbers[3],
                            modifiers: held))
                case "snap" where words.count == 2:
                    try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
                    try? target.writeSnapshot(to: "\(folder)/\(words[1]).png", scale: 1)
                case "type" where words.count > 1:
                    for character in words.dropFirst().joined(separator: " ") {
                        target.sendInput(.char(text: String(character), modifiers: .init()))
                    }
                case "key" where !numbers.isEmpty:
                    // (a virtual key code, then what is held: 1 Ctrl, 2 Shift, 4 Alt, added together)
                    let mask = numbers.count > 1 ? Int(exactly: numbers[1]) ?? 0 : 0
                    let held = SlotEvent.Modifiers(shift: mask & 2 != 0, ctrl: mask & 1 != 0, alt: mask & 4 != 0)
                    guard let code = Int(exactly: numbers[0]) else { continue }
                    target.sendInput(.key(key: code, modifiers: held))
                    // (released with nothing held, as the modifiers are let go on a keyboard: the host keeps what it last heard)
                    target.sendInput(.keyup(key: code, modifiers: .init()))
                default: _Desktop._report("script: not understood: \(line)")
                }
            }
        }
    }

    /// Whether it is a window on a screen, not one of a test's.
    private var isShown = false

    /// The desktop's settings changed while the app runs (`Application.onEnvironment`, which has one handler: this
    /// window's). For a window that follows the desktop, not one made with its own `dark`.
    public var onEnvironment: ((JSON) -> Void)?

    /// Where a press moves the window and a double click maximises it, for a window with a `WindowChrome`.
    public var dragAreas: [WindowChrome.DragArea] = [] {
        didSet { if dragAreas != oldValue { window.update(["drag": .array(dragAreas.map(\.json))]) } }
    }

    /// Members of the state a `WindowChrome`'s children are bound to.
    public func updateChrome(_ state: [String: JSON]) { window.update(.object(state)) }

    /// The window brought up to the view as it is now.
    public func refresh() throws {
        refreshAsked = false
        guard window.isOpen else { return }
        guard !view.isDismissed else { return window.close() }
        refreshing = true
        waitsInterval = false
        // (timers run last may refresh the window again, or wait in a loop of their own: this frame is the host's whole, and
        //  the next arranged for, before they do)
        defer {
            refreshing = false
            refreshed = .now
            if window.isOpen, refreshAsked || !ticks.isEmpty {
                refreshAsked = true
                arrange(after: waitsInterval || !ticks.isEmpty ? Self.frameMs : 0)
            }
            serveTimers()
        }
        // (the window's appearance is the view's, for the AppKit views beside it)
        appKitWindow.appearance = view.isDark ? ._dark : ._light
        takeHostSize()
        var bytes = appKitWindow._display()
        // (laid out again at once: a list made for the old size is not sent to a window of the new one)
        if followContent() { bytes = appKitWindow._display() }
        // (a picture the list names that the window has not had: its file goes first)
        let named = appKitWindow._pictureNames
        for name in named where !givenPictures.contains(name) {
            guard let file = _CGPictures.file(named: name), window.setListAsset(name, file) else { continue }
            givenPictures.insert(name)
        }
        if let words = hosting.drawn?.title, !words.isEmpty, words != title {
            title = words
            window.title = title
            appKitWindow.title = title
        }
        guard bytes != shown else { return }
        guard window.setSlotDrawList(Self.slot, bytes) else {
            throw OoidgetError(description: "the host refused the window's draw list")
        }
        shown = bytes
        // (a live picture's earlier changes are not shown again: let go of once the list that named them is replaced)
        for name in givenPictures where _CGPictures.isLive(name) && !named.contains(name) {
            window.setListAsset(name, nil)
            givenPictures.remove(name)
        }
        if _Drive.isOn { keepSnapshot() }
    }

    private var snapshotsKept = 0
    private let serial: Int = {
        _windowSerial += 1
        return _windowSerial
    }()
    /// With `OOIDGET_SNAPSHOT_DIR` set, each new picture of the window (the first 40) is written there as a PNG, drawn by
    /// the host's own renderer: a way to see an app that runs headless, with no capture of any screen.
    private func keepSnapshot() {
        guard snapshotsKept < 40, let folder = ProcessInfo.processInfo.environment["OOIDGET_SNAPSHOT_DIR"],
            !folder.isEmpty
        else { return }
        snapshotsKept += 1
        let name = title.map { $0.isLetter || $0.isNumber ? $0 : "-" }
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        do {
            try window.writeSnapshot(to: "\(folder)/w\(serial)-\(String(name))-\(snapshotsKept).png", scale: 1)
        } catch {
            _Desktop._report("snapshot: \(error)")
        }
    }

    /// From now on the window is made the size its view takes of the one it has, whenever that is another. As on the Mac
    /// (`windowResizability(.contentSize)`), the person does not resize it: on Wayland it is held at its size, which a
    /// tiling compositor floats, and `followContent` moves the limits with the size. (The Mac's disabled zoom button and
    /// full screen have no Wayland request.)
    func sizeToContent() {
        contentSize = view.size
        view.measuresFitting = true
        window.setResizable(false)
    }

    /// Asks the host for the size the last frame's content takes; true when the window has it now.
    private func followContent() -> Bool {
        guard let asked = contentSize, let fitting = view.fittingDrawn, let wanted = Self.windowSize(fitting) else {
            return false
        }
        guard wanted != asked, wanted != view.size else {
            contentSize = wanted
            resizesInARow = 0
            return false
        }
        // (an animated size is a resize a frame, for as long as it moves)
        resizesInARow = view.isAnimating ? 0 : resizesInARow + 1
        guard resizesInARow <= Self.resizeLimit else {
            if !saidGrowing {
                saidGrowing = true
                _Desktop._report("the window's content changes size each time the window takes its size")
            }
            return false
        }
        contentSize = wanted
        resizesAsked += 1
        guard window.resize(width: Int(wanted.width), height: Int(wanted.height)) else {
            let size = "\(Int(wanted.width)) by \(Int(wanted.height))"
            _Desktop._report("the window could not be resized to its content, \(size)")
            return false
        }
        // (a maximised window keeps the system's size)
        guard hostSize == wanted else { return false }
        appKitWindow.setContentSize(wanted)
        return true
    }

    private var hostSize: CGSize? {
        window.size.map { CGSize(width: Double($0.width), height: Double($0.height)) }
    }

    /// A size the compositor gave the window is taken as a frame is made: the slots say it only after the host has
    /// painted, and a frame made before that would be laid out for the old size. (A size it has already costs nothing.)
    private func takeHostSize() {
        guard let size = hostSize else { return }
        appKitWindow.setContentSize(size)
    }

    /// A content's size as a window's, in the whole points the host takes (an animation ends a hair short of its value);
    /// nil when no window can be that size.
    static func windowSize(_ size: CGSize) -> CGSize? {
        let whole = CGSize(width: size.width.rounded(), height: size.height.rounded())
        guard whole.width >= 1, whole.height >= 1, whole.width <= 8192, whole.height <= 8192 else { return nil }
        return whole
    }

    /// Foundation's timers, such as an app's watcher: the host's loop runs the main run loop only when the main queue
    /// wakes it, so a timer of the host's wakes it for the next one due. With none, the window costs nothing.
    private func serveTimers() {
        timers?.cancel()
        timers = nil
        // (this fires what is due and says when the next is)
        guard window.isOpen, let due = RunLoop.main.limitDate(forMode: .default),
            due.timeIntervalSinceNow < Self.farthestTimer
        else { return }
        do {
            timers = try application.startTimer(ms: max(1, Int(due.timeIntervalSinceNow * 1000))) { [weak self] in
                MainActor.assumeIsolated { self?.serveTimers() }
            }
        } catch {
            _Desktop._report("timers wait for the next input: \(error)")
        }
    }

    /// A slot's input, to the window as AppKit's events.
    func heard(_ event: SlotEvent) {
        resizesInARow = 0
        if case .key(let code, let held) = event, !appKitWindow._hasPopover,
            view.performShortcut(
                code, ctrl: held.ctrl, shift: held.shift, alt: held.alt,
                editingText: appKitWindow.firstResponder is NSTextView)
        {
            if refreshAsked { refreshNow() }
            return
        }
        if case .cancel = event {
            appKitWindow._cancelPress()
            view.handle(event)
        }
        for event in input.events(for: event, in: appKitWindow) {
            NSApp.sendEvent(event)
        }
        // (a frame is on its way already: a mouse says where it is more often than a display shows a frame)
        switch event {
        case .move, .wheel: if displayAsked != nil { return }
        default: break
        }
        if refreshAsked { refreshNow() }
    }

    private func restOn(_ id: String?) {
        tooltip?.cancel()
        tooltip = nil
        guard let id else { return }
        do {
            tooltip = try application.startTimer(ms: Self.tooltipDelay) { [weak self] in
                MainActor.assumeIsolated { self?.view.showTooltip(id) }
            }
        } catch {
            _Desktop._report("no tooltip: \(error)")
        }
    }

    /// A refresh once the loop is free; one for any number of changes made before it.
    private func askRefresh(after ms: Int = 0) {
        guard !refreshAsked else { return }
        refreshAsked = true
        // (asked for by the frame being made: once that one is the host's)
        if refreshing { waitsInterval = waitsInterval || ms > 0 } else { arrange(after: ms) }
    }

    private func arrange(after ms: Int) {
        // (the host paints only when no posted work waits: a change soon after a frame waits that frame's interval out,
        //  or redraws posted one after another keep the window from being painted, and from hearing its size)
        var ms = ms
        if ms == 0, let refreshed {
            let since = refreshed.duration(to: .now)
            if since < .milliseconds(Self.frameMs) {
                ms = max(1, Self.frameMs - Int(since / .milliseconds(1)))
            }
        }
        // (the display says when: a monitor of 500 frames a second is given as many)
        if ms > 0, awaitDisplay() { return }
        // (a window never shown takes no posted work: its tests refresh it)
        guard ms > 0 else {
            application.post { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.refreshAsked else { return }
                    self.refreshNow()
                }
            }
            return
        }
        // (a frame that asks for another of itself is shown again after a display's interval, not as fast as it can)
        do {
            pacing?.cancel()
            pacing = try application.startTimer(ms: ms) { [weak self] in
                MainActor.assumeIsolated { self?.showNext() }
            }
        } catch {
            refreshAsked = false
            _Desktop._report("a frame asked for again is not shown: \(error)")
        }
    }

    /// The next frame is made when the display can show one; false where it does not say.
    private func awaitDisplay() -> Bool {
        guard isShown else { return false }
        guard displayAsked == nil else { return true }
        guard window.nextFrame({ [weak self] in MainActor.assumeIsolated { self?.showNext() } }) else { return false }
        displayAsked = .now
        watchDisplay()
        return true
    }

    /// A window no one sees is asked for no frames: it makes a few a second all the same, so that what moves in it arrives.
    private func watchDisplay() {
        guard displayWatch == nil else { return }
        do {
            displayWatch = try application.startTimer(ms: Self.unseenMs) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.displayWatch = nil
                    guard let asked = self.displayAsked else { return }
                    if asked.duration(to: .now) < .milliseconds(Self.unseenMs - Self.frameMs) {
                        self.watchDisplay()
                    } else {
                        self.showNext()
                    }
                }
            }
        } catch {
            _Desktop._report("a window that is hidden waits to be seen: \(error)")
        }
    }

    private func showNext() {
        displayAsked = nil
        for tick in Array(ticks.values) { tick() }
        if refreshAsked { refreshNow() }
    }

    private func refreshNow() {
        do { try refresh() } catch { _Desktop._report("\(error)") }
    }
}

/// The headless hooks (`OOIDGET_SCRIPT`, `OOIDGET_SNAPSHOT_DIR`), for testing an app: off unless it was started with
/// `OOIDGET_DRIVE=1`, so that neither variable alone, left in an environment, types into an app or keeps its pictures.
private enum _Drive {
    static let isOn = ProcessInfo.processInfo.environment["OOIDGET_DRIVE"] == "1"
}

@MainActor private var _scriptTaken = false
@MainActor private var _windowSerial = 0
@MainActor private weak var _latestScriptWindow: OoidgetKit.Window?

/// A display link's ticks, each timed from the end of the last: a frame that takes longer than a tick leaves the loop its
/// turn between two (to paint, to hear input and the window's size), where a repeating timer would always be due.
@MainActor private final class FramePace {
    private weak var application: Application?
    private let ms: Int
    private let tick: @MainActor () -> Void
    private var timer: Application.Timer?
    private var stopped = false

    init(_ application: Application?, ms: Int, tick: @escaping @MainActor () -> Void) {
        self.application = application
        self.ms = ms
        self.tick = tick
    }

    func next() {
        guard !stopped, let application else { return }
        do {
            timer = try application.startTimer(ms: ms) {
                MainActor.assumeIsolated {
                    guard !self.stopped else { return }
                    self.tick()
                    // (after the redraw the tick asked for, which is posted work)
                    self.application?.post { MainActor.assumeIsolated { self.next() } }
                }
            }
        } catch {
            _Desktop._report("a display link has no more frames: \(error)")
        }
    }

    func stop() {
        stopped = true
        timer?.cancel()
    }
}
