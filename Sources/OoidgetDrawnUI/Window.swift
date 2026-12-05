import Foundation
import OoidgetAppKit
public import OoidgetKit

/// A view in a window: the window is one slot over all of it, filled with the view's draw list; the slot's input is the
/// view's, and a change asks for another frame.
@MainActor public final class SceneWindow<Root: View> {
    public let window: Window
    public let view: ViewHost<Root>
    private let application: Application
    private var shown: [UInt8] = []
    private var title = ""
    private var refreshAsked = false
    private var tooltip: Application.Timer?
    private var timers: Application.Timer?
    /// The seconds the pointer rests on a part before its tooltip shows.
    private static var tooltipDelay: Int { 700 }
    /// A run loop with no timer says it is due in an age: nothing to wake for.
    private static var farthestTimer: Double { 86_400 }
    private static var root: String { "scene" }
    private static var slot: String { "scene" }

    private static func bundle(_ size: CGSize) -> String {
        let widget = #"{"size":[\#(Int(size.width)),\#(Int(size.height))],"fit":"fill","layers":[{"slot":"\#(slot)"}]}"#
        return #"{"components":{"\#(root)":{"widget":\#(widget)}}}"#
    }

    /// A window shown on screen, dark as the desktop is unless `dark` says. Its view's tasks run while `application`
    /// does.
    public convenience init(
        _ application: Application, title: String, view root: Root, size: CGSize, dark: Bool? = nil
    ) throws {
        try self.init(application, view: root, size: size, dark: dark) { bundle in
            try Window(
                application, title: title, width: Int(size.width), height: Int(size.height), bundle: bundle,
                root: Self.root)
        }
        // (after the window: with none the app takes no posted work)
        try MainQueue.serve(through: application)
    }

    /// A window never shown (tests): `refresh` it after waiting for the view.
    public convenience init(headless application: Application, view root: Root, size: CGSize, dark: Bool = false) throws
    {
        try self.init(application, view: root, size: size, dark: dark) { bundle in
            try Window(
                headless: application, width: Int(size.width), height: Int(size.height), bundle: bundle, root: Self.root
            )
        }
    }

    private init(
        _ application: Application, view root: Root, size: CGSize, dark: Bool?, open: (String) throws -> Window
    ) throws {
        guard DrawListHost.isAvailable else {
            throw OoidgetError(description: "a drawn view needs a host built with ooidget-swift's host/patches")
        }
        self.application = application
        let system = application.environment["dark"]?.bool ?? false
        view = ViewHost(application, view: root, size: size, dark: dark ?? system)
        window = try open(Self.bundle(size))
        view.changed = { [weak self] in self?.askRefresh() }
        view.hoveredTooltip = { [weak self] id in self?.restOn(id) }
        _Desktop.copy = { [weak window] in window?.copy($0) ?? false }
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
                MainActor.assumeIsolated { self?.view.isDark = environment["dark"]?.bool ?? false }
            }
        }
        window.onSlots { [weak self] slots in
            MainActor.assumeIsolated {
                guard let self, let box = slots[Self.slot] else { return }
                self.view.size = CGSize(width: box.width, height: box.height)
            }
        }
        window.onSlotInput { [weak self] _, event in
            // (the host calls on the thread that made the app: the main one)
            MainActor.assumeIsolated { self?.heard(event) }
        }
        window.onClose { [weak self] in
            MainActor.assumeIsolated {
                self?.timers?.cancel()
                self?.view.close()
            }
        }
        try refresh()
        window.takeKeys(Self.slot)
    }

    /// The window brought up to the view as it is now.
    public func refresh() throws {
        refreshAsked = false
        guard window.isOpen else { return }
        guard !view.isDismissed else { return window.close() }
        let frame = view.render()
        if !frame.title.isEmpty, frame.title != title {
            title = frame.title
            window.title = title
        }
        serveTimers()
        guard frame.bytes != shown else { return }
        guard window.setSlotDrawList(Self.slot, frame.bytes) else {
            throw OoidgetError(description: "the host refused the window's draw list")
        }
        shown = frame.bytes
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

    private func heard(_ event: SlotEvent) {
        view.handle(event)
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
    private func askRefresh() {
        guard !refreshAsked else { return }
        refreshAsked = true
        // (a window never shown takes no posted work: its tests refresh it)
        application.post { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.refreshAsked else { return }
                self.refreshNow()
            }
        }
    }

    private func refreshNow() {
        do { try refresh() } catch { _Desktop._report("\(error)") }
    }
}
