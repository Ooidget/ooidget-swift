import Foundation

/// A spring's motion: how long it takes, how it bounces, and where it is at a time.
public struct Spring: Hashable, Sendable {
    public var mass: Double
    public var stiffness: Double
    public var damping: Double
    public var allowOverDamping: Bool

    public init(mass: Double = 1, stiffness: Double, damping: Double, allowOverDamping: Bool = false) {
        self.mass = max(mass, 0.001)
        self.stiffness = max(stiffness, 0.001)
        self.damping = max(damping, 0)
        self.allowOverDamping = allowOverDamping
    }
    public init(duration: TimeInterval = 0.5, bounce: Double = 0) {
        self.init(response: duration, dampingRatio: bounce >= 0 ? 1 - min(bounce, 1) : 1 - bounce)
    }
    public init(response: Double, dampingRatio: Double) {
        let omega = 2 * .pi / max(response, 0.001)
        let ratio = dampingRatio
        let damping = 2 * ratio * omega
        self.init(mass: 1, stiffness: omega * omega, damping: damping, allowOverDamping: ratio >= 1)
    }
    public init(settlingDuration: TimeInterval, dampingRatio: Double, epsilon: Double = 0.001) {
        let ratio = max(dampingRatio, 0.001)
        let omega = max(1, abs(log(epsilon)) / (ratio * max(settlingDuration, 0.001)))
        self.init(mass: 1, stiffness: omega * omega, damping: 2 * ratio * omega, allowOverDamping: true)
    }

    public var response: Double {
        let ratio = dampingRatio
        let omega = stiffness.squareRoot()
        return ratio < 1 ? 2 * .pi / (omega * (1 - ratio * ratio).squareRoot()) : 2 * .pi / omega
    }
    public var dampingRatio: Double { damping / (2 * (mass * stiffness).squareRoot()) }
    public var duration: TimeInterval { 2 * .pi / stiffness.squareRoot() }
    public var bounce: Double {
        let ratio = dampingRatio
        return ratio < 1 ? 1 - ratio : -(ratio - 1)
    }
    public var settlingDuration: TimeInterval {
        let ratio = max(dampingRatio, 0.001)
        return abs(log(0.001)) / (ratio * stiffness.squareRoot())
    }

    public static var bouncy: Spring { bouncy() }
    public static func bouncy(duration: TimeInterval = 0.5, extraBounce: Double = 0) -> Spring {
        Spring(duration: duration, bounce: 0.3 + extraBounce)
    }
    public static var smooth: Spring { smooth() }
    public static func smooth(duration: TimeInterval = 0.5, extraBounce: Double = 0) -> Spring {
        Spring(duration: duration, bounce: extraBounce)
    }
    public static var snappy: Spring { snappy() }
    public static func snappy(duration: TimeInterval = 0.5, extraBounce: Double = 0) -> Spring {
        Spring(duration: duration, bounce: 0.15 + extraBounce)
    }

    public func value(target: Double, initialVelocity: Double, time: TimeInterval) -> Double {
        target - displacement(initial: target, velocity: initialVelocity, time: time)
    }
    public func value(fromValue: Double, toValue: Double, initialVelocity: Double, time: TimeInterval) -> Double {
        let delta = toValue - fromValue
        return toValue - displacement(initial: delta, velocity: initialVelocity, time: time)
    }
    public func velocity(target: Double, initialVelocity: Double, time: TimeInterval) -> Double {
        velocity(initial: target, initialVelocity: initialVelocity, time: time)
    }
    public func velocity(fromValue: Double, toValue: Double, initialVelocity: Double, time: TimeInterval) -> Double {
        -velocity(initial: toValue - fromValue, initialVelocity: initialVelocity, time: time)
    }
    private func displacement(initial: Double, velocity: Double, time: TimeInterval) -> Double {
        let ratio = dampingRatio
        let omega = stiffness.squareRoot() / mass.squareRoot()
        if ratio < 1 {
            let damped = omega * (1 - ratio * ratio).squareRoot()
            return exp(-ratio * omega * time)
                * (initial * cos(damped * time) + ((velocity + ratio * omega * initial) / damped) * sin(damped * time))
        }
        return (initial + (velocity + omega * initial) * time) * exp(-omega * time)
    }
    private func velocity(initial: Double, initialVelocity: Double, time: TimeInterval) -> Double {
        let step = 1e-5
        let a = displacement(initial: initial, velocity: initialVelocity, time: time)
        let b = displacement(initial: initial, velocity: initialVelocity, time: time + step)
        return (b - a) / step
    }
    public func settlingDuration(target: Double, initialVelocity: Double, epsilon: Double = 0.001) -> TimeInterval {
        let omega = stiffness.squareRoot()
        let ratio = max(dampingRatio, 0.001)
        return max(0, abs(log(epsilon)) / (ratio * omega))
    }
    public func settlingDuration(
        fromValue: Double, toValue: Double, initialVelocity: Double, epsilon: Double = 0.001
    ) -> TimeInterval {
        settlingDuration(target: toValue - fromValue, initialVelocity: initialVelocity, epsilon: epsilon)
    }
    public func force(
        target: Double, position: Double, velocity: Double
    ) -> Double {
        -stiffness * (position - target) - damping * velocity
    }
    public func force(
        fromValue: Double, toValue: Double, position: Double, velocity: Double
    ) -> Double {
        force(target: toValue - fromValue, position: position, velocity: velocity)
    }
    public func update(value: inout Double, velocity: inout Double, target: Double, deltaTime: TimeInterval) {
        let acceleration = force(target: target, position: value, velocity: velocity) / mass
        velocity += acceleration * deltaTime
        value += velocity * deltaTime
    }
}

extension Animation {
    /// The animation a spring describes.
    public static func spring(_ spring: Spring, blendDuration: Double = 0) -> Animation {
        Animation.spring(duration: spring.response, bounce: spring.bounce)
    }
}
