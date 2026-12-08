import Foundation

/// One animation going on, from a change of `delta` made at `start`. It is asked at times that only go forward, as frames
/// are.
struct Run {
    let animation: Animation
    let start: Double
    private(set) var delta: [Double]
    private var fluid: FluidSpring?
    /// Where the pass of a repeating animation that is running began, and how many are over.
    private var passStart = 0.0
    private var passes = 0

    init(_ animation: Animation, delta: [Double], at start: Double) {
        self.animation = animation
        self.delta = delta
        self.start = start
        fluid = spring(size: animation.takesOver ? delta.count : 1)
    }

    /// A stepped spring at its start, for a spring's animation. Only one that takes over steps the value itself; one
    /// delayed, sped or repeated steps a way of 1, and is shared out as a curve's progress is.
    private func spring(size: Int) -> FluidSpring? {
        guard case .spring(let omega, let ratio) = animation.timing else { return nil }
        return FluidSpring(omega: omega, ratio: ratio, size: size)
    }

    var isSpring: Bool { animation.takesOver }

    /// A spring takes a further change in its stride: it keeps its place and its speed, and goes by the new animation's
    /// stiffness and damping.
    mutating func take(_ change: [Double], by animation: Animation) {
        guard case .spring(let omega, let ratio) = animation.timing else { return }
        fluid?.tune(omega: omega, ratio: ratio)
        for index in delta.indices { delta[index] += change[index] }
    }

    /// How far the value still is from this run's target at `now`, where the runs before it were `before` from theirs;
    /// nil once the animation is over.
    mutating func remaining(at now: Double, after before: [Double]) -> [Double]? {
        let time = animation.local(now - start)
        let way = zip(delta, before).map { $0 + $1 }
        if time <= 0 { return way }
        if animation.takesOver { return fluidRemaining(at: time)?.enumerated().map { $1 + before[$0] } }
        let done: Double?
        if let repeats = animation.repeats { done = pass(time, repeats) } else { done = progress(at: time) }
        return done.map { progress in way.map { $0 * (1 - progress) } }
    }

    private mutating func fluidRemaining(at time: Double) -> [Double]? {
        guard var spring = fluid else { return nil }
        spring.advance(to: time, goal: delta)
        fluid = spring
        return spring.isAtRest(goal: delta) ? nil : zip(delta, spring.position).map { $0 - $1 }
    }

    /// The share of the way done, `time` into one pass; nil once the pass is over.
    private mutating func progress(at time: Double) -> Double? {
        switch animation.timing {
        case .curve(let x1, let y1, let x2, let y2, let duration):
            return time > duration ? nil : Bezier.value(time / duration, x1, y1, x2, y2)
        case .physical(let omega, let ratio, let velocity):
            let length = Oscillator.duration(omega: omega, ratio: ratio)
            return time > length ? nil : 1 + Oscillator.distance(time, omega, ratio, velocity)
        case .spring:
            fluid?.advance(to: time, goal: [1])
            guard let spring = fluid, !spring.isAtRest(goal: [1]) else { return nil }
            return spring.position[0]
        }
    }

    /// A repeating animation. As SwiftUI's curves do, a pass ends on the first frame past its end, which shows that end,
    /// and the next starts there.
    private mutating func pass(_ time: Double, _ repeats: Animation.Repeat) -> Double? {
        // (a pass of no length would start again at every frame)
        if case .curve(_, _, _, _, let duration) = animation.timing, duration <= 0 { return nil }
        let backward = repeats.autoreverses && passes % 2 == 1
        // (a pass backward is the pass forward's value turned over, not its time)
        if let done = progress(at: time - passStart) { return backward ? 1 - done : done }
        passStart = time
        passes += 1
        if let count = repeats.count, passes >= count { return nil }
        fluid = spring(size: 1)
        return backward ? 0 : 1
    }
}

/// SwiftUI's spring: a unit mass on a spring, stepped at 300 a second by velocity Verlet, from rest at 0 toward a goal.
struct FluidSpring {
    private static let step = 1.0 / 300
    private var stiffness: Double
    private var damping: Double
    private(set) var position: [Double]
    private var velocity: [Double]
    private var acceleration: [Double]
    private var clock = 0.0

    init(omega: Double, ratio: Double, size: Int) {
        stiffness = omega * omega
        damping = 2 * ratio * omega
        position = .init(repeating: 0, count: size)
        velocity = position
        acceleration = position
    }

    mutating func tune(omega: Double, ratio: Double) {
        stiffness = omega * omega
        damping = 2 * ratio * omega
    }

    mutating func advance(to time: Double, goal: [Double]) {
        // (after a stall one frame of motion, not the whole of it)
        if time - clock > 1 { clock = time - 1.0 / 60 }
        let half = Self.step / 2
        while clock < time {
            for index in position.indices {
                let halfway = velocity[index] + acceleration[index] * half
                position[index] += halfway * Self.step
                acceleration[index] = stiffness * (goal[index] - position[index]) - damping * halfway
                velocity[index] = halfway + acceleration[index] * half
            }
            clock += Self.step
        }
    }

    /// Slow enough, pushed little enough, and within a hundredth of the way.
    func isAtRest(goal: [Double]) -> Bool {
        func squared(_ values: [Double]) -> Double { values.reduce(0) { $0 + $1 * $1 } }
        let limit = 0.06 * 0.06
        guard clock > 0, squared(velocity) <= limit, squared(acceleration) <= limit else { return false }
        let way = squared(goal)
        return way == 0 || squared(zip(goal, position).map { $0 - $1 }) <= 0.0001 * way
    }
}

/// The equation of a damped spring, solved.
enum Oscillator {
    /// The distance from rest, `time` after leaving a distance of -1 at `velocity`.
    static func distance(_ time: Double, _ omega: Double, _ ratio: Double, _ velocity: Double) -> Double {
        if abs(ratio - 1) < 1e-6 { return exp(-omega * time) * (-1 + (velocity - omega) * time) }
        if ratio < 1 {
            let damped = omega * (1 - ratio * ratio).squareRoot()
            let decay = exp(-ratio * omega * time)
            return decay * (-cos(damped * time) + (velocity - ratio * omega) / damped * sin(damped * time))
        }
        let root = (ratio * ratio - 1).squareRoot()
        let (slow, fast) = (-omega * (ratio - root), -omega * (ratio + root))
        let first = (velocity + fast) / (slow - fast)
        return first * exp(slow * time) + (-1 - first) * exp(fast * time)
    }

    /// When it is within a millionth of rest; a spring with no damping is let go after ten seconds.
    static func duration(omega: Double, ratio: Double) -> Double {
        let slowest = ratio > 1 ? omega * (ratio - (ratio * ratio - 1).squareRoot()) : omega * ratio
        // (`(1 + x)·e^-x` is a millionth at 16.7)
        return slowest > 0 ? min(16.7 / slowest, 10) : 10
    }
}

enum Bezier {
    /// How close the curve's x is brought to the one asked, and the step the answer is rounded to, as SwiftUI does both.
    private static let tolerance = 1.0 / 1_048_576

    /// The y of the curve where its x is `x`.
    static func value(_ x: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
        let y = point(parameter(min(max(x, 0), 1), x1, x2), y1, y2)
        return (y / tolerance).rounded() * tolerance
    }

    private static func point(_ u: Double, _ a: Double, _ b: Double) -> Double {
        let v = 1 - u
        return 3 * v * v * u * a + 3 * v * u * u * b + u * u * u
    }

    private static func slope(_ u: Double, _ a: Double, _ b: Double) -> Double {
        let v = 1 - u
        return 3 * v * v * a + 6 * v * u * (b - a) + 3 * u * u * (1 - b)
    }

    /// Where along the curve its x is `x`: Newton's method, and halving where that does not arrive. (With control
    /// points outside 0 to 1 the curve's x may turn back; this finds one of the places.)
    private static func parameter(_ x: Double, _ x1: Double, _ x2: Double) -> Double {
        var u = x
        for _ in 0..<7 {
            let off = point(u, x1, x2) - x
            if abs(off) < tolerance { return u }
            let rate = slope(u, x1, x2)
            if abs(rate) < tolerance { break }
            u -= off / rate
        }
        // (the curve runs from 0 to 1, so there is a crossing between the ends)
        var (low, high) = (0.0, 1.0)
        u = x
        for _ in 0..<1024 {
            let off = point(u, x1, x2) - x
            if abs(off) < tolerance { break }
            if off < 0 { low = u } else { high = u }
            u = (low + high) / 2
        }
        return u
    }
}
