public import Foundation

/// A name an interface item is known by.
public struct NSUserInterfaceItemIdentifier: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { rawValue = value }
}

/// A display. The host does not tell its screens yet: there is one, as large as `_Desktop.screenFrame` says (a common
/// laptop's by default), at `_Desktop.screenScale`.
@MainActor open class NSScreen: NSObject {
    public static let main: NSScreen? = NSScreen()
    public static var screens: [NSScreen] { main.map { [$0] } ?? [] }
    open var frame: CGRect { _Desktop.screenFrame }
    /// Without a menu bar or a dock: the Mac's is less by both.
    open var visibleFrame: CGRect { _Desktop.screenFrame }
    open var backingScaleFactor: CGFloat { _Desktop.screenScale }
}

extension _Desktop {
    public static var screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    public static var screenScale: CGFloat = 1
}

/// A shadow, for what is drawn after `set()` in the current context.
@MainActor open class NSShadow: NSObject {
    open var shadowOffset = CGSize.zero
    open var shadowBlurRadius: CGFloat = 0
    open var shadowColor: NSColor?

    open func set() {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.setShadow(offset: shadowOffset, blur: shadowBlurRadius, color: shadowColor?.cgColor)
    }
}

/// A window's place on the desktop and its other kinds of state that the host does not give yet are kept here and told
/// back: a frame set is the frame read, and what orders a window shows or hides it.
extension NSWindow {
    public struct CollectionBehavior: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let canJoinAllSpaces = CollectionBehavior(rawValue: 1)
        public static let moveToActiveSpace = CollectionBehavior(rawValue: 2)
        public static let fullScreenAuxiliary = CollectionBehavior(rawValue: 4)
        public static let fullScreenPrimary = CollectionBehavior(rawValue: 8)
    }
    public struct OcclusionState: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let visible = OcclusionState(rawValue: 2)
    }

    public static let didBecomeKeyNotification = Notification.Name("NSWindowDidBecomeKeyNotification")
    public static let didResignKeyNotification = Notification.Name("NSWindowDidResignKeyNotification")
    public static let didBecomeMainNotification = Notification.Name("NSWindowDidBecomeMainNotification")
    public static let didResignMainNotification = Notification.Name("NSWindowDidResignMainNotification")
    public static let didMiniaturizeNotification = Notification.Name("NSWindowDidMiniaturizeNotification")
    public static let didDeminiaturizeNotification = Notification.Name("NSWindowDidDeminiaturizeNotification")
    public static let didChangeOcclusionStateNotification = Notification.Name(
        "NSWindowDidChangeOcclusionStateNotification")

    /// A window has no frame of chrome here: the host draws its own, so a frame is its content's.
    public func frameRect(forContentRect rect: CGRect) -> CGRect { rect }
    public func contentRect(forFrameRect rect: CGRect) -> CGRect { rect }
    public var contentLayoutRect: CGRect { CGRect(origin: .zero, size: _contentSize) }
    public var screen: NSScreen? { NSScreen.main }
    public var backingScaleFactor: CGFloat { _Desktop.screenScale }

    public func setFrame(_ frame: CGRect, display: Bool) {
        _origin = frame.origin
        setContentSize(frame.size)
    }
    public func setFrame(_ frame: CGRect, display: Bool, animate: Bool) { setFrame(frame, display: display) }
    public func setFrameOrigin(_ origin: CGPoint) { _origin = origin }
    /// Y goes up on a desktop's: the top left is the frame's origin and its height.
    public func setFrameTopLeftPoint(_ point: CGPoint) {
        _origin = CGPoint(x: point.x, y: point.y - _contentSize.height)
    }
    public func center() {
        let area = NSScreen.main?.visibleFrame ?? .zero
        _origin = CGPoint(x: area.midX - _contentSize.width / 2, y: area.midY - _contentSize.height / 2)
    }

    private static var savedFrames: [String: CGRect] = [:]
    /// Kept for as long as the app runs.
    public func saveFrame(usingName name: String) { Self.savedFrames[name] = frame }
    @discardableResult public func setFrameUsingName(_ name: String) -> Bool {
        guard let saved = Self.savedFrames[name] else { return false }
        setFrame(saved, display: false)
        return true
    }
    @discardableResult public func setFrameAutosaveName(_ name: String) -> Bool {
        frameAutosaveName = name
        return setFrameUsingName(name)
    }

    public func orderFront(_ sender: Any?) { _show() }
    public func orderFrontRegardless() { _show() }
    public func makeKeyAndOrderFront(_ sender: Any?) { _show() }
    public func makeKey() { _show() }
    public func makeMain() {}
    public func orderOut(_ sender: Any?) { _hide() }
    public func miniaturize(_ sender: Any?) { isMiniaturized = true }
    public func deminiaturize(_ sender: Any?) { isMiniaturized = false }
    public func invalidateCursorRects(for view: NSView) {}
    public func disableCursorRects() {}
    public func enableCursorRects() {}
    public func addTitlebarAccessoryViewController(_ controller: NSTitlebarAccessoryViewController) {
        titlebarAccessories.append(controller)
    }
}

extension NSWindow.StyleMask {
    public static let borderless = NSWindow.StyleMask([])
    public static let fullSizeContentView = NSWindow.StyleMask(rawValue: 1 << 15)
}

/// A window that holds tools: it floats, and may leave when the app does.
@MainActor open class NSPanel: NSWindow {
    open var isFloatingPanel = false
    open var hidesOnDeactivate = false
    open var becomesKeyOnlyIfNeeded = false
    open var worksWhenModal = false
}

/// A part of a screen's interface with a view of its own: it loads it when asked for it.
@MainActor open class NSViewController: NSResponder {
    private var loaded: NSView?
    open var representedObject: Any?
    open var title: String?
    public private(set) var children: [NSViewController] = []
    public private(set) weak var parent: NSViewController?

    public override init() { super.init() }
    public init(nibName: String?, bundle: Bundle?) { super.init() }

    open var isViewLoaded: Bool { loaded != nil }
    open var view: NSView {
        get {
            loadViewIfNeeded()
            return loaded!
        }
        set {
            loaded = newValue
            newValue._controller = self
        }
    }
    open func loadView() { loaded = NSView(frame: .zero) }
    private var appeared = false
    package func _windowChanged(_ inWindow: Bool) {
        guard inWindow != appeared else { return }
        appeared = inWindow
        if inWindow {
            viewWillAppear()
            viewDidAppear()
        } else {
            viewWillDisappear()
            viewDidDisappear()
        }
    }
    open func loadViewIfNeeded() {
        guard loaded == nil else { return }
        loadView()
        if loaded == nil { loaded = NSView(frame: .zero) }
        loaded?._controller = self
        viewDidLoad()
    }
    open func viewDidLoad() {}
    open func viewWillAppear() {}
    open func viewDidAppear() {}
    open func viewWillDisappear() {}
    open func viewDidDisappear() {}
    open func viewWillLayout() {}
    open func viewDidLayout() {}

    open func addChild(_ child: NSViewController) {
        child.parent?.removeChildren(child)
        children.append(child)
        child.parent = self
    }
    open func insertChild(_ child: NSViewController, at index: Int) {
        addChild(child)
        children.removeAll { $0 === child }
        children.insert(child, at: min(max(index, 0), children.count))
    }
    open func removeFromParent() { parent?.removeChildren(self) }
    private func removeChildren(_ child: NSViewController) {
        children.removeAll { $0 === child }
        child.parent = nil
    }
}

/// A view a window shows in its title bar.
@MainActor open class NSTitlebarAccessoryViewController: NSViewController {
    public enum LayoutAttribute: Int, Sendable {
        case left = 1
        case right, bottom, top, leading, trailing
    }
    open var layoutAttribute = LayoutAttribute.right
}

/// A view that hangs from another's rect in a panel of its own.
@MainActor open class NSPopover: NSObject {
    public enum Behavior: Int, Sendable { case applicationDefined, transient, semitransient }
    open var behavior = Behavior.applicationDefined
    open var contentViewController: NSViewController?
    open var contentSize = CGSize.zero
    open var animates = true
    open private(set) var isShown = false
    open weak var delegate: AnyObject?

    /// Shown where the app puts popovers: nothing draws one in the window yet, so it is only marked shown.
    open func show(relativeTo rect: CGRect, of view: NSView, preferredEdge: NSRectEdge) {
        isShown = true
        _Desktop._report("an NSPopover is not drawn: shown only in name")
    }
    open func close() { isShown = false }
    open func performClose(_ sender: Any?) { close() }
}

public enum NSRectEdge: UInt, Sendable { case minX, minY, maxX, maxY }

/// A relation between sizes: only its constant and whether it is on are kept (no layout solves them).
@MainActor open class NSLayoutConstraint: NSObject {
    public struct Priority: RawRepresentable, Hashable, Comparable, Sendable, ExpressibleByFloatLiteral {
        public let rawValue: Float
        public init(rawValue: Float) { self.rawValue = rawValue }
        public init(_ rawValue: Float) { self.rawValue = rawValue }
        public init(floatLiteral value: Float) { rawValue = value }
        public static let required = Priority(1000)
        public static let defaultHigh = Priority(750)
        public static let defaultLow = Priority(250)
        public static func < (a: Priority, b: Priority) -> Bool { a.rawValue < b.rawValue }
    }
    open var constant: CGFloat { didSet { _view?.superview?.needsLayout = true } }
    open var priority = Priority.required
    open var isActive = false {
        didSet {
            guard isActive != oldValue, let view = _view else { return }
            if isActive {
                view._widthKeep = _isWidth ? self : view._widthKeep
            } else if view._widthKeep === self {
                view._widthKeep = nil
            }
            view.superview?.needsLayout = true
        }
    }
    /// The view whose size this keeps, and whether its width (else its height).
    package weak var _view: NSView?
    package var _isWidth = true
    public init(constant: CGFloat = 0) {
        self.constant = constant
        super.init()
    }
    open class func activate(_ constraints: [NSLayoutConstraint]) {
        for constraint in constraints { constraint.isActive = true }
    }
    open class func deactivate(_ constraints: [NSLayoutConstraint]) {
        for constraint in constraints { constraint.isActive = false }
    }
}
