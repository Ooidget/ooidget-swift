public import Foundation
public import OoidgetQuartzCore

extension _Desktop {
    /// Calls `tick` every `ms` milliseconds on the main thread until the function it gives back is called: the window's
    /// loop serves it where there is one (`SceneWindow` sets this), else Foundation's timer does.
    public static var scheduleFrames: (@MainActor (Int, @escaping @MainActor () -> Void) -> (@MainActor () -> Void))?
}

public struct CAFrameRateRange: Equatable, Sendable {
    public var minimum: Float
    public var maximum: Float
    public var preferred: Float?
    public init(minimum: Float, maximum: Float, preferred: Float? = nil) {
        self.minimum = minimum
        self.maximum = maximum
        self.preferred = preferred
    }
    public static let `default` = CAFrameRateRange(minimum: 30, maximum: 120)
}

/// A timer that ticks with the display: here at about 60 Hz while it is not paused, for a view's frames. A paused link
/// has no timer, so a window that is still costs nothing.
@MainActor open class CADisplayLink: NSObject {
    /// Kept alive until the link is invalidated, as Apple's keeps its target (apps pass an object made for it).
    private var target: AnyObject?
    /// The view it was made by: drawn again after each tick, as what the tick changes in its layers does not ask.
    weak var view: NSView?
    private let selector: Selector
    private var cancel: (@MainActor () -> Void)?
    private var added = false
    private var invalidated = false

    open private(set) var timestamp: CFTimeInterval = 0
    open private(set) var targetTimestamp: CFTimeInterval = 0
    open private(set) var duration: CFTimeInterval = 1.0 / 60
    open var preferredFrameRateRange = CAFrameRateRange.default
    open var preferredFramesPerSecond = 0
    open var isPaused = false {
        didSet {
            guard isPaused != oldValue else { return }
            if isPaused { stop() } else { start() }
        }
    }

    public init(target: Any, selector: Selector) {
        self.target = target as AnyObject
        self.selector = selector
        super.init()
    }

    open func add(to runloop: RunLoop, forMode mode: RunLoop.Mode) {
        added = true
        start()
    }
    open func remove(from runloop: RunLoop, forMode mode: RunLoop.Mode) {
        added = false
        stop()
    }
    isolated deinit { cancel?() }

    open func invalidate() {
        target = nil
        invalidated = true
        added = false
        stop()
    }

    private func start() {
        guard added, !isPaused, !invalidated, cancel == nil else { return }
        timestamp = CACurrentMediaTime()
        let tick: @MainActor () -> Void = { [weak self] in self?.tick() }
        if let schedule = _Desktop.scheduleFrames {
            cancel = schedule(16, tick)
        } else {
            let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { _ in
                MainActor.assumeIsolated { tick() }
            }
            cancel = { timer.invalidate() }
        }
    }

    private func stop() {
        cancel?()
        cancel = nil
    }

    private func tick() {
        let now = CACurrentMediaTime()
        duration = max(now - timestamp, 1.0 / 240)
        timestamp = now
        targetTimestamp = now + duration
        guard let target else { return invalidate() }
        _ = _send(target, selector, with: self)
        view?.needsDisplay = true
    }
}

extension NSView {
    /// A display link that calls the target's method with each frame of the display this view is on.
    public func displayLink(target: Any, selector: Selector) -> CADisplayLink {
        let link = CADisplayLink(target: target, selector: selector)
        link.view = self
        return link
    }
}
