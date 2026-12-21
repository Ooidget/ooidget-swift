import Foundation

/// How a change goes from the old value to the new: a timing curve over a duration, or a spring. The constants are
/// SwiftUI's, and are checked against its recorded curves (Tests/OoidgetDrawnUITests/Animations).
public struct Animation: Sendable, Hashable {
    enum Timing: Sendable, Hashable {
        /// A cubic Bézier from (0, 0) to (1, 1), over a duration.
        case curve(x1: Double, y1: Double, x2: Double, y2: Double, duration: Double)
        /// SwiftUI's spring by `response` and damping: a unit mass stepped in time (`FluidSpring`). A change made
        /// while it runs takes it over, with its speed.
        case spring(omega: Double, ratio: Double)
        /// `interpolatingSpring`: the same equation solved exactly. Changes made while it runs are added to it.
        case physical(omega: Double, ratio: Double, velocity: Double)
    }

    struct Repeat: Sendable, Hashable {
        /// Nil repeats for ever.
        var count: Int?
        var autoreverses: Bool
    }

    var timing: Timing
    /// The time the timing is asked for is `time * scale - offset`: what `speed` and `delay` add up to, in either order.
    private var scale = 1.0
    private var offset = 0.0
    private(set) var repeats: Repeat?

    init(timing: Timing) { self.timing = timing }

    func local(_ time: Double) -> Double { time * scale - offset }

    private static func curve(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ duration: Double) -> Animation {
        Animation(timing: .curve(x1: x1, y1: y1, x2: x2, y2: y2, duration: max(0, duration)))
    }

    /// A spring by its period without damping and its damping ratio.
    private static func spring(period: Double, ratio: Double) -> Animation {
        // (SwiftUI holds the stiffness to 45000, which a response of zero or less gives)
        let stiffest = 45000.0.squareRoot()
        let omega = period > 0 ? min(2 * .pi / period, stiffest) : stiffest
        return Animation(timing: .spring(omega: omega, ratio: max(ratio, 0)))
    }

    /// The damping ratio of a `bounce`: SwiftUI's `duration` and `bounce` are a response and a damping.
    private static func ratio(bounce: Double) -> Double {
        if bounce >= 0 { return 1 - min(bounce, 1) }
        return bounce > -1 ? 1 / (bounce + 1) : .greatestFiniteMagnitude
    }

    public static var `default`: Animation { spring }
    public static var linear: Animation { linear(duration: 0.35) }
    public static var easeIn: Animation { easeIn(duration: 0.35) }
    public static var easeOut: Animation { easeOut(duration: 0.35) }
    public static var easeInOut: Animation { easeInOut(duration: 0.35) }
    public static func linear(duration: TimeInterval) -> Animation { curve(0, 0, 1, 1, duration) }
    public static func easeIn(duration: TimeInterval) -> Animation { curve(0.42, 0, 1, 1, duration) }
    public static func easeOut(duration: TimeInterval) -> Animation { curve(0, 0, 0.58, 1, duration) }
    public static func easeInOut(duration: TimeInterval) -> Animation { curve(0.42, 0, 0.58, 1, duration) }
    public static func timingCurve(
        _ p1x: Double, _ p1y: Double, _ p2x: Double, _ p2y: Double, duration: TimeInterval = 0.35
    ) -> Animation { curve(p1x, p1y, p2x, p2y, duration) }

    public static var spring: Animation { spring(duration: 0.5) }
    public static var smooth: Animation { smooth(duration: 0.5) }
    public static var snappy: Animation { snappy(duration: 0.5) }
    public static var bouncy: Animation { bouncy(duration: 0.5) }
    public static var interactiveSpring: Animation { spring(period: 0.15, ratio: 0.85) }
    public static func smooth(duration: Double) -> Animation { spring(duration: duration) }
    public static func snappy(duration: Double) -> Animation { spring(duration: duration, bounce: 0.15) }
    public static func bouncy(duration: Double) -> Animation { spring(duration: duration, bounce: 0.3) }
    public static func spring(
        response: Double = 0.5, dampingFraction: Double = 0.825, blendDuration: TimeInterval = 0
    ) -> Animation {
        spring(period: response, ratio: dampingFraction)
    }
    public static func spring(
        duration: TimeInterval = 0.5, bounce: Double = 0, blendDuration: Double = 0
    ) -> Animation {
        spring(period: duration, ratio: ratio(bounce: bounce))
    }
    public static func interpolatingSpring(stiffness: Double, damping: Double) -> Animation {
        let stiffness = max(stiffness, 0.001)
        let omega = stiffness.squareRoot()
        return Animation(timing: .physical(omega: omega, ratio: max(damping, 0) / (2 * omega), velocity: 0))
    }

    public func delay(_ delay: TimeInterval) -> Animation {
        var copy = self
        copy.offset += delay * scale
        return copy
    }
    public func speed(_ speed: Double) -> Animation {
        var copy = self
        copy.scale *= max(speed, 0)
        return copy
    }
    public func repeatForever(autoreverses: Bool = true) -> Animation {
        var copy = self
        copy.repeats = Repeat(count: nil, autoreverses: autoreverses)
        return copy
    }
    public func repeatCount(_ count: Int, autoreverses: Bool = true) -> Animation {
        var copy = self
        copy.repeats = Repeat(count: max(count, 1), autoreverses: autoreverses)
        return copy
    }

    var repeatsForever: Bool { repeats != nil && repeats?.count == nil }

    /// A spring with nothing added to it: only such a one takes a running one over. One delayed, sped or repeated runs
    /// on top, as any other animation does.
    var takesOver: Bool {
        guard case .spring = timing else { return false }
        return repeats == nil && scale == 1 && offset == 0
    }
}
