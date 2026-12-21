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

    private func scaled<V: VectorArithmetic>(_ value: V, by factor: Double) -> V {
        var copy = value
        copy.scale(by: factor)
        return copy
    }
    public func value<V: VectorArithmetic>(
        target: V, initialVelocity: V = .zero, time: TimeInterval
    ) -> V {
        target - displacement(initial: target, velocity: initialVelocity, time: time)
    }
    public func value<V: Animatable>(
        fromValue: V, toValue: V, initialVelocity: V, time: TimeInterval
    ) -> V {
        let delta = toValue.animatableData - fromValue.animatableData
        var result = toValue
        result.animatableData =
            fromValue.animatableData
            + value(target: delta, initialVelocity: initialVelocity.animatableData, time: time)
        return result
    }
    public func velocity<V: VectorArithmetic>(
        target: V, initialVelocity: V = .zero, time: TimeInterval
    ) -> V {
        scaled(velocity(initial: target, initialVelocity: initialVelocity, time: time), by: -1)
    }
    public func velocity<V: Animatable>(
        fromValue: V, toValue: V, initialVelocity: V, time: TimeInterval
    ) -> V {
        let delta = toValue.animatableData - fromValue.animatableData
        var result = toValue
        result.animatableData = velocity(
            target: delta, initialVelocity: initialVelocity.animatableData, time: time)
        return result
    }
    private func displacement<V: VectorArithmetic>(
        initial: V, velocity: V, time: TimeInterval
    ) -> V {
        let ratio = dampingRatio
        let omega = stiffness.squareRoot() / mass.squareRoot()
        if ratio < 1 {
            let damped = omega * (1 - ratio * ratio).squareRoot()
            let decay = exp(-ratio * omega * time)
            let cosine = scaled(initial, by: cos(damped * time))
            var linear = velocity
            linear += scaled(initial, by: ratio * omega)
            let sine = scaled(linear, by: sin(damped * time) / damped)
            return scaled(cosine + sine, by: decay)
        }
        let decay = exp(-omega * time)
        var linear = velocity
        linear += scaled(initial, by: omega)
        return scaled(initial + scaled(linear, by: time), by: decay)
    }
    private func velocity<V: VectorArithmetic>(
        initial: V, initialVelocity: V, time: TimeInterval
    ) -> V {
        let step = 1e-5
        let a = displacement(initial: initial, velocity: initialVelocity, time: time)
        let b = displacement(initial: initial, velocity: initialVelocity, time: time + step)
        return scaled(b - a, by: 1 / step)
    }
    public func settlingDuration<V: VectorArithmetic>(
        target: V, initialVelocity: V = .zero, epsilon: Double
    ) -> TimeInterval {
        let omega = stiffness.squareRoot()
        let ratio = max(dampingRatio, 0.001)
        return max(0, abs(log(epsilon)) / (ratio * omega))
    }
    public func settlingDuration<V: Animatable>(
        fromValue: V, toValue: V, initialVelocity: V, epsilon: Double
    ) -> TimeInterval {
        settlingDuration(
            target: toValue.animatableData - fromValue.animatableData,
            initialVelocity: initialVelocity.animatableData, epsilon: epsilon)
    }
    public func force<V: VectorArithmetic>(
        target: V, position: V, velocity: V
    ) -> V {
        var result = target - position
        result.scale(by: stiffness)
        var damped = velocity
        damped.scale(by: damping)
        return result - damped
    }
    public func force<V: Animatable>(
        fromValue: V, toValue: V, position: V, velocity: V
    ) -> V {
        let target = toValue.animatableData - fromValue.animatableData
        var result = position
        result.animatableData = force(
            target: target, position: position.animatableData, velocity: velocity.animatableData)
        return result
    }
    public func update<V: VectorArithmetic>(
        value: inout V, velocity: inout V, target: V, deltaTime: TimeInterval
    ) {
        let acceleration = scaled(
            force(target: target, position: value, velocity: velocity), by: deltaTime / mass)
        velocity += acceleration
        value += scaled(velocity, by: deltaTime)
    }
}

extension Animation {
    /// The animation a spring describes.
    public static func spring(_ spring: Spring, blendDuration: TimeInterval = 0) -> Animation {
        Animation.spring(duration: spring.response, bounce: spring.bounce)
    }
}
