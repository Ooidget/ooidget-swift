import Foundation
import Testing

@testable import OoidgetDrawnUI

// SwiftUI's own animations, recorded on macOS 27.2.1 (Animations/*.json, made by tango's tasks/mac/anim-probe), beside
// ours. `exact` is Apple's `Animation.animate` asked at fixed times; `live` is what it gave an animatable view, at the
// times it said; `r6` is an earlier recording timed from the call, so its start is up to a frame off.

/// A hundredth of the way, everywhere.
private let allowed = 0.01

private let named: [String: Animation] = [
    "default": .default, "linear": .linear, "easeIn": .easeIn, "easeOut": .easeOut, "easeInOut": .easeInOut,
    "spring": .spring, "smooth": .smooth, "snappy": .snappy, "bouncy": .bouncy,
    "interactiveSpring": .interactiveSpring,
    "easeOut(0.12)": .easeOut(duration: 0.12), "easeOut(0.14)": .easeOut(duration: 0.14),
    "easeOut(0.15)": .easeOut(duration: 0.15), "easeOut(0.16)": .easeOut(duration: 0.16),
    "easeOut(0.22)": .easeOut(duration: 0.22), "easeInOut(0.2)": .easeInOut(duration: 0.2),
    "easeInOut(0.55)": .easeInOut(duration: 0.55),
    "snappy(0.18)": .snappy(duration: 0.18), "snappy(0.2)": .snappy(duration: 0.2),
    "snappy(0.22)": .snappy(duration: 0.22), "snappy(0.25)": .snappy(duration: 0.25),
    "snappy(0.28)": .snappy(duration: 0.28),
    "spring(0.25,0.8)": .spring(response: 0.25, dampingFraction: 0.8),
    "spring(0.28,0.78)": .spring(response: 0.28, dampingFraction: 0.78),
    "spring(0.34,0.8)": .spring(response: 0.34, dampingFraction: 0.8),
    "spring(0.34,0.84)": .spring(response: 0.34, dampingFraction: 0.84),
    "spring(0.4,0.84)": .spring(response: 0.40, dampingFraction: 0.84),
    "spring(0.42,0.82)": .spring(response: 0.42, dampingFraction: 0.82),
    "spring(0.44,0.82)": .spring(response: 0.44, dampingFraction: 0.82),
    "spring(0.46,0.82)": .spring(response: 0.46, dampingFraction: 0.82),
    "spring(0.72,0.86)": .spring(response: 0.72, dampingFraction: 0.86),
    "linear(1.8).repeatForever": .linear(duration: 1.8).repeatForever(autoreverses: false),
    "spring(0.5,0.5)": .spring(response: 0.5, dampingFraction: 0.5),
    "spring(0.5,1)": .spring(response: 0.5, dampingFraction: 1),
    "spring(0.5,1.5)": .spring(response: 0.5, dampingFraction: 1.5),
    "spring(duration:0.5,bounce:0.3)": .spring(duration: 0.5, bounce: 0.3),
    "spring(duration:0.4,bounce:-0.2)": .spring(duration: 0.4, bounce: -0.2),
    "smooth(0.3)": .smooth(duration: 0.3), "bouncy(0.4)": .bouncy(duration: 0.4),
    "interpolatingSpring(170,15)": .interpolatingSpring(stiffness: 170, damping: 15),
    "interpolatingSpring(300,30)": .interpolatingSpring(stiffness: 300, damping: 30),
    "interpolatingSpring(100,20)": .interpolatingSpring(stiffness: 100, damping: 20),
    "linear(0.3)": .linear(duration: 0.3), "easeIn(0.3)": .easeIn(duration: 0.3),
    "timingCurve(0.2,0.8,0.2,1,0.3)": .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3),
    "easeOut(0.2).delay(0.1)": .easeOut(duration: 0.2).delay(0.1),
    "easeInOut(0.4).speed(2)": .easeInOut(duration: 0.4).speed(2),
    "linear(0.2).repeatCount(3)": .linear(duration: 0.2).repeatCount(3),
    "easeIn(0.2).repeatForever": .easeIn(duration: 0.2).repeatForever(),
]

private struct Curves: Decodable {
    struct Retarget: Decodable {
        let plan: [Step]
        let samples: [[Double]]
        enum CodingKeys: String, CodingKey {
            case plan = "plan [asked, started, target, animation]"
            case samples
        }
    }
    struct Step: Decodable {
        let asked, started, target: Double
        let animation: String
        init(from decoder: any Decoder) throws {
            var values = try decoder.unkeyedContainer()
            asked = try values.decode(Double.self)
            started = try values.decode(Double.self)
            target = try values.decode(Double.self)
            animation = try values.decode(String.self)
        }
    }
    let exact: [String: [[Double]]]
    let retargets: [String: Retarget]
}

private struct Sampled: Decodable {
    let live: [String: [[Double]]]
    let r6: [String: [[Double]]]
}

func recording<Value: Decodable>(_ name: String, _ type: Value.Type) throws -> Value {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Animations"))
    return try JSONDecoder().decode(type, from: Data(contentsOf: url))
}

/// The furthest our run is from the samples, asked for them in turn as SwiftUI was, `shift` seconds later than they say.
/// The recordings' times are written to five places. A spring steps at whole 300ths of a second, so a time that falls
/// on a step is taken to either side of it: the grid's are said again in whole 120ths, the others' two ways.
private func furthest(_ animation: Animation, _ samples: [[Double]], grid: Bool = false, shift: Double = 0) -> Double {
    func errors(_ off: Double) -> [Double] {
        var run = Run(animation, delta: [1], at: 0)
        var over = false
        return samples.map { sample in
            let time = grid ? (sample[0] * 120).rounded() / 120 : sample[0]
            let left = over ? nil : run.remaining(at: time + shift + off, after: [0])
            over = left == nil
            return abs(1 - (left?[0] ?? 0) - sample[1])
        }
    }
    if grid { return errors(0).max() ?? 0 }
    return zip(errors(-0.000_006), errors(0.000_006)).map { min($0, $1) }.max() ?? 0
}

/// The furthest a value changed as `retarget` says is from what SwiftUI gave, each later change made `earlier` than the
/// clock says it was asked.
private func furthest(_ retarget: Curves.Retarget, earlier: Double) throws -> Double {
    var motion = Motion([0])
    var made = 0
    var worst = 0.0
    for sample in retarget.samples {
        while made < retarget.plan.count {
            let step = retarget.plan[made]
            let at = made == 0 ? 0 : step.started > 0.001 ? step.started : step.asked - earlier
            guard sample[0] >= at else { break }
            motion.go(to: [step.target], by: try #require(named[step.animation]), at: at)
            made += 1
        }
        worst = max(worst, abs(motion.value(at: sample[0])[0] - sample[1]))
    }
    #expect(made == retarget.plan.count)
    return worst
}

@Suite @MainActor struct AnimationCurveTests {
    @Test func everyRecordingHasItsAnimation() throws {
        #expect(Set(try recording("curves", Curves.self).exact.keys) == Set(named.keys))
        let sampled = try recording("sampled", Sampled.self)
        #expect(Set(sampled.live.keys) == Set(named.keys))
        #expect(sampled.r6.count == 10)
    }

    @Test(arguments: named.keys.sorted()) func followsApplesCurve(name: String) throws {
        let animation = try #require(named[name])
        let exact = try #require(try recording("curves", Curves.self).exact[name])
        let live = try #require(try recording("sampled", Sampled.self).live[name])
        let onGrid = furthest(animation, exact, grid: true)
        // (a repeating one starts each pass on the first frame past the last: the live recording's frames, tens of
        //  thousands a second, were thinned, so where they were is not known)
        let asGiven = animation.repeats == nil ? furthest(animation, live) : 0
        print("curve \(name): exact \(onGrid) live \(asGiven)")
        #expect(onGrid <= allowed)
        #expect(asGiven <= allowed)
    }

    @Test func followsTheTenOfTheFirstRecording() throws {
        for (name, samples) in try recording("sampled", Sampled.self).r6 {
            let animation = try #require(named[name])
            // (the one thing that recording cannot say: when, between two frames, the animation started)
            let shifts = stride(from: -1.0 / 60, through: 1.0 / 60, by: 0.00025)
            let best = shifts.map { (furthest(animation, samples, shift: $0), $0) }.min { $0.0 < $1.0 }!
            print("r6 \(name): \(best.0) at \(best.1 * 1000) ms")
            #expect(best.0 <= allowed, "\(name)")
        }
    }

    @Test func changesMadeWhileOthersRunFollowApple() throws {
        for (name, retarget) in try recording("curves", Curves.self).retargets {
            // (a spring that takes over keeps the first one's clock, so only the clock that asked says when, to within
            //  one of its steps)
            let worst = min(try furthest(retarget, earlier: 0), try furthest(retarget, earlier: 1.0 / 300))
            print("retarget \(name): \(worst)")
            #expect(worst <= allowed, "\(name)")
        }
    }
}
