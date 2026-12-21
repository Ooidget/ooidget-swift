public import Foundation
public import OoidgetAppKit
import OoidgetKit

/// SwiftUI in AppKit's tree: a view that draws a SwiftUI view into itself and gives it the input that falls on it. The
/// AppKit views the SwiftUI view holds (`NSViewRepresentable`) are its subviews, drawn where SwiftUI puts them.
@MainActor
open class NSHostingView<Content: View>: NSView, NSAccessibilityElementProtocol, NSAccessibilityProtocol,
    NSAnimatablePropertyContainer, NSAppearanceCustomization, NSCoding, NSDraggingDestination, NSDraggingSource,
    NSStandardKeyBindingResponding, NSTouchBarProvider, NSUserActivityRestoring, NSUserInterfaceItemIdentification,
    NSUserInterfaceValidations
{
    let host: ViewHost<Content>
    var _sizing = NSHostingSizingOptions.standardBounds
    /// The frame last drawn, the size and appearance it was made at, and whether anything of it has changed since.
    private(set) var drawn: RenderedFrame?
    private var drawnAt: (size: CGSize, dark: Bool)?
    private var stale = true
    /// Ends the frames asked for at the display's pace while something moves.
    private var stopFrames: (@MainActor () -> Void)?

    /// Set by whatever changes what the view shows. The window is drawn again for other views' sakes too (an animation
    /// beside this one); then the frame made is drawn again, with the AppKit views in it drawn afresh.
    open override var needsDisplay: Bool {
        didSet { if needsDisplay { stale = true } }
    }
    /// The AppKit view that had the keys when a sheet, an alert or a menu came over it.
    private weak var covered: NSView?

    public var rootView: Content {
        get { host.root }
        set {
            host.root = newValue
            needsDisplay = true
        }
    }

    /// Over the application made last by `AdapterFonts.application`, which measures its text.
    public convenience init(rootView: Content) {
        guard let application = AdapterFonts.latest else {
            preconditionFailure("NSHostingView: make the application first (AdapterFonts.application)")
        }
        self.init(host: ViewHost(application, view: rootView, size: .zero))
    }

    init(host: ViewHost<Content>) {
        self.host = host
        super.init(frame: CGRect(origin: .zero, size: host.size))
        host.surface = self
        // (the AppKit views among its parts are drawn by SwiftUI, in its own order)
        rendersSubviews = false
        host.changed = { [weak self] in self?.needsDisplay = true }
        host.moving = { [weak self] in self?.pace($0) }
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        )
    }

    public nonisolated required init?(coder: NSCoder) { nil }
    public nonisolated func encode(with coder: NSCoder) {}

    isolated deinit { stopFrames?() }

    /// While something moves the view is drawn again at each of the display's frames; at rest it costs nothing. (A view
    /// that marks itself as it draws is taken for a loop after a few frames: these come from a timer.)
    private func pace(_ moving: Bool) {
        guard moving else {
            stopFrames?()
            stopFrames = nil
            return
        }
        guard stopFrames == nil else { return }
        let tick: @MainActor () -> Void = { [weak self] in self?.needsDisplay = true }
        stopFrames = window?._scheduleFrames?(tick) ?? _Desktop.scheduleFrames?(16, tick)
    }

    open override var isFlipped: Bool {
        get { true }
        set {}
    }
    open override var acceptsFirstResponder: Bool { true }
    open override func acceptsFirstMouse(for event: NSEvent?) -> Bool { super.acceptsFirstMouse(for: event) }
    open override func cursorUpdate(with event: NSEvent) { super.cursorUpdate(with: event) }
    open override func magnify(with event: NSEvent) { super.magnify(with: event) }
    open override func rotate(with event: NSEvent) { super.rotate(with: event) }
    open override func setFrameSize(_ size: NSSize) { super.setFrameSize(size) }
    open override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties() }
    open override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance() }
    open override func viewDidEndLiveResize() { super.viewDidEndLiveResize() }
    /// The size the SwiftUI view asks for when none is proposed.
    open override var fittingSize: CGSize { host.idealSize() }

    /// A view that leaves its window ends what the SwiftUI view started (its tasks, its `onDisappear`s); one that
    /// comes back starts them afresh.
    open override func viewDidMoveToWindow() {
        // (what was kept was made for tasks and appearances that have ended, or have not started)
        stale = true
        if window == nil { host.close() }
    }

    open override func resignFirstResponder() -> Bool {
        host.blur()
        return true
    }

    open override func draw(_ dirtyRect: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let dark = window?.appearance?._isDark ?? host.isDark
        if !stale, let frame = drawn, let at = drawnAt, at.size == bounds.size, at.dark == dark,
            frame.natives.allSatisfy({ NativeNode.intrinsic(of: $0.view) == $0.intrinsic })
        {
            context.pictureNames.formUnion(frame.pictures)
            context.draw(list: replayed(frame, into: context))
            return
        }
        stale = false
        host.paintsBackground = !sequence(first: self as NSView, next: \.superview).contains { $0 is _MaterialBacked }
        let frame = host.render(size: bounds.size, isDark: dark)
        drawn = frame
        drawnAt = (bounds.size, dark)
        context.pictureNames.formUnion(frame.pictures)
        context.draw(list: frame.bytes)
        passKeys()
    }

    /// The last frame's bytes with each AppKit view in it as it is now.
    private func replayed(_ frame: RenderedFrame, into context: CGContext) -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(frame.bytes.count)
        var done = 0
        for span in frame.natives {
            bytes += frame.bytes[done..<span.bytes.lowerBound]
            span.view.layoutSubtreeIfNeeded()
            let drawing = NativeNode.drawing(span.view, on: self)
            context.pictureNames.formUnion(drawing.pictures)
            bytes += drawing.bytes
            done = span.bytes.upperBound
        }
        bytes += frame.bytes[done...]
        return bytes
    }

    /// Before the menu's first frame: a key pressed meanwhile must not reach the view under it.
    func takeKeysForMenu() {
        guard let window, let held = window.firstResponder as? NSView, held !== self else { return }
        if window.makeFirstResponder(self) { covered = held }
    }

    /// A sheet, an alert or a menu takes the keys from an AppKit view under it, which has them back once it is gone (on
    /// a Mac they are a window of their own, and this one keeps who had its keys).
    private func passKeys() {
        guard let window else { return }
        if let held = window.firstResponder as? NSView, held !== self, held.isDescendant(of: self), host.covers(held) {
            if window.makeFirstResponder(self) { covered = held }
        } else if let back = covered, !host.covers(back) {
            covered = nil
            if window.firstResponder === self, back.window === window { window.makeFirstResponder(back) }
        }
    }

    open func responds(to aSelector: Selector!) -> Bool {
        guard let aSelector else { return false }
        return (self as? SelectorDispatching)?._responds(to: aSelector) ?? false
    }

    open override func _shows(_ subview: NSView, at point: CGPoint) -> Bool {
        host.nativeView(at: convert(point, from: nil)) === subview
    }

    /// An AppKit view where SwiftUI shows it frontmost; else this view, whose SwiftUI parts are not views.
    open override func hitTest(_ point: CGPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard !isHidden, bounds.contains(local) else { return nil }
        guard let native = host.nativeView(at: local) else { return self }
        return native.hitTest(convert(local, to: native.superview)) ?? self
    }

    // MARK: Input, as the SwiftUI view takes it

    private func held(_ event: NSEvent) -> SlotEvent.Modifiers {
        let flags = event.modifierFlags
        return .init(shift: flags.contains(.shift), ctrl: flags.contains(.command), alt: flags.contains(.option))
    }

    /// Whether the SwiftUI view took a pointer's event; what it does not goes on up the views.
    private func pointer(
        _ event: NSEvent, _ make: (Double, Double, Double, Double, SlotEvent.Modifiers) -> SlotEvent
    ) -> Bool {
        let at = convert(event.locationInWindow, from: nil)
        return host.handle(make(at.x, at.y, bounds.width, bounds.height, held(event)))
    }

    open override func mouseDown(with event: NSEvent) {
        if !pointer(event, { .down(x: $0, y: $1, w: $2, h: $3, modifiers: $4) }) { super.mouseDown(with: event) }
    }
    open override func mouseUp(with event: NSEvent) {
        if !pointer(event, { .up(x: $0, y: $1, w: $2, h: $3, modifiers: $4) }) { super.mouseUp(with: event) }
    }
    open override func mouseDragged(with event: NSEvent) {
        if !pointer(event, { .move(x: $0, y: $1, w: $2, h: $3, modifiers: $4) }) { super.mouseDragged(with: event) }
    }
    // (moves and the pointer's coming and going are told to the areas' owners, this view: they go no further)
    open override func mouseMoved(with event: NSEvent) {
        _ = pointer(event) { .move(x: $0, y: $1, w: $2, h: $3, modifiers: $4) }
    }
    open override func mouseEntered(with event: NSEvent) {}
    open override func mouseExited(with event: NSEvent) { host.handle(.leave(modifiers: held(event))) }
    open override func rightMouseDown(with event: NSEvent) {
        // (the part is told as the button comes up, as the host tells it)
        if !host.hasContext(at: convert(event.locationInWindow, from: nil)) { super.rightMouseDown(with: event) }
    }
    open override func rightMouseUp(with event: NSEvent) {
        // (an AppKit view's menu is up: this is the release of the press that asked for it)
        if host.hasMenu { return }
        if !pointer(event, { .context(x: $0, y: $1, w: $2, h: $3, modifiers: $4) }) { super.rightMouseUp(with: event) }
    }
    open override func scrollWheel(with event: NSEvent) {
        let used = pointer(event) {
            .wheel(x: $0, y: $1, w: $2, h: $3, dx: event.scrollingDeltaX, dy: event.scrollingDeltaY, modifiers: $4)
        }
        if !used { super.scrollWheel(with: event) }
    }

    open override func keyDown(with event: NSEvent) {
        let modifiers = held(event)
        var used = false
        if let key = _MacKeys.hostKey(event.keyCode) { used = host.handle(.key(key: key, modifiers: modifiers)) }
        if let text = typed(event, modifiers) { used = host.handle(.char(text: text, modifiers: modifiers)) || used }
        if !used { super.keyDown(with: event) }
    }

    /// The text a key typed: the keys that type nothing carry control characters, and Return, Tab and the arrows'
    /// private ones.
    private func typed(_ event: NSEvent, _ modifiers: SlotEvent.Modifiers) -> String? {
        guard !modifiers.ctrl, let text = event.characters,
            let first = text.unicodeScalars.first, first.value >= 32, first.value != 127,
            !(0xf700...0xf8ff).contains(first.value)
        else { return nil }
        return text
    }
    // MARK: AppKit view and responder surface

    open override var clipsToBounds: Bool {
        get { super.clipsToBounds }
        set { super.clipsToBounds = newValue }
    }
    open var firstBaselineOffsetFromTop: CGFloat { 0 }
    open var firstTextLineCenter: CGFloat? { nil }
    open var lastBaselineOffsetFromBottom: CGFloat { 0 }
    public var layerContentsRedrawPolicy: NSView.LayerContentsRedrawPolicy = .duringViewResize
    public var needsPanelToBecomeKey: Bool { false }
    public static var requiresConstraintBasedLayout: Bool { false }
    open var safeAreaRegions: SafeAreaRegions = .all
    open var sceneBridgingOptions: NSHostingSceneBridgingOptions = .all
    open var userInterfaceLayoutDirection: NSUserInterfaceLayoutDirection = .leftToRight

    open override var intrinsicContentSize: NSSize { host.idealSize() }
    public convenience init(coder: NSCoder, rootView: Content) {
        guard let application = AdapterFonts.latest else {
            preconditionFailure("NSHostingView: make the application first (AdapterFonts.application)")
        }
        self.init(host: ViewHost(application, view: rootView, size: .zero))
    }
    open func beginDocument() {}
    open func endDocument() {}
    open func didAddSubview(_ subview: NSView) {}
    open func willRemoveSubview(_ subview: NSView) {}
    open func didChangeValue(forKey key: String) {}
    open override func doCommand(by selector: Selector) { super.doCommand(by: selector) }
    open func insertText(_ insertString: Any) {}
    open override func keyUp(with event: NSEvent) { super.keyUp(with: event) }
    open override func layout() { super.layout() }
    open func makeTouchBar() -> NSTouchBar? { nil }
    open override func menu(for event: NSEvent) -> NSMenu? { super.menu(for: event) }
    open func observeValue(
        forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {}
    open func otherMouseDown(with event: NSEvent) {}
    open func otherMouseDragged(with event: NSEvent) {}
    open func otherMouseUp(with event: NSEvent) {}
    open func performKeyEquivalent(with event: NSEvent) -> Bool { false }
    open func prepareForReuse() {}
    open override func rightMouseDragged(with event: NSEvent) { super.rightMouseDragged(with: event) }
    open func shouldDelayWindowOrdering(for event: NSEvent) -> Bool { false }
    open func touchesBegan(with event: NSEvent) {}
    open func touchesCancelled(with event: NSEvent) {}
    open func touchesEnded(with event: NSEvent) {}
    open func touchesMoved(with event: NSEvent) {}
    open func updateConstraints() {}
    open func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool { true }
    open func validRequestor(
        forSendType sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?
    ) -> Any? { nil }
    open override func viewWillMove(toWindow newWindow: NSWindow?) { super.viewWillMove(toWindow: newWindow) }
    open override func viewWillStartLiveResize() { super.viewWillStartLiveResize() }
    open func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {}
    open func draggingSession(_ session: NSDraggingSession, movedTo screenPoint: NSPoint) {}
    open func draggingSession(
        _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation { .none }
    open func draggingSession(
        _ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation
    ) {}
    open func forwardingTarget(for aSelector: Selector!) -> Any? { nil }
    open func accessibilityChildren() -> [Any]? { nil }
    open func accessibilityChildrenInNavigationOrder() -> [any NSAccessibilityElementProtocol]? { nil }
    open var accessibilityFocusedUIElement: Any? { nil }
    open func accessibilityHitTest(_ point: NSPoint) -> Any? { nil }
    open func accessibilityRole() -> NSAccessibility.Role? { nil }
    open func accessibilitySubrole() -> NSAccessibility.Subrole? { nil }
    open func isAccessibilityElement() -> Bool { false }

}

/// An AppKit menu as the window's content draws menus: its items, a submenu's listed under its name.
@MainActor func menuItems(of menu: NSMenu, under: String = "") -> [MenuItem] {
    menu.items.flatMap { item -> [MenuItem] in
        if item.isHidden { return [] }
        if item.isSeparatorItem { return [MenuItem()] }
        if let submenu = item.submenu { return menuItems(of: submenu, under: under + item.title + " ▸ ") }
        return [
            MenuItem(
                title: under + item.title, selected: item.state == .on, enabled: item.isEnabled,
                action: { item._perform() })
        ]
    }
}

/// What can draw an AppKit menu over itself.
@MainActor protocol MenuShowing: NSView {
    func show(_ menu: NSMenu, at point: CGPoint, closed: @escaping @MainActor () -> Void)
}

extension NSHostingView: MenuShowing {
    func show(_ menu: NSMenu, at point: CGPoint, closed: @escaping @MainActor () -> Void) {
        takeKeysForMenu()
        host.show(menuItems(of: menu), at: point, closed: closed)
    }
}
