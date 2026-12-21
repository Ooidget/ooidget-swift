public import Foundation

/// A window: a tree of views, which of them has the keys, and the events given to them. What shows it on a screen is
/// the adapter's host (`_display`).
@MainActor open class NSWindow: NSResponder {
    public struct StyleMask: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let titled = StyleMask(rawValue: 1)
        public static let closable = StyleMask(rawValue: 2)
        public static let miniaturizable = StyleMask(rawValue: 4)
        public static let resizable = StyleMask(rawValue: 8)
        public static let utilityWindow = StyleMask(rawValue: 64)
    }
    public enum BackingStoreType: UInt, Sendable { case buffered = 2 }

    public static let willCloseNotification = Notification.Name("NSWindowWillCloseNotification")

    public var title = ""
    /// Its delegate, which also takes the actions nothing in the window takes (`NSApplication.sendAction`).
    public weak var delegate: (any NSWindowDelegate)?
    var _actionDelegate: NSObject? { delegate as? NSObject }
    public let styleMask: StyleMask
    public private(set) var isVisible = true
    package var _origin = CGPoint.zero
    public var contentMinSize = CGSize.zero
    public var contentMaxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
    public var minSize = CGSize.zero
    public var maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
    public var identifier: NSUserInterfaceItemIdentifier?
    /// What owns the window: a document's window has one with its document, none is made here.
    public weak var windowController: NSWindowController?
    /// A sheet the window shows: none is drawn by the host's windows.
    public var attachedSheet: NSWindow? { nil }
    public var isReleasedWhenClosed = true
    public var collectionBehavior: CollectionBehavior = []
    public var isMovableByWindowBackground = false
    public var frameAutosaveName = ""
    public var inLiveResize = false
    public var isMiniaturized = false
    public var occlusionState: OcclusionState = .visible
    public var initialFirstResponder: NSView?
    var titlebarAccessories: [NSTitlebarAccessoryViewController] = []
    func _show() {
        isVisible = true
        _askDisplay()
    }
    func _hide() { isVisible = false }
    public var isKeyWindow: Bool { isVisible }
    public var isMainWindow: Bool { isVisible }
    public var appearance: NSAppearance?
    public var effectiveAppearance: NSAppearance { appearance ?? ._light }
    package private(set) var _contentSize: CGSize
    public var frame: CGRect {
        get { CGRect(origin: _origin, size: _contentSize) }
        set { setFrame(newValue, display: true) }
    }
    /// The content view's: the window's size from its own corner.
    var _contentBounds: CGRect { CGRect(origin: .zero, size: _contentSize) }
    /// Told when the window may show something else now.
    public var _displayWanted: (() -> Void)?
    /// Told when the frame just made wants another of itself, as a view marked again as it was drawn does: at the display's
    /// pace, not at once, and not for ever. Without it `_displayWanted` is told.
    public var _displayAgain: (() -> Void)?
    /// Tells what it is given at each of the display's frames until what it gives back is called: for a view in which something
    /// moves. Nil where the window does not know them, as for one that is not shown.
    public var _scheduleFrames: ((@escaping @MainActor () -> Void) -> @MainActor () -> Void)?
    private var drawing = false
    /// A display asked for while the frame was drawn: the frame cannot show it.
    private var askedWhileDrawing = false
    /// The frames in a row that asked for another of themselves.
    private var askedAgain = 0
    /// Frames asked for in a row that are not a loop: more is a view that changes itself at every frame.
    private static var settleLimit: Int { 8 }
    /// The frames made, the one being made among them.
    private(set) var frames = 0
    /// The views marked while the frame under way was being made.
    private var marked: [NSView] = []
    /// The view a pressed button's events go to, wherever the pointer goes.
    private var pressed: NSView?
    private var rightPressed: NSView?
    /// The tracking areas the pointer is in.
    private var entered: [Tracked] = []
    private weak var responder: NSResponder?
    /// The popovers shown over the content, the last on top, and who had the keys before each.
    private var layers: [(view: PopoverLayer, before: NSResponder?)] = []

    /// Whether a transient popover is over the content: it has the keys, and the window's menus are not for them.
    public var _hasPopover: Bool {
        layers.contains { $0.view.popover.map { $0.behavior != .applicationDefined } ?? false }
    }

    func _present(_ layer: PopoverLayer, focus: NSView) {
        layers.append((layer, responder))
        layer.change(window: self) {}
        makeFirstResponder(focus)
        _askDisplay()
    }

    func _dismiss(_ layer: PopoverLayer) {
        guard let index = layers.firstIndex(where: { $0.view === layer }) else { return }
        let before = layers[index].before
        // (the keys go back only from a layer that had them; one above keeps them, and takes over who had them before)
        let hadKeys = responder == nil || (responder as? NSView)?.isDescendant(of: layer) == true
        layers.remove(at: index)
        if index < layers.count { layers[index].before = before }
        layer.change(window: nil) {}
        if hadKeys, (before as? NSView)?.window === self { makeFirstResponder(before) }
        _askDisplay()
    }

    public init(
        contentRect: CGRect, styleMask: StyleMask = [.titled, .closable, .resizable],
        backing: BackingStoreType = .buffered, defer deferred: Bool = false
    ) {
        _contentSize = contentRect.size
        self.styleMask = styleMask
        super.init()
        NSApplication.shared.opened(self)
    }

    public var contentView: NSView? {
        didSet {
            guard contentView !== oldValue else { return }
            oldValue?.change(window: nil) {}
            // (a view that is another's subview is taken from it, as AppKit does)
            contentView?.removeFromSuperview()
            contentView?.frame = _contentBounds
            contentView?.change(window: self) {}
            _askDisplay()
        }
    }

    public func setContentSize(_ size: CGSize) {
        guard size != _contentSize else { return }
        _contentSize = size
        contentView?.frame = _contentBounds
        // (a popover was placed for the old size: a transient one is closed, as a window's resizing closes it)
        for layer in layers where layer.view.popover?.behavior != .applicationDefined {
            layer.view.popover?.performClose(nil)
        }
        _askDisplay()
    }

    public func _askDisplay() {
        if drawing { askedWhileDrawing = true } else { _displayWanted?() }
    }

    /// A view marked to be drawn or laid out. While a frame is being made, whether it needs another is seen at its end.
    func _marked(_ view: NSView) {
        if drawing { marked.append(view) } else { _displayWanted?() }
    }

    /// A view whose size of its own changed: a view already drawn in the frame under way shows it in the next.
    func _invalidated(_ view: NSView) {
        if !drawing { _displayWanted?() } else if view.drawnFrame == frames { askedWhileDrawing = true }
    }

    /// The window as it is now, as a draw list. A view marked after the frame had drawn it asks for another.
    /// The pictures the last display's list names (`_CGPictures`): to be given to what shows it.
    public private(set) var _pictureNames: Set<String> = []

    public func _display() -> [UInt8] {
        drawing = true
        frames += 1
        let context = CGContext()
        NSAppearance.$_drawing.withValue(effectiveAppearance) {
            contentView?.layoutSubtreeIfNeeded()
            contentView?.render(into: context)
            for layer in layers {
                layer.view.layoutSubtreeIfNeeded()
                layer.view.render(into: context)
            }
        }
        context.finish()
        drawing = false
        let missed =
            askedWhileDrawing
            || marked.contains {
                $0.window === self && $0.drawnFrame == frames && ($0.needsDisplay || $0.needsLayout)
            }
        marked = []
        askedWhileDrawing = false
        askedAgain = missed ? askedAgain + 1 : 0
        if missed { askAgain() }
        _pictureNames = context.pictureNames
        return context.painter.bytes
    }

    /// Another frame, at the display's pace and no more than `settleLimit` in a row: a view that changes itself at every
    /// frame is said once, and then shows what it has.
    private func askAgain() {
        if askedAgain <= Self.settleLimit {
            (_displayAgain ?? _displayWanted)?()
        } else if askedAgain == Self.settleLimit + 1 {
            _Desktop._report("a view changes itself at every frame (a view marked or sized again as it is drawn)")
        }
    }

    package var _requestClose: (() -> Bool)?
    package var _beginDrag: (() -> Void)?
    package var _minimize: (() -> Void)?
    package var _zoom: (() -> Void)?

    /// Asks the window's owner whether it may close, as its close button does; then closes it.
    public func performClose(_ sender: Any?) { _ = _requestClose?() }
    /// The pointer moves the window by its title bar.
    public func beginWindowDrag() { _beginDrag?() }
    public func zoom(_ sender: Any?) { _zoom?() }

    public func close() {
        guard isVisible else { return }
        NotificationCenter.default.post(name: Self.willCloseNotification, object: self)
        isVisible = false
        // (its views are told they have no window: a hosted SwiftUI view ends its tasks)
        contentView?.change(window: nil) {}
        for layer in layers.reversed() { layer.view.popover?.close() }
        layers = []
        NSApplication.shared.closed(self)
    }

    // MARK: The keys

    /// Who has the keys: the window itself where no view does.
    public var firstResponder: NSResponder? { responder ?? self }

    @discardableResult public func makeFirstResponder(_ next: NSResponder?) -> Bool {
        let wanted = next === self ? nil : next
        guard wanted !== responder else { return true }
        if let current = responder, !current.resignFirstResponder() { return false }
        responder = nil
        guard let wanted else { return true }
        guard wanted.acceptsFirstResponder, wanted.becomeFirstResponder() else { return false }
        responder = wanted
        return true
    }

    /// A press under way will not end: nothing more of it is given.
    public func _cancelPress() {
        pressed = nil
        rightPressed = nil
    }

    /// A view going from the window takes nothing more from it.
    func _leaving(_ view: NSView) {
        func gone(_ other: NSResponder?) -> Bool { (other as? NSView)?.isDescendant(of: view) == true }
        if gone(responder) { responder = nil }
        if gone(pressed) { pressed = nil }
        if gone(rightPressed) { rightPressed = nil }
        // (what goes is not told that the pointer left it)
        entered.removeAll { gone($0.view) }
    }

    // MARK: Events

    private var keyTarget: NSResponder { responder ?? contentView ?? self }

    private func hit(_ event: NSEvent) -> NSView? {
        for layer in layers.reversed() {
            if let hit = layer.view.hitTest(event.locationInWindow) { return hit }
        }
        return contentView?.hitTest(event.locationInWindow)
    }

    public func sendEvent(_ event: NSEvent) {
        contentView?.layoutSubtreeIfNeeded()
        switch event.type {
        case .leftMouseDown:
            pressed = hit(event)
            if let pressed, pressed.acceptsFirstResponder { makeFirstResponder(pressed) }
            pressed?.mouseDown(with: event)
        case .leftMouseDragged:
            follow(event, to: event.locationInWindow, dragging: true)
            pressed?.mouseDragged(with: event)
        case .leftMouseUp:
            let target = pressed
            pressed = nil
            target?.mouseUp(with: event)
        case .rightMouseDown:
            rightPressed = hit(event)
            rightPressed?.rightMouseDown(with: event)
        case .rightMouseDragged:
            rightPressed?.rightMouseDragged(with: event)
        case .rightMouseUp:
            let target = rightPressed
            rightPressed = nil
            target?.rightMouseUp(with: event)
        case .mouseMoved: follow(event, to: event.locationInWindow)
        case .mouseExited: follow(event, to: nil)
        case .scrollWheel: hit(event)?.scrollWheel(with: event)
        // (with no view holding the keys, the content sees them all the same, and passes them on to the window: what
        //  a Mac finds as key equivalents in its views)
        case .keyDown:
            // Escape goes to what has the keys first, and comes up to the popover if unused; where the keys are not
            // in the popover at all, it closes it.
            if event.keyCode == 53, let top = layers.last?.view, top.popover?.behavior != .applicationDefined,
                (responder as? NSView)?.isDescendant(of: top) != true
            {
                top.popover?.performClose(nil)
                return
            }
            keyTarget.keyDown(with: event)
        case .keyUp: keyTarget.keyUp(with: event)
        case .flagsChanged: keyTarget.flagsChanged(with: event)
        case .mouseEntered: break
        default: break
        }
    }

    /// A tracking area and the view that holds it.
    struct Tracked {
        let area: NSTrackingArea
        let view: NSView

        func isSame(_ other: Tracked) -> Bool { area === other.area && view === other.view }
    }

    /// A move as the owner of an area that is entered or left is told of it.
    private func told(_ type: NSEvent.EventType, _ move: NSEvent) -> NSEvent {
        NSEvent(
            _type: type, window: self, location: move.locationInWindow, modifiers: move.modifierFlags,
            timestamp: move.timestamp)
    }

    /// The pointer is at `point`, or gone from the window: the owners of the areas it came into and left are told, and
    /// those that ask for moves get this one. While a button is held, only the areas that ask to follow a drag change.
    private func follow(_ event: NSEvent, to point: CGPoint?, dragging: Bool = false) {
        func follows(_ tracked: Tracked) -> Bool {
            !dragging || tracked.area.options.contains(.enabledDuringMouseDrag)
        }
        // (an area taken away is forgotten)
        entered.removeAll { held in !held.view.trackingAreas.contains { $0 === held.area } }
        var now: [Tracked] = []
        if let point {
            if let layer = layers.last(where: { $0.view.hitTest(point) != nil }) {
                layer.view.tracked(at: point, into: &now)
            } else {
                contentView?.tracked(at: point, into: &now)
            }
        }
        now.removeAll { !follows($0) }
        let left = entered.filter { held in follows(held) && !now.contains { $0.isSame(held) } }
        let came = now.filter { here in !entered.contains { $0.isSame(here) } }
        entered.removeAll { held in left.contains { $0.isSame(held) } }
        entered += came
        for tracked in left where tracked.area.options.contains(.mouseEnteredAndExited) {
            tracked.area.owner?.mouseExited(with: told(.mouseExited, event))
        }
        for tracked in came where tracked.area.options.contains(.mouseEnteredAndExited) {
            tracked.area.owner?.mouseEntered(with: told(.mouseEntered, event))
        }
        guard !dragging else { return }
        for tracked in now where tracked.area.options.contains(.mouseMoved) {
            tracked.area.owner?.mouseMoved(with: event)
        }
    }
}

/// The application: its windows, and every event on its way to one.
@MainActor open class NSApplication: NSResponder {
    public enum ActivationPolicy: Int, Sendable {
        case regular = 0
        case accessory = 1
        case prohibited = 2
    }
    public static let shared = NSApplication()
    public private(set) var windows: [NSWindow] = []
    public var appearance: NSAppearance?
    var _applicationIconImage: NSImage?
    public var isActive: Bool { true }
    public let dockTile = NSDockTile()
    private var policy = ActivationPolicy.regular
    public func activationPolicy() -> ActivationPolicy { policy }
    @discardableResult public func setActivationPolicy(_ policy: ActivationPolicy) -> Bool {
        self.policy = policy
        return true
    }
    /// Its delegate, last to be offered an action no responder took.
    public weak var delegate: (any NSApplicationDelegate)?
    var _actionDelegate: NSObject? { delegate as? NSObject }
    /// The window that has the keys: the last opened of those shown. (One host window has the keys at a time; which, the
    /// host does not say yet.)
    public var keyWindow: NSWindow? { windows.last { $0.isKeyWindow } }

    func opened(_ window: NSWindow) { windows.append(window) }
    func closed(_ window: NSWindow) { windows.removeAll { $0 === window } }

    public func sendEvent(_ event: NSEvent) {
        guard let kept = NSEvent.monitored(event) else { return }
        kept.window?.sendEvent(kept)
    }
}

/// What a window tells its delegate. Its methods come as the windows that call them do.
@MainActor public protocol NSWindowDelegate: AnyObject {}

/// What the application tells its delegate.
/// (`init()`: an app's delegate is made by its type, as `NSApplicationDelegateAdaptor` is given.)
@MainActor public protocol NSApplicationDelegate: AnyObject {
    init()
    /// Files the app is asked to open.
    func application(_ application: NSApplication, open urls: [URL])
}
extension NSApplicationDelegate {
    public func application(_ application: NSApplication, open urls: [URL]) {}
}

// swift-format-ignore: AlwaysUseLowerCamelCase
@MainActor public var NSApp: NSApplication! { .shared }

@MainActor public final class NSDockTile: NSObject {
    public var badgeLabel: String?
    public var contentView: NSView?
    public override init() { super.init() }
    public func display() {}
    public func displayIfNeeded() {}
}

/// What owns a window and the document it shows.
@MainActor open class NSWindowController: NSResponder {
    open weak var document: AnyObject?
    open var window: NSWindow?
    public override init() { super.init() }
    public init(window: NSWindow?) {
        self.window = window
        super.init()
    }
}
