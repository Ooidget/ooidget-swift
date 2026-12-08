import Foundation
import Observation
import Testing

@testable import OoidgetDrawnUI

// What an animation reaches, and what it must not: the changes made with it, the views under a transition or a matched
// name, and the keys that start one.

@Observable private final class Model {
    var first = false
    var second = false
    var shown = false
}

@MainActor private final class Clock {
    var now = 100.0
}

@MainActor private struct Scene<Root: View> {
    let driven: Driven<Root>
    let clock = Clock()

    init(_ root: Root, size: CGSize = CGSize(width: 300, height: 200)) throws {
        driven = try Driven(root, size: size)
        driven.host.clock = { [clock] in clock.now }
        _ = driven.frame
    }

    /// Whether another frame is wanted after the one at `time`.
    func moving(at time: Double) -> Bool {
        var moving = false
        driven.host.moving = { moving = $0 }
        clock.now = time
        _ = driven.frame
        return moving
    }

    /// The left edges of the filled boxes 10 high, as drawn at `time`, with what moves them applied.
    func lefts(at time: Double) -> [Double] {
        clock.now = time
        var shifts = [0.0]
        var found: [Double] = []
        for command in Drawn.read(driven.frame.bytes) {
            switch command {
            case .pushTransform(let t): shifts.append((shifts.last ?? 0) + Double(t[4]))
            case .popTransform: shifts.removeLast()
            case .fill(let shape, _) where shape.box.height == 10:
                found.append(Double(shape.box.minX) + (shifts.last ?? 0))
            default: continue
            }
        }
        return found
    }
}

@MainActor private func bar() -> some View { Rectangle().fill(Color.black).frame(width: 20, height: 10) }

private struct Two: View {
    let model: Model
    var body: some View {
        VStack(alignment: .leading) {
            bar().offset(x: model.first ? 100 : 0)
            bar().offset(x: model.second ? 100 : 0)
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

private struct Appearing: View {
    @State private var animated = false
    @State private var plain = false
    var body: some View {
        VStack(alignment: .leading) {
            bar().offset(x: animated ? 100 : 0)
            bar().offset(x: plain ? 100 : 0)
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
        .onAppear {
            plain = true
            withAnimation(.linear(duration: 1)) { animated = true }
        }
    }
}

private struct Unseen: View {
    let model: Model
    var body: some View {
        VStack {
            VStack {
                if model.shown { bar().transition(.opacity) }
            }
            .opacity(0)
            ScrollView {
                VStack {
                    Rectangle().frame(height: 600)
                    if model.shown { Button("Below") {}.transition(.opacity) }
                }
            }
        }
    }
}

private struct Nested: View {
    let model: Model
    var body: some View {
        ZStack {
            if model.shown {
                VStack {
                    bar().transition(.move(edge: .leading))
                }
                .transition(.offset(x: 40))
            }
        }
        .frame(width: 300, height: 200)
    }
}

private struct Still: View {
    let model: Model
    var body: some View {
        VStack(alignment: .leading) {
            VStack(alignment: .leading) {
                bar().offset(x: model.first ? 100 : 0)
                if !model.shown { bar().transition(.opacity) }
            }
            .transaction { $0.animation = nil }
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

private struct Matching: View {
    let model: Model
    let follows: Bool
    @Namespace private var namespace
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if follows {
                bar().matchedGeometryEffect(id: 1, in: namespace, isSource: false)
            }
            bar().matchedGeometryEffect(id: 1, in: namespace).offset(x: 0).padding(.leading, model.first ? 100 : 40)
            if !follows {
                bar().matchedGeometryEffect(id: 1, in: namespace).padding(.leading, 200)
            }
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

@MainActor private final class Made {
    var times = 0
}

/// A highlight behind a row, which is placed before what it follows.
private struct Highlighted: View {
    let model: Model
    let made: Made
    @Namespace private var namespace
    var body: some View {
        made.times += 1
        return VStack(alignment: .leading, spacing: 0) {
            bar().matchedGeometryEffect(id: 1, in: namespace, isSource: false)
            bar().matchedGeometryEffect(id: 1, in: namespace).padding(.leading, model.first ? 100 : 40)
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

@MainActor private final class Heard {
    var read: [Double] = []
    var opened = 0
}

/// A stage as upstream's Welcome window has it: it takes the keys, and the arrows move it with a spring.
private struct Stage: View {
    let heard: Heard
    @State private var position = 0.0
    @FocusState private var focused: Bool

    var body: some View {
        bar()
            .offset(x: position * 10)
            .frame(width: 300, height: 200, alignment: .topLeading)
            .focusable()
            .focused($focused)
            .onKeyPress(.rightArrow) {
                withAnimation(.spring(response: 0.44, dampingFraction: 0.82)) {
                    position = position.rounded() + 1
                    heard.read.append(position)
                }
                return .handled
            }
            .onKeyPress(.return) {
                heard.opened += 1
                return .handled
            }
            .onAppear { focused = true }
    }
}

@MainActor private final class Tasks {
    var started = 0
    var cancelled = 0
}

private struct Waiting: View {
    let model: Model
    let tasks: Tasks
    var body: some View {
        VStack {
            if !model.shown {
                bar().task(id: 1) {
                    tasks.started += 1
                    do { try await Task.sleep(for: .seconds(60)) } catch { tasks.cancelled += 1 }
                }
            }
        }
    }
}

@Suite @MainActor struct AnimationScopeTests {
    /// As upstream's carousel, which moves itself on from a task: one only, and none left behind.
    @Test func aTaskWithAnIDStartsOnlyForAViewShownAndEndsWithIt() async throws {
        let model = Model()
        let tasks = Tasks()
        let driven = try Driven(Waiting(model: model, tasks: tasks))
        _ = driven.host.idealSize()
        for _ in 0..<4 { await Task.yield() }
        #expect(tasks.started == 0)
        _ = driven.frame
        for _ in 0..<4 { await Task.yield() }
        #expect(tasks.started == 1)
        model.shown = true
        _ = driven.frame
        // (the task hears of it on its own turn)
        for _ in 0..<500 where tasks.cancelled == 0 { try await Task.sleep(for: .milliseconds(2)) }
        #expect(tasks.cancelled == 1)
    }

    @Test func onlyWhatChangesInsideWithAnimationIsAnimated() throws {
        let model = Model()
        let scene = try Scene(Two(model: model))
        scene.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.first = true }
        model.second = true
        #expect(scene.lefts(at: 200.5) == [50, 100])
        // (and what changed before it, in the same step)
        _ = scene.lefts(at: 300)
        model.first = false
        withAnimation(.linear(duration: 1)) { model.second = false }
        #expect(scene.lefts(at: 300) == [0, 100])
        #expect(scene.lefts(at: 300.5) == [0, 50])
    }

    @Test func aChangeBesideAnAnimatedOneInOnAppearJumps() throws {
        let scene = try Scene(Appearing())
        #expect(scene.lefts(at: 100.5) == [50, 100])
    }

    @Test func withAnimationInsideAnotherGoesItsOwnWay() throws {
        let model = Model()
        let scene = try Scene(Two(model: model))
        scene.clock.now = 200
        withAnimation(.linear(duration: 1)) {
            model.first = true
            withAnimation(nil) { model.second = true }
        }
        #expect(scene.lefts(at: 200.5) == [50, 100])
    }

    @Test func aTransitionOfAViewThatIsNotDrawnStillEnds() throws {
        let model = Model()
        let scene = try Scene(Unseen(model: model))
        scene.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.shown = true }
        #expect(scene.moving(at: 200.5))
        #expect(!scene.moving(at: 202))
    }

    @Test func onlyTheOuterTransitionPlaysAsItComesIn() throws {
        let model = Model()
        let scene = try Scene(Nested(model: model))
        scene.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.shown = true }
        _ = scene.lefts(at: 200)
        // (the bar's place is at 140; the outer view's offset of 40 is half gone, the bar's own move does not play)
        #expect(scene.lefts(at: 200.5) == [160])
    }

    @Test func aTransactionWithNoAnimationStopsAnimationUnderIt() throws {
        let model = Model()
        let scene = try Scene(Still(model: model))
        scene.clock.now = 200
        withAnimation(.linear(duration: 1)) {
            model.first = true
            model.shown = true
        }
        // (the first bar is there at once, and the second is gone at once)
        #expect(scene.lefts(at: 200.5) == [100])
    }

    @Test func twoSourcesOfOneNameKeepTheirOwnPlaces() throws {
        let model = Model()
        let scene = try Scene(Matching(model: model, follows: false))
        #expect(scene.lefts(at: 150) == [40, 200])
        scene.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.first = true }
        #expect(scene.lefts(at: 200.5) == [70, 200])
    }

    @Test func aViewThatIsNotASourceShowsWhereTheSourceDoes() throws {
        let model = Model()
        let scene = try Scene(Matching(model: model, follows: true))
        #expect(scene.lefts(at: 150) == [40, 40])
    }

    /// On a clock that has moved on at every look, as a real one has.
    @Test func aViewFollowingAMovingSourceIsMadeTwiceAFrame() throws {
        let model = Model()
        let made = Made()
        let driven = try Driven(Highlighted(model: model, made: made), size: CGSize(width: 300, height: 200))
        let clock = Clock()
        driven.host.clock = { [clock] in
            clock.now += 0.001
            return clock.now
        }
        _ = driven.frame
        _ = driven.frame
        withAnimation(.linear(duration: 1)) { model.first = true }
        var perFrame: [Int] = []
        var boxes: [[Double]] = []
        for _ in 0..<5 {
            clock.now += 0.1
            made.times = 0
            let bytes = driven.frame.bytes
            perFrame.append(made.times)
            boxes.append(
                Drawn.read(bytes).fills.filter { $0.0.height == 10 }.map { Double($0.0.minX) })
        }
        // (once to find where the source now is, once to show the follower there)
        #expect(perFrame == [2, 2, 2, 2, 2])
        #expect(boxes.allSatisfy { $0.count == 2 && $0[0] == $0[1] })
        clock.now += 2
        _ = driven.frame
        made.times = 0
        _ = driven.frame
        #expect(made.times == 1)
    }

    @Test func aStateWrittenInsideWithAnimationIsReadBackAtOnce() throws {
        let heard = Heard()
        let scene = try Scene(Stage(heard: heard))
        // (focus is taken a frame after it is asked for)
        _ = scene.lefts(at: 100)
        for press in 0..<7 {
            // (each press while the spring of the one before still runs)
            scene.clock.now = 200 + Double(press) * 0.1
            scene.driven.press(VirtualKey.right)
        }
        #expect(heard.read == [1, 2, 3, 4, 5, 6, 7])
        let rest = (1...240).map { scene.lefts(at: 200.6 + Double($0) / 120) }.last
        #expect(rest == [70])
        scene.driven.press(VirtualKey.enter)
        #expect(heard.opened == 1)
    }

    @Test func aSpringRepeats() {
        for spring in [Animation.snappy(duration: 0.2), .interpolatingSpring(stiffness: 300, damping: 30)] {
            var run = Run(spring.repeatForever(autoreverses: false), delta: [1], at: 0)
            var left: [Double] = []
            for frame in 0..<600 { left.append(run.remaining(at: Double(frame) / 120, after: [0])?[0] ?? -1) }
            // (never over, and back near its start again and again)
            #expect(!left.contains(-1))
            #expect(zip(left, left.dropFirst()).filter { $1 - $0 > 0.9 }.count > 1)
            var counted = Run(spring.repeatCount(2), delta: [1], at: 0)
            let over = (0..<2400).first { counted.remaining(at: Double($0) / 120, after: [0]) == nil }
            #expect(over != nil)
        }
    }

    @Test func aDelayedSpringWaitsOnTopOfTheOneRunning() {
        var alone = Motion([0])
        var joined = Motion([0])
        alone.go(to: [1], by: .snappy(duration: 0.4), at: 0)
        joined.go(to: [1], by: .snappy(duration: 0.4), at: 0)
        _ = alone.value(at: 0.1)
        joined.go(to: [2], by: .snappy(duration: 0.4).delay(0.2), at: 0.1)
        // (until its delay is over the value goes on as before)
        #expect(abs(joined.value(at: 0.25)[0] - alone.value(at: 0.25)[0]) < 1e-9)
        // (frame by frame: a spring asked after a stall moves one frame)
        let rest = (31...360).map { joined.value(at: Double($0) / 120)[0] }.last
        #expect(rest == 2)
    }

    @Test func aQuickerSpringOnTopThatSettlesFirstDoesNotJump() {
        var motion = Motion([0])
        motion.go(to: [100], by: .spring(response: 1.5, dampingFraction: 0.825), at: 0)
        _ = motion.value(at: 0.05)
        motion.go(to: [200], by: .spring(response: 0.2, dampingFraction: 1).speed(2), at: 0.05)
        var last = 0.0
        var frame = 6
        while motion.isMoving, frame < 1200 {
            let value = motion.value(at: Double(frame) / 120)[0]
            // (the frame it comes to rest on is within a hundredth of the way of the one before)
            if !motion.isMoving { #expect(abs(value - last) < 2, "from \(last) to \(value)") }
            last = value
            frame += 1
        }
        #expect(!motion.isMoving)
        #expect(last == 200)
    }

    @Test func aCurveWhoseXTurnsBackStillAnswers() {
        for step in 0...100 {
            let x = Double(step) / 100
            let y = Bezier.value(x, 1.6, 0, -0.6, 1)
            #expect((0...1).contains(y))
            #expect(y * 1_048_576 == (y * 1_048_576).rounded())
        }
        #expect(Bezier.value(1, 0.42, 0, 0.58, 1) == 1)
    }
}
