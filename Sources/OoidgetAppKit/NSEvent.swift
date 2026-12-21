public import Foundation

/// Something the person did, as AppKit tells it. Built by the adapters from the host's input (`_InputTranslator`).
@MainActor public final class NSEvent {
    public enum EventType: UInt, Sendable {
        case leftMouseDown = 1
        case leftMouseUp, rightMouseDown, rightMouseUp, mouseMoved, leftMouseDragged
        case rightMouseDragged = 7
        case mouseEntered = 8
        case mouseExited, keyDown, keyUp, flagsChanged
        case rotate = 18
        case scrollWheel = 22
        case otherMouseDown = 25
        case otherMouseUp = 26
        case otherMouseDragged = 27
        case gesture = 29
        case magnify = 30
        case swipe = 31
        case pressure = 34
    }

    public struct EventTypeMask: OptionSet, Sendable {
        public let rawValue: UInt64
        public init(rawValue: UInt64) { self.rawValue = rawValue }
        public init(type: EventType) { rawValue = 1 << type.rawValue }
        public static let leftMouseDown = EventTypeMask(type: .leftMouseDown)
        public static let leftMouseUp = EventTypeMask(type: .leftMouseUp)
        public static let rightMouseDown = EventTypeMask(type: .rightMouseDown)
        public static let rightMouseUp = EventTypeMask(type: .rightMouseUp)
        public static let mouseMoved = EventTypeMask(type: .mouseMoved)
        public static let leftMouseDragged = EventTypeMask(type: .leftMouseDragged)
        public static let rightMouseDragged = EventTypeMask(type: .rightMouseDragged)
        public static let mouseEntered = EventTypeMask(type: .mouseEntered)
        public static let mouseExited = EventTypeMask(type: .mouseExited)
        public static let keyDown = EventTypeMask(type: .keyDown)
        public static let keyUp = EventTypeMask(type: .keyUp)
        public static let flagsChanged = EventTypeMask(type: .flagsChanged)
        public static let rotate = EventTypeMask(type: .rotate)
        public static let scrollWheel = EventTypeMask(type: .scrollWheel)
        public static let otherMouseDown = EventTypeMask(type: .otherMouseDown)
        public static let otherMouseUp = EventTypeMask(type: .otherMouseUp)
        public static let otherMouseDragged = EventTypeMask(type: .otherMouseDragged)
        public static let gesture = EventTypeMask(type: .gesture)
        public static let magnify = EventTypeMask(type: .magnify)
        public static let swipe = EventTypeMask(type: .swipe)
        public static let pressure = EventTypeMask(type: .pressure)
        public static let any = EventTypeMask(rawValue: .max)
    }

    public struct ModifierFlags: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let capsLock = ModifierFlags(rawValue: 1 << 16)
        public static let shift = ModifierFlags(rawValue: 1 << 17)
        public static let control = ModifierFlags(rawValue: 1 << 18)
        public static let option = ModifierFlags(rawValue: 1 << 19)
        public static let command = ModifierFlags(rawValue: 1 << 20)
        public static let deviceIndependentFlagsMask = ModifierFlags(rawValue: 0xffff_0000)
    }

    /// A trackpad's gesture; the host gives wheel notches, which have none.
    public struct Phase: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let began = Phase(rawValue: 1)
        public static let changed = Phase(rawValue: 4)
        public static let ended = Phase(rawValue: 8)
        public static let cancelled = Phase(rawValue: 16)
    }

    public let type: EventType
    public private(set) weak var window: NSWindow?
    public var trackingArea: NSTrackingArea?
    /// In the window's coordinates, from its bottom left.
    public let locationInWindow: CGPoint
    public let modifierFlags: ModifierFlags
    public let timestamp: TimeInterval
    public private(set) var clickCount = 0
    public private(set) var scrollingDeltaX: CGFloat = 0
    public private(set) var scrollingDeltaY: CGFloat = 0
    public var deltaX: CGFloat { scrollingDeltaX }
    public var deltaY: CGFloat { scrollingDeltaY }
    public var hasPreciseScrollingDeltas: Bool { false }
    public var phase: Phase { [] }
    public var momentumPhase: Phase { [] }
    /// A Mac's virtual key code; `noKey` for text that came with no key.
    public private(set) var keyCode: UInt16 = _MacKeys.noKey
    public private(set) var characters: String?
    public private(set) var charactersIgnoringModifiers: String?
    public var isARepeat: Bool { false }

    public init(
        _type: EventType, window: NSWindow?, location: CGPoint = .zero, modifiers: ModifierFlags = [],
        timestamp: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) {
        type = _type
        self.window = window
        locationInWindow = location
        modifierFlags = modifiers
        self.timestamp = timestamp
    }

    public func _clicked(_ count: Int) -> NSEvent {
        clickCount = count
        return self
    }

    public func _scrolled(x: CGFloat, y: CGFloat) -> NSEvent {
        scrollingDeltaX = x
        scrollingDeltaY = y
        return self
    }

    public func _typed(keyCode: UInt16, characters: String, ignoring: String? = nil) -> NSEvent {
        self.keyCode = keyCode
        self.characters = characters
        // (as AppKit's: Shift is not ignored, so a capital stays one)
        charactersIgnoringModifiers = ignoring ?? characters
        return self
    }

    // MARK: Monitors

    private struct Monitor {
        let mask: EventTypeMask
        let handler: (NSEvent) -> NSEvent?
    }
    private static var monitors: [Int: Monitor] = [:]
    private static var lastMonitor = 0

    /// `handler` sees the app's events of these types before they are delivered: it gives back the event to deliver, or
    /// nil to swallow it.
    public static func addLocalMonitorForEvents(
        matching mask: EventTypeMask, handler: @escaping (NSEvent) -> NSEvent?
    ) -> Any? {
        lastMonitor += 1
        monitors[lastMonitor] = Monitor(mask: mask, handler: handler)
        return lastMonitor
    }

    public static func removeMonitor(_ monitor: Any) {
        guard let number = monitor as? Int, monitors.removeValue(forKey: number) != nil else {
            return _Desktop._report("removeMonitor: not a monitor that is there")
        }
    }

    /// The event as the monitors leave it, asked in the order they were added.
    static func monitored(_ event: NSEvent) -> NSEvent? {
        var current = event
        for (_, monitor) in monitors.sorted(by: { $0.key < $1.key })
        where monitor.mask.contains(EventTypeMask(type: current.type)) {
            guard let next = monitor.handler(current) else { return nil }
            current = next
        }
        return current
    }
}

extension NSEvent {
    /// Gestures of a trackpad are not sent: their amounts are none.
    public var magnification: CGFloat { 0 }
    public var rotation: Float { 0 }
    /// Where the pointer is on the desktop: not told by the host.
    public static var mouseLocation: CGPoint { .zero }
}

extension NSAppearance {
    /// `body` with this appearance as the one drawing.
    public func performAsCurrentDrawingAppearance(_ body: () -> Void) {
        NSAppearance.$_drawing.withValue(self, operation: body)
    }
}

extension NSApplication {
    public static let didBecomeActiveNotification = Notification.Name("NSApplicationDidBecomeActiveNotification")
    public static let didResignActiveNotification = Notification.Name("NSApplicationDidResignActiveNotification")
    public static let didHideNotification = Notification.Name("NSApplicationDidHideNotification")
    public static let didUnhideNotification = Notification.Name("NSApplicationDidUnhideNotification")
    public static let willTerminateNotification = Notification.Name("NSApplicationWillTerminateNotification")
    public var isHidden: Bool { false }
    public var mainWindow: NSWindow? { keyWindow }
    public var effectiveAppearance: NSAppearance { appearance ?? ._light }
    public var applicationIconImage: NSImage? {
        get { _applicationIconImage }
        set { _applicationIconImage = newValue }
    }
    public func activate() {}
    public func activate(ignoringOtherApps flag: Bool) {}
    /// Told where the app can, and answered as declined: no dialog is drawn.
    @discardableResult public func presentError(_ error: Error) -> Bool {
        _Desktop._report("an error is not shown: \(error.localizedDescription)")
        return false
    }
}

extension NSWorkspace {
    public static let accessibilityDisplayOptionsDidChangeNotification = Notification.Name(
        "NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification")
    public var notificationCenter: NotificationCenter { Self.center }
    public var accessibilityDisplayShouldReduceMotion: Bool { false }
}
