import COoidgetApp
import Foundation
import Observation

/// A window showing one root component, as SwiftUI's `Window` scene: the app pushes the root's state, hears its
/// commands, and hears what the UI wrote itself (typing, toggles).
///
/// Lifetime: the app keeps each open window; when the window goes (`close()`, or its own close button), the host tells
/// it once, the app lets go of it, and its handle is never used again - every call on a closed window does nothing.
///
/// Threads: a window is used on the UI thread, the one that made the app, unless a method says otherwise (a slot's
/// pixels may be filled from any thread). Calls that can fail throw an `OoidgetError` with the host's reason; the
/// others say false.
public final class Window: @unchecked Sendable {
    /// The thread the window was made on: the host's UI thread, the only one its calls may come from.
    let uiThread = Thread.current
    /// The host's window while it is open.
    private(set) var handle: OpaquePointer?
    private var commands: [String: (JSON) -> Void] = [:]
    private var anyCommand: ((String, JSON) -> Void)?
    private var changed: ((JSON) -> Void)?
    private var resized: ((Float, Float) -> Void)?
    private var rootShown: ((String) -> Void)?
    private var closing: (() -> Void)?
    private var activation: ((Bool) -> Void)?
    private var closeRequested: (() -> Bool)?
    // (the slots' handlers, registered by the slot wrappers' own trampolines: internal, as those files read them)
    var slotsChanged: (([String: SlotBox]) -> Void)?
    var slotInput: ((String, SlotEvent) -> Void)?
    var frameWanted: (() -> Void)?
    var slotCommand: ((String, SlotCommand) -> Void)?
    // (the focus and the edit's keys: WindowFocus.swift's. The answer to a key is a C string the host reads before the next)
    var focusChanged: ((Focus?) -> Void)?
    var editKeyHandler: ((EditKey) -> EditKeyReply)?
    var editKeyAnswer: UnsafeMutablePointer<CChar>?
    // (the slot fills may come from any thread: the window they use is kept apart from `handle`, which only the UI
    //  thread touches, and locked there)
    let slotTarget: SlotTarget
    // (unowned: the app keeps its windows, not the other way round, so the app is freed when its owner lets go. This
    //  assumes the order every host app keeps: the Application outlives its windows' use - windows are made from it,
    //  used on its run loop, and closed or never touched again before its owner lets it go. A Window used after its
    //  Application was freed traps here, by design, rather than reach a freed host.)
    private unowned let application: Application

    /// A window shown on screen.
    public convenience init(_ app: Application, title: String, width: Int, height: Int, bundle: String, root: String)
        throws
    {
        try self.init(app, root: root) { oo_window_new(app.handle, title, Int32(width), Int32(height), bundle, root) }
    }

    /// A window never shown: its state, commands, measures and lifetime without a screen (tests, headless hosts).
    public convenience init(headless app: Application, width: Int, height: Int, bundle: String, root: String) throws {
        try self.init(app, root: root) { oo_window_new_headless(app.handle, Int32(width), Int32(height), bundle, root) }
    }

    private init(_ app: Application, root: String, make: () -> OpaquePointer?) throws {
        guard let h = make() else { throw OoidgetError.last("window \(root)") }
        handle = h
        slotTarget = SlotTarget(h)
        application = app
        app.windows.append(self)
        // (the callbacks reach this object while the app keeps it: it does until the close callback, after which the
        //  host calls none of them again)
        let me = Unmanaged.passUnretained(self).toOpaque()
        oo_window_on_command(
            h,
            { ctx, method, params in
                Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue().heard(
                    String(cString: method!), String(cString: params!))
            }, me)
        oo_window_on_change(
            h,
            { ctx, patch in
                Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue().wrote(String(cString: patch!))
            }, me)
        oo_window_on_resize(
            h,
            { ctx, width, height in
                Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue().resized?(width, height)
            }, me)
        oo_window_on_root(
            h,
            { ctx, root in
                Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue().rootShown?(String(cString: root!))
            }, me)
        oo_window_on_close(
            h,
            { ctx in
                // (held here while it runs: the app lets go of it inside)
                let window = Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue()
                window.closed()
            }, me)
    }

    deinit { free(editKeyAnswer) }

    /// Whether the window is still open.
    public var isOpen: Bool { handle != nil }

    public var title: String = "" { didSet { if let handle { oo_window_set_title(handle, title) } } }
    /// Closes the window, asking no one (`onCloseRequest` is for others' requests): its root is left first, as by `show`
    /// (an edit under way committed, its last commands and writes told), then the close handler runs - before this returns, or, called from a command handler while an edit
    /// is under way, once the input is done.
    public func close() { if let handle { oo_window_close(handle) } }

    /// The pointer moves the window by its title bar, as a press there does.
    public func beginDrag() { if let handle { _ = oo_window_begin_drag(handle) } }
    /// The window minimized, as its yellow button does.
    public func minimise() { if let handle { _ = oo_window_minimise(handle) } }
    /// The window maximized, as its green button does.
    public func maximise() { if let handle { _ = oo_window_maximise(handle) } }

    /// The window asked to close, as its close button does: answered from the run loop, where `onCloseRequest` has its
    /// say. False when it could not be asked (the window is closed).
    @discardableResult public func requestClose() -> Bool {
        guard let handle else { return false }
        return oo_window_request_close(handle) != 0
    }

    /// A token with which another window, of any process, may take the focus this one has; nil: none to be had.
    public var activationToken: String? {
        guard let handle else { return nil }
        let token = String(cString: oo_window_activation_token(handle))
        return token.isEmpty ? nil : token
    }

    /// The window brought to the front with such a token. False where it cannot be.
    @discardableResult public func activate(_ token: String) -> Bool {
        guard let handle else { return false }
        return oo_window_activate(handle, token) != 0
    }

    /// The whole window drawn at `alpha` (0 clear, 1 as it is) by the compositor, whatever it draws. False where that cannot
    /// be (the compositor has no alpha modifier; not Linux): draw the fade in the root instead.
    @discardableResult public func setOpacity(_ alpha: Double) -> Bool {
        guard let handle else { return false }
        return oo_window_set_opacity(handle, Float(alpha)) != 0
    }

    /// An animation the host runs on its own timer (no clock of the app's): the window's opacity and size eased between
    /// values over a duration - `{ "duration": ms, "delay": ms, "easing": "cubic-bezier(.22, 1, .36, 1)", "opacity":
    /// [from, to], "width": [from, to], "height": [from, to], "order": "together" | "width-first" | "height-first" }`
    /// (ooidget_app.h). A new one replaces one still going, from where each value is.
    @discardableResult public func animate(_ spec: JSON) -> Bool {
        guard let handle else { return false }
        return oo_window_animate(handle, spec.text) != 0
    }

    /// The window's client area made `width` x `height` design units, its place kept: for a window that grows with what it
    /// shows. False when it could not be (the reason in the host's last error).
    @discardableResult public func resize(width: Int, height: Int) -> Bool {
        guard let handle else { return false }
        return oo_window_resize(handle, Int32(width), Int32(height)) != 0
    }

    /// Members merged into the root's state, then drawn. The host checks them against the root's props: a patch that
    /// does not fit is refused whole, and said on standard error: false then (and once closed).
    @discardableResult public func update(_ patch: JSON) -> Bool {
        guard let handle else { return false }
        if oo_window_set_state(handle, patch.text) != 0 { return true }
        let refused = OoidgetError.last("a state was refused")
        FileHandle.standardError.write(Data("ooidget: \(refused)\n".utf8))
        return false
    }
    /// An `Encodable` view state as the root's state (its members merged).
    public func update<T: Encodable>(_ state: T) {
        if let json = try? JSON(encoding: state) { update(json) }
    }
    /// The root's state as it is now (empty once closed).
    public var state: JSON {
        guard let handle else { return .object([:]) }
        return JSON(text: String(cString: oo_window_state(handle))) ?? .object([:])
    }
    /// Another root of the bundle in this window, in place of the one shown, with its whole state: what `state` gave
    /// when it was last shown, to come back to it as it was left, or nil for its own. The old root is left first, an
    /// edit under way committed: its last commands and writes are told (to the command handlers and `onChange`), then
    /// `onRoot`, once the new root is shown - before this returns, or, called from a command handler during input, once
    /// the input is done. Nothing of the new root's state is told back to `onChange`. Does nothing once closed.
    public func show(root: String, state: JSON? = nil) throws {
        guard let handle else { return }
        guard oo_window_set_root(handle, root, state?.text) != 0 else { throw OoidgetError.last("root \(root)") }
    }

    /// The text selected in the root: `{ anchor, focus, text }` (each end `{ path, layer, offset }`), or nil while
    /// nothing is (or once closed).
    public var selection: JSON? {
        guard let handle, let json = JSON(text: String(cString: oo_window_selection(handle))), json != .null else {
            return nil
        }
        return json
    }
    /// Selects as `selection` gives it, or clears the selection (nil). Does nothing once closed.
    public func select(_ selection: JSON?) {
        if let handle { oo_window_select(handle, selection?.text) }
    }
    /// `text` onto the clipboard the window's components copy to: the system's. False when it did not take it (or the
    /// window is closed).
    @discardableResult public func copy(_ text: String) -> Bool {
        guard let handle else { return false }
        return oo_window_copy_text(handle, text) != 0
    }

    /// The bundle's themes to apply (["dark"]).
    public func themes(_ names: [String]) {
        if let handle { oo_window_set_themes(handle, JSON.array(names.map(JSON.string)).text) }
    }

    /// A handler for one command the root sends (`{ "$cmd": "open", ... }` → `on("open")`).
    public func on(_ method: String, _ handler: @escaping (JSON) -> Void) { commands[method] = handler }
    /// A handler for every command without its own.
    public func onAnyCommand(_ handler: @escaping (String, JSON) -> Void) { anyCommand = handler }
    /// A handler for what the UI wrote into the root's state.
    public func onChange(_ handler: @escaping (JSON) -> Void) { changed = handler }
    /// A handler for the window going away (by `close()` or its own close button), once.
    public func onClose(_ handler: @escaping () -> Void) { closing = handler }

    /// 1 while the desktop has this window active, 0 when it has left it.
    public var isActive: Bool { handle.map { oo_window_is_active($0) == 1 } ?? false }

    /// A handler for the desktop activating the window (true) or leaving it (false): its own buttons and chrome draw
    /// by it. A window no desktop has told about (a headless one) is active.
    public func onActivate(_ handler: ((Bool) -> Void)?) {
        activation = handler
        guard let handle else { return }
        guard handler != nil else { return oo_window_on_activate(handle, nil, nil) }
        oo_window_on_activate(
            handle,
            { ctx, active in
                let window = Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue()
                window.activation?(active == 1)
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    /// A say in the window's closing when someone other than the app asks for it - its close button, the compositor, a
    /// root's "window.close" command, `requestClose`, `Application.requestQuit`: true lets it close, false keeps it (to
    /// ask the person first, say, then `close()`, which asks no one). Asked on the UI thread, an edit under way in the
    /// root committed and told first. nil (the default): no say, every request closes.
    public func onCloseRequest(_ handler: (() -> Bool)?) {
        closeRequested = handler
        guard let handle else { return }
        guard handler != nil else { return oo_window_on_close_request(handle, nil, nil) }
        oo_window_on_close_request(
            handle,
            { ctx in
                // (held here while it runs: the handler may close the window, and the app then lets go of it)
                let window = Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue()
                return window.closeRequested?() ?? true ? 1 : 0
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    /// A handler for a root `show` asked for being shown: the commands and writes told before it were the old root's.
    public func onRoot(_ handler: @escaping (_ root: String) -> Void) { rootShown = handler }

    /// A handler for the window's new size, in design units: once a frame while it changes, the latest, before the
    /// frame that shows it.
    public func onResize(_ handler: @escaping (_ width: Float, _ height: Float) -> Void) { resized = handler }
    /// The window's size now, in design units; nil once closed.
    public var size: (width: Float, height: Float)? {
        guard let handle else { return nil }
        var width: Float = 0
        var height: Float = 0
        return oo_window_size(handle, &width, &height) != 0 ? (width, height) : nil
    }

    /// `text`'s width as the window's components' scripts measure it (`measure(text, size, family)`): for breaking a
    /// page's lines where the component will. 0 once closed.
    public func textWidth(_ text: String, family: String, size: Float, weight: Int = 0) -> Float {
        handle.map { oo_window_text_width_weight($0, family, size, Int32(weight), text) } ?? 0
    }

    /// The height `text` takes as a paragraph `width` wide, in `font` (nil: the UI's) at `size`. 0 once closed.
    public func textHeight(_ text: String, font: String? = nil, size: Float, width: Float) -> Float {
        handle.map { oo_window_text_height($0, font, size, width, text) } ?? 0
    }

    /// The root's state kept equal to `view()`, as a SwiftUI body: read once now, and again each time an
    /// `@Observable` value it read changes (on the UI thread).
    public func bind<T: Encodable>(_ view: @escaping () -> T) {
        let next = withObservationTracking(view) { [weak self] in
            self?.application.post { [weak self] in self?.bind(view) }
        }
        update(next)
    }

    private func heard(_ method: String, _ params: String) {
        let json = JSON(text: params) ?? .object([:])
        if let handler = commands[method] { handler(json) } else { anyCommand?(method, json) }
    }
    private func wrote(_ patch: String) {
        if let json = JSON(text: patch) { changed?(json) }
    }
    /// The host's window is going: never touched again, and the app lets go of this.
    private func closed() {
        handle = nil
        slotTarget.closed()
        application.windows.removeAll { $0 === self }
        slotsChanged = nil
        slotInput = nil
        frameWanted = nil
        slotCommand = nil
        focusChanged = nil
        activation = nil
        editKeyHandler = nil
        closeRequested = nil
        free(editKeyAnswer)
        editKeyAnswer = nil
        let handler = closing
        closing = nil
        handler?()
    }
}
