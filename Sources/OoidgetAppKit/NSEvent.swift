public import Foundation

/// Something the person did, as AppKit tells it. Built by the adapters from the host's input (`_InputTranslator`).
@MainActor public final class NSEvent {
    public enum EventType: UInt, Sendable {
        case leftMouseDown = 1
        case leftMouseUp, rightMouseDown, rightMouseUp, mouseMoved, leftMouseDragged
        case mouseEntered = 8
        case mouseExited, keyDown, keyUp, flagsChanged
        case scrollWheel = 22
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
        public static let keyDown = EventTypeMask(type: .keyDown)
        public static let keyUp = EventTypeMask(type: .keyUp)
        public static let flagsChanged = EventTypeMask(type: .flagsChanged)
        public static let scrollWheel = EventTypeMask(type: .scrollWheel)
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
