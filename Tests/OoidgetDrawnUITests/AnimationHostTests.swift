import Foundation
import Observation
import OoidgetAppKit
import OoidgetCoreGraphics
import Testing

@testable import OoidgetDrawnUI

// Animations as a window shows them: a view drawn frame by frame on a clock of the test's, its draw list read back.

@Observable private final class Model {
    var shown = false
    var other = 0
}

@MainActor private final class Clock {
    var now = 100.0
}

/// A host on a clock of the test's, and where the black box in it is drawn.
@MainActor private struct Stage<Root: View> {
    let driven: Driven<Root>
    let clock = Clock()

    init(_ root: Root) throws {
        driven = try Driven(root, size: CGSize(width: 300, height: 200))
        driven.host.clock = { [clock] in clock.now }
        _ = driven.frame
    }

    func frame(at time: Double) -> RenderedFrame {
        clock.now = time
        return driven.frame
    }

    /// The box 100 by 60 as it is drawn: how much of it is seen, its centre and its size; nil when it is not drawn.
    func box(at time: Double) -> (opacity: Double, center: CGPoint, size: CGSize)? {
        var transforms: [CGAffineTransform] = [.identity]
        var opacities = [1.0]
        for command in Drawn.read(frame(at: time).bytes) {
            switch command {
            case .pushTransform(let t):
                let own = CGAffineTransform(
                    a: CGFloat(t[0]), b: CGFloat(t[1]), c: CGFloat(t[2]), d: CGFloat(t[3]), tx: CGFloat(t[4]),
                    ty: CGFloat(t[5]))
                transforms.append(own.concatenating(transforms.last ?? .identity))
            case .popTransform: transforms.removeLast()
            case .pushOpacity(let alpha): opacities.append((opacities.last ?? 1) * Double(alpha))
            case .popOpacity: opacities.removeLast()
            case .fill(let shape, .solid(let colour)):
                let box = shape.box
                guard abs(box.width - 100) < 0.5, abs(box.height - 60) < 0.5 else { continue }
                let seen = box.applying(transforms.last ?? .identity)
                // (a fade is in the colour of what is drawn, or of a group round it)
                let own = Double(colour & 0xff) / 255
                return ((opacities.last ?? 1) * own, CGPoint(x: seen.midX, y: seen.midY), seen.size)
            default: continue
            }
        }
        return nil
    }
}

private struct Coming: View {
    let model: Model
    /// Nil names none.
    let transition: AnyTransition?
    var body: some View {
        ZStack {
            if model.shown {
                if let transition {
                    box.transition(transition)
                } else {
                    box
                }
            }
        }
        .frame(width: 300, height: 200)
    }
    private var box: some View { Rectangle().fill(Color.black).frame(width: 100, height: 60) }
}

private let transitions: [String: AnyTransition?] = [
    // (only its way in was recorded)
    "(none)": nil,
    "opacity": .opacity,
    "scale": .scale,
    "scale(0.85)+opacity": .scale(scale: 0.85).combined(with: .opacity),
    "scale(0.92)+opacity": .scale(scale: 0.92).combined(with: .opacity),
    "opacity+scale(0.92)": .opacity.combined(with: .scale(scale: 0.92)),
    "move(bottom)": .move(edge: .bottom),
    "move(top)": .move(edge: .top),
    "move(leading)": .move(edge: .leading),
    "move(trailing)": .move(edge: .trailing),
    "opacity+move(bottom)": .opacity.combined(with: .move(edge: .bottom)),
    "opacity+offset(y4)": .opacity.combined(with: .offset(y: 4)),
    "offset(20,10)": .offset(x: 20, y: 10),
    "slide": .slide,
    "asymmetric(move(bottom),opacity)": .asymmetric(insertion: .move(edge: .bottom), removal: .opacity),
    "scale(0.5,topLeading)": .scale(scale: 0.5, anchor: .topLeading),
]

private struct Recorded: Decodable {
    /// Rows of [seconds, progress, coverage, centre x, centre y, width, height], by transition and direction.
    let transitions: [String: [String: [[Double]]]]
    /// Rows of [by, r, g, b, a].
    let mixes: [String: [[Double]]]
}

@Suite @MainActor struct TransitionTests {
    @Test func everyRecordedTransitionIsTried() throws {
        #expect(Set(try recording("transitions", Recorded.self).transitions.keys) == Set(transitions.keys))
    }

    /// Each frame of a view coming and going under `linear(duration: 0.5)`, beside the pixels SwiftUI drew at the same
    /// progress.
    @Test(arguments: transitions.keys.sorted()) func comesAndGoesAsApplesDoes(name: String) throws {
        let recorded = try #require(try recording("transitions", Recorded.self).transitions[name])
        if name != "(none)" { #expect(recorded.keys.count == 2) }
        let model = Model()
        let stage = try Stage(Coming(model: model, transition: try #require(transitions[name])))
        var worst = (opacity: 0.0, points: 0.0)
        for (direction, shown, start) in [("insertion", true, 200.0), ("removal", false, 300.0)] {
            guard let rows = recorded[direction] else { continue }
            _ = stage.frame(at: start - 1)
            stage.clock.now = start
            withAnimation(.linear(duration: 0.5)) { model.shown = shown }
            _ = stage.frame(at: start)
            for row in rows {
                let progress = shown ? row[1] : row[1] - 1
                // (a pixel is no help where almost nothing of it is left)
                guard row[2] > 0.03, row[5] > 2, progress < 1 else { continue }
                let drawn = try #require(stage.box(at: start + progress * 0.5), "\(name) \(direction) \(row)")
                worst.opacity = max(worst.opacity, abs(drawn.opacity - row[2]))
                let points = [
                    drawn.center.x - row[3], drawn.center.y - row[4], drawn.size.width - row[5],
                    drawn.size.height - row[6],
                ]
                worst.points = max(worst.points, points.map { abs($0) }.max() ?? 0)
            }
        }
        print("transition \(name): opacity \(worst.opacity) points \(worst.points)")
        // (the pixels are 256 steps of grey, and their edges are read to a fraction of a point)
        #expect(worst.opacity <= 0.01)
        #expect(worst.points <= 0.75)
    }

    @Test func aColorChangesAsApplesPerceptualMix() throws {
        let ends: [String: (_RGBA, _RGBA)] = [
            "orange to blue": (_RGBA(0.9, 0.3, 0.1), _RGBA(0.1, 0.4, 0.9)),
            "clear to white 14%": (_RGBA(0, 0, 0, 0), _RGBA(1, 1, 1, 0.14)),
            "black 5% to blue 80%": (_RGBA(0, 0, 0, 0.05), _RGBA(0.1, 0.4, 0.9, 0.8)),
        ]
        let mixes = try recording("transitions", Recorded.self).mixes
        for (name, (from, to)) in ends {
            let (a, b) = (ColorMix.components(from), ColorMix.components(to))
            var worst = 0.0
            for row in try #require(mixes[name + " perceptual"]) {
                let mixed = ColorMix.color(zip(a, b).map { $0 + ($1 - $0) * row[0] })
                // (a colour not seen at all has no colour of its own)
                let ours = [mixed.red, mixed.green, mixed.blue, mixed.alpha]
                let checked = row[4] > 0 ? 0..<4 : 3..<4
                worst = max(worst, checked.map { abs(ours[$0] - row[$0 + 1]) }.max() ?? 0)
            }
            print("color \(name): \(worst)")
            #expect(worst <= 0.001, "\(name)")
        }
    }
}

private struct Moving: View {
    let model: Model
    var body: some View {
        ZStack {
            Rectangle().fill(Color.black).frame(width: 100, height: 60)
                .offset(x: model.shown ? 40 : 0)
                .opacity(model.other > 0 ? 0.5 : 1)
        }
        .frame(width: 300, height: 200)
    }
}

private struct Keyed: View {
    let model: Model
    var body: some View {
        ZStack {
            Rectangle().fill(Color.black).frame(width: 100, height: 60)
                .offset(x: model.shown ? 40 : 0, y: Double(model.other))
                .animation(.linear(duration: 1), value: model.shown)
        }
        .frame(width: 300, height: 200)
    }
}

private struct Appearing: View {
    @State private var visible = false
    var body: some View {
        Rectangle().fill(Color.black).frame(width: 100, height: 60)
            .opacity(visible ? 1 : 0)
            .onAppear { withAnimation(.linear(duration: 1)) { visible = true } }
    }
}

private struct Shimmering: View {
    @State private var phase: CGFloat = -50
    var body: some View {
        Rectangle().fill(Color.black).frame(width: 100, height: 60)
            .offset(x: phase)
            .onAppear {
                withAnimation(.linear(duration: 2).repeatForever(autoreverses: false)) { phase = 50 }
            }
    }
}

private struct Pill: View {
    let model: Model
    @Namespace private var namespace
    var body: some View {
        HStack(spacing: 0) {
            ForEach([false, true], id: \.self) { side in
                ZStack {
                    if model.shown == side {
                        Rectangle().fill(Color.black).frame(width: 100, height: 60)
                            .matchedGeometryEffect(id: "pill", in: namespace)
                    }
                }
                .frame(width: 150, height: 200)
            }
        }
    }
}

@Suite @MainActor struct AnimationHostTests {
    private func x(_ stage: Stage<some View>, at time: Double) throws -> Double {
        try #require(stage.box(at: time)).center.x
    }

    @Test func onlyTheChangesWithAnimationMoveOverTime() throws {
        let model = Model()
        let stage = try Stage(Moving(model: model))
        stage.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.shown = true }
        #expect(try x(stage, at: 200) == 150)
        #expect(abs(try x(stage, at: 200.25) - 160) < 0.01)
        #expect(abs(try x(stage, at: 200.75) - 180) < 0.01)
        #expect(try x(stage, at: 202) == 190)
        // (made on its own, it is there at once)
        model.shown = false
        #expect(try x(stage, at: 203) == 150)
    }

    @Test func theAnimationNamedForAValueMovesOnlyThatValuesChange() throws {
        let model = Model()
        let stage = try Stage(Keyed(model: model))
        model.shown = true
        _ = stage.frame(at: 200)
        #expect(abs(try x(stage, at: 200.5) - 170) < 0.01)
        _ = stage.frame(at: 202)
        model.other = 20
        #expect(try #require(stage.box(at: 203)).center.y == 120)
    }

    @Test func framesAreAskedForWhileSomethingMovesAndNoLonger() throws {
        let model = Model()
        let stage = try Stage(Moving(model: model))
        var moving: [Bool] = []
        stage.driven.host.moving = { moving.append($0) }
        stage.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.shown = true }
        _ = stage.frame(at: 200)
        _ = stage.frame(at: 200.5)
        _ = stage.frame(at: 202)
        // (the first as `withAnimation` draws what changed, then one for each frame)
        #expect(moving == [true, true, true, false])
    }

    /// A hosting view in a window is drawn at each of the display's frames for as long as the animation takes, past the
    /// few frames in a row a view that marks itself is allowed.
    @Test func aWindowKeepsDrawingForAsLongAsSomethingMoves() throws {
        _ = try Driven<EmptyView>.application()
        let model = Model()
        var ticks: [@MainActor () -> Void] = []
        var stopped = 0
        let before = _Desktop.scheduleFrames
        defer { _Desktop.scheduleFrames = before }
        _Desktop.scheduleFrames = { _, tick in
            ticks.append(tick)
            return { stopped += 1 }
        }
        let hosting = NSHostingView(rootView: Moving(model: model))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200))
        window.contentView = hosting
        var wanted = 0
        window._displayWanted = { wanted += 1 }
        let clock = Clock()
        hosting.host.clock = { clock.now }
        _ = window._display()
        clock.now = 200
        withAnimation(.linear(duration: 1)) { model.shown = true }
        for frame in 0..<30 {
            clock.now = 200 + Double(frame) / 60
            wanted = 0
            _ = window._display()
            ticks.last?()
            #expect(wanted == 1, "frame \(frame)")
        }
        #expect(ticks.count == 1)
        clock.now = 202
        _ = window._display()
        #expect(stopped == 1)
    }

    @Test func whatAViewStartsAsItAppearsIsAnimated() throws {
        let stage = try Stage(Appearing())
        #expect(abs(try #require(stage.box(at: 100.5)).opacity - 0.5) < 0.01)
        #expect(try #require(stage.box(at: 102)).opacity == 1)
    }

    @Test func aRepeatingAnimationGoesRoundAndKeepsAskingForFrames() throws {
        let stage = try Stage(Shimmering())
        #expect(abs(try x(stage, at: 100.5) - 125) < 0.01)
        #expect(abs(try x(stage, at: 101.5) - 175) < 0.01)
        _ = stage.frame(at: 102.01)
        #expect(abs(try x(stage, at: 102.51) - 125) < 0.5)
        var moving: [Bool] = []
        stage.driven.host.moving = { moving.append($0) }
        _ = stage.frame(at: 120)
        #expect(moving == [true])
    }

    @Test func aViewTurnedBackHalfWayGoesBackFromThere() throws {
        let model = Model()
        let stage = try Stage(Coming(model: model, transition: .opacity))
        stage.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.shown = true }
        _ = stage.frame(at: 200)
        #expect(abs(try #require(stage.box(at: 200.5)).opacity - 0.5) < 0.01)
        withAnimation(.linear(duration: 1)) { model.shown = false }
        // (asked at 200.5, where the clock stands)
        #expect(abs(try #require(stage.box(at: 200.5)).opacity - 0.5) < 0.01)
        // (as SwiftUI: out from the value the way in still gives, 0.75 of the way at 200.75, a quarter of the way out)
        #expect(abs(try #require(stage.box(at: 200.75)).opacity - 0.5625) < 0.01)
        #expect(abs(try #require(stage.box(at: 201.25)).opacity - 0.25) < 0.01)
        #expect(stage.box(at: 202) == nil)
    }

    @Test func aViewThatGoesWithNoAnimationIsGoneAtOnce() throws {
        let model = Model()
        let stage = try Stage(Coming(model: model, transition: .opacity))
        model.shown = true
        #expect(try #require(stage.box(at: 200)).opacity == 1)
        model.shown = false
        #expect(stage.box(at: 201) == nil)
    }

    @Test func aMatchedViewMovesFromWhereItsNameLastWas() throws {
        let model = Model()
        let stage = try Stage(Pill(model: model))
        let before = try x(stage, at: 150)
        stage.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.shown = true }
        _ = stage.frame(at: 200)
        #expect(abs(try x(stage, at: 200.5) - (before + 75)) < 0.01)
        #expect(abs(try x(stage, at: 202) - (before + 150)) < 0.01)
    }
}
