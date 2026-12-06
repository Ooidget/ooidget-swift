public import Foundation
@_exported public import OoidgetCoreGraphics

/// Seconds on a clock that only goes forward (since the system started), as Core Animation's.
// swift-format-ignore: AlwaysUseLowerCamelCase
public func CACurrentMediaTime() -> CFTimeInterval {
    var now = timespec()
    clock_gettime(CLOCK_MONOTONIC, &now)
    return Double(now.tv_sec) + Double(now.tv_nsec) / 1e9
}

/// Groups changes to layers. Each thread has its own nesting, as Core Animation's. Layers' changes are shown at once
/// (no implicit animations yet: tasks of A4 step 3c-2), so what a transaction changes is its completion block and the
/// values it holds for that work.
public final class CATransaction {
    private final class Level {
        var disableActions = false
        var duration: CFTimeInterval = 0.25
        var timing: CAMediaTimingFunction?
        /// Its own completion block (one: a second replaces it), and those of transactions ended inside it.
        var completion: (() -> Void)?
        var inner: [() -> Void] = []
    }

    private static let key = "OoidgetQuartzCore.CATransaction"

    /// This thread's open transactions, outermost first.
    private static var levels: [Level] {
        get { (Thread.current.threadDictionary[key] as? Box)?.levels ?? [] }
        set {
            if let box = Thread.current.threadDictionary[key] as? Box {
                box.levels = newValue
            } else {
                Thread.current.threadDictionary[key] = Box(newValue)
            }
        }
    }

    private final class Box {
        var levels: [Level]
        init(_ levels: [Level]) { self.levels = levels }
    }

    /// The innermost transaction, or the defaults where none is open.
    private static var current: Level { levels.last ?? Level() }

    public static func begin() {
        let level = Level()
        if let outer = levels.last {
            level.disableActions = outer.disableActions
            level.duration = outer.duration
            level.timing = outer.timing
        }
        levels.append(level)
    }

    /// Ends the innermost transaction. The outermost's end runs every completion block given in it, in order.
    public static func commit() {
        guard let ended = levels.popLast() else { return }
        let done = ended.inner + (ended.completion.map { [$0] } ?? [])
        if let outer = levels.last {
            outer.inner += done
        } else {
            for completion in done { completion() }
        }
    }

    /// Nothing waits to be shown: changes are drawn at the next frame of whatever shows the layers.
    public static func flush() {}

    public static func disableActions() -> Bool { current.disableActions }
    public static func setDisableActions(_ flag: Bool) { levels.last?.disableActions = flag }
    public static func animationDuration() -> CFTimeInterval { current.duration }
    public static func setAnimationDuration(_ duration: CFTimeInterval) { levels.last?.duration = duration }
    public static func animationTimingFunction() -> CAMediaTimingFunction? { current.timing }
    public static func setAnimationTimingFunction(_ function: CAMediaTimingFunction?) { levels.last?.timing = function }

    /// Run when the transaction's animations end: with none yet, as the outermost transaction ends. With none open, the
    /// implicit transaction's: on the main thread, once what runs now is done (Core Animation's ends with its run loop's
    /// turn); elsewhere, now.
    public static func setCompletionBlock(_ block: (() -> Void)?) {
        if let level = levels.last {
            level.completion = block
        } else if let block {
            guard Thread.isMainThread else { return block() }
            let later = Later(block)
            DispatchQueue.main.async { later.block() }
        }
    }
}

/// A curve from 0 to 1 over time. Kept with what asks for it; its values come with animations (step 3c-2).
public final class CAMediaTimingFunction {
    public let name: CAMediaTimingFunctionName?
    public let controlPoints: (Float, Float, Float, Float)

    public init(name: CAMediaTimingFunctionName) {
        self.name = name
        switch name {
        case .easeIn: controlPoints = (0.42, 0, 1, 1)
        case .easeOut: controlPoints = (0, 0, 0.58, 1)
        case .easeInEaseOut: controlPoints = (0.42, 0, 0.58, 1)
        case .default: controlPoints = (0.25, 0.1, 0.25, 1)
        default: controlPoints = (0, 0, 1, 1)
        }
    }

    public init(controlPoints c1x: Float, _ c1y: Float, _ c2x: Float, _ c2y: Float) {
        name = nil
        controlPoints = (c1x, c1y, c2x, c2y)
    }
}

public struct CAMediaTimingFunctionName: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let linear = Self(rawValue: "linear")
    public static let easeIn = Self(rawValue: "easeIn")
    public static let easeOut = Self(rawValue: "easeOut")
    public static let easeInEaseOut = Self(rawValue: "easeInEaseOut")
    public static let `default` = Self(rawValue: "default")
}

/// A block taken to the main queue from the main thread, where it was given.
private final class Later: @unchecked Sendable {
    let block: () -> Void
    init(_ block: @escaping () -> Void) { self.block = block }
}
