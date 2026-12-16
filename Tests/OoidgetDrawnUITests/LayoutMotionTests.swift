import Foundation
import Observation
import Testing

@testable import OoidgetDrawnUI

// A view that the layout around it moves or resizes in an animated change goes there by that animation.

@Observable private final class Model {
    var tall = false
    var items = [1, 2, 3]
    var text = "other"
    var narrow = false
}

@MainActor private final class Clock {
    var now = 100.0
}

private let spring = Animation.spring(response: 0.4, dampingFraction: 0.84)

/// The same spring's own progress from 0 to 1, `time` after a change made at `start`.
///
/// Sample it at the very floating-point times the views are drawn at (`start` for the change, `start + time` after), not
/// at `time` from 0: the spring is stepped by 1/300 s, and 200.05 - 200 is a hair under 0.05, one step fewer.
private func progress(_ time: Double, from start: Double = 200) -> Double {
    var motion = Motion([0])
    motion.go(to: [1], by: spring, at: start)
    return motion.value(at: start + time)[0]
}

@MainActor private struct Scene<Root: View> {
    let driven: Driven<Root>
    let clock = Clock()

    init(_ root: Root) throws {
        driven = try Driven(root, size: CGSize(width: 300, height: 200))
        driven.host.clock = { [clock] in clock.now }
        _ = driven.frame
    }

    /// The change made at `time`, under `animation` if one is given, and its first frame.
    func change(at time: Double = 200, _ animation: Animation? = spring, _ change: () -> Void) {
        clock.now = time
        if let animation { withAnimation(animation, change) } else { change() }
        _ = driven.frame
    }

    /// The boxes filled at `time`, by their width.
    func boxes(at time: Double) -> [Int: CGRect] {
        clock.now = time
        var found: [Int: CGRect] = [:]
        for command in Drawn.read(driven.frame.bytes) {
            if case .fill(let shape, _) = command { found[Int(shape.box.width.rounded())] = shape.box }
        }
        return found
    }
}

@MainActor private func bar(_ width: CGFloat, _ height: CGFloat = 10) -> some View {
    Rectangle().fill(Color.black).frame(width: width, height: height)
}

/// A column from the top whose first child grows, by what no modifier animates.
private struct GrowingColumn: View {
    let model: Model
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.black).frame(minHeight: model.tall ? 80 : 20).frame(width: 20)
                .fixedSize()
            bar(30)
        }
        .frame(width: 300, height: 200, alignment: .top)
    }
}

private struct SlidingRows: View {
    let model: Model
    var body: some View {
        VStack(spacing: 0) {
            ForEach(model.items, id: \.self) { bar(CGFloat($0 * 10)) }
        }
        .frame(width: 300, height: 200, alignment: .top)
    }
}

/// The rows move for a change that only what is under `.animation(_:value:)` goes by.
private struct ScopedRows: View {
    let model: Model
    var body: some View {
        VStack(spacing: 0) {
            if model.tall { bar(20, 60).transition(.identity) }
            VStack(spacing: 0) { bar(30) }.animation(spring, value: model.tall)
            bar(40)
        }
        .frame(width: 300, height: 200, alignment: .top)
    }
}

private struct MovingWords: View {
    let model: Model
    var body: some View {
        VStack(spacing: 0) {
            if model.tall { bar(20, 60).transition(.identity) }
            Text("several words that wrap").frame(maxWidth: model.narrow ? 60 : 200)
            Button("Press") {}
        }
        .frame(width: 300, height: 200, alignment: .top)
    }
}

private struct ClippedBar: View {
    let model: Model
    var body: some View {
        VStack(spacing: 0) {
            if model.tall { bar(20, 60).transition(.identity) }
            bar(30).clipShape(Rectangle())
        }
        .frame(width: 300, height: 200, alignment: .top)
    }
}

/// A selected row and a switch, both below what comes.
private struct Controls: View {
    let model: Model
    var body: some View {
        VStack(spacing: 0) {
            if model.tall { bar(20, 40).transition(.identity) }
            Toggle("On", isOn: .constant(true))
            List(selection: .constant(3)) {
                ForEach(model.items, id: \.self) { Text("Row \($0)").tag($0) }
            }
        }
        .frame(width: 300, height: 200)
    }
}

@Suite @MainActor struct LayoutMotionTests {
    @Test func aSiblingOfAGrowingViewMovesAlongTheSpring() throws {
        let model = Model()
        let scene = try Scene(GrowingColumn(model: model))
        let start = scene.boxes(at: 150)
        scene.change { model.tall = true }
        #expect(scene.boxes(at: 200) == start)
        for step in 1...24 {
            let time = Double(step) / 40
            let seen = scene.boxes(at: 200 + time)
            let moved = (try #require(seen[30]).minY - 20) / 60
            let grown = (try #require(seen[20]).height - 20) / 60
            #expect(abs(moved - progress(time)) < 0.01, "at \(time)")
            #expect(abs(grown - progress(time)) < 0.01, "at \(time)")
        }
        _ = scene.boxes(at: 210)
        #expect(scene.boxes(at: 211)[30]?.minY == 80)
        #expect(!scene.driven.host.isAnimating)
    }

    @Test func rowsAroundOneRemovedOrInsertedSlide() throws {
        let model = Model()
        let scene = try Scene(SlidingRows(model: model))
        scene.change { model.items = [1, 3] }
        #expect(scene.boxes(at: 200)[30]?.minY == 20)
        let y = try #require(scene.boxes(at: 200.15)[30]).minY
        #expect(abs((20 - y) / 10 - progress(0.15)) < 0.01)
        #expect(scene.boxes(at: 201)[30]?.minY == 10)

        scene.change(at: 300) { model.items = [1, 2, 3] }
        let back = try #require(scene.boxes(at: 300.15)[30]).minY
        #expect(abs((back - 10) / 10 - progress(0.15, from: 300)) < 0.01)
        // (the row that comes is where it belongs from the start)
        #expect(scene.boxes(at: 300.15)[20]?.minY == 10)
    }

    @Test func aChangeMadeOnTheWayRetargetsWithItsSpeed() throws {
        let model = Model()
        let scene = try Scene(GrowingColumn(model: model))
        scene.change { model.tall = true }
        let before = try #require(scene.boxes(at: 200.1)[30]).minY
        scene.change(at: 200.1) { model.tall = false }
        #expect(abs(try #require(scene.boxes(at: 200.1)[30]).minY - before) < 0.01)
        // (still going down for a moment: the speed is kept)
        #expect(try #require(scene.boxes(at: 200.11)[30]).minY > before)
        var spring1 = Motion([20])
        spring1.go(to: [80], by: spring, at: 200)
        _ = spring1.value(at: 200.1)
        spring1.go(to: [20], by: spring, at: 200.1)
        for time in [0.15, 0.25, 0.4] {
            let y = try #require(scene.boxes(at: 200 + time)[30]).minY
            #expect(abs(y - spring1.value(at: 200 + time)[0]) < 0.6, "at \(time)")
        }
        _ = scene.boxes(at: 210)
        #expect(scene.boxes(at: 211)[30]?.minY == 20)
    }

    @Test func noAnimationMovesAtOnce() throws {
        let model = Model()
        let scene = try Scene(GrowingColumn(model: model))
        scene.change(nil) { model.tall = true }
        #expect(scene.boxes(at: 200)[30]?.minY == 80)
        #expect(!scene.driven.host.isAnimating)
    }

    @Test func aChangeWithoutAnimationOnTheWayMovesWhereItIsGoing() throws {
        let model = Model()
        let scene = try Scene(SlidingRows(model: model))
        scene.change { model.items = [1, 3] }
        let y = try #require(scene.boxes(at: 200.1)[30]).minY
        scene.change(at: 200.1, nil) { model.items = [3] }
        #expect(abs(try #require(scene.boxes(at: 200.1)[30]).minY - (y - 10)) < 0.01)
        #expect(scene.boxes(at: 201)[30]?.minY == 0)
    }

    @Test func animationWithAValueMovesOnlyWhatIsUnderIt() throws {
        let model = Model()
        let scene = try Scene(ScopedRows(model: model))
        scene.change(nil) { model.tall = true }
        let seen = scene.boxes(at: 200.1)
        #expect(abs(try #require(seen[30]).minY - 60 * progress(0.1)) < 0.6)
        #expect(seen[40]?.minY == 70)
    }

    @Test func textAndButtonsMoveAndTextIsWrappedForWhereItGoes() throws {
        let model = Model()
        let scene = try Scene(MovingWords(model: model))
        let before = scene.driven.frame
        let button = try #require(before.element("Press", role: "button")).frame
        scene.change { model.tall = true }
        scene.clock.now = 200.1
        let moved = try #require(scene.driven.frame.element("Press", role: "button")).frame
        #expect(abs((moved.minY - button.minY) / 60 - progress(0.1)) < 0.01)
        _ = scene.boxes(at: 201)

        scene.change(at: 300) { model.narrow = true }
        scene.clock.now = 300.05
        let lines = scene.driven.frame.lines.filter { $0.words != "Press" }.map(\.words)
        scene.clock.now = 301
        #expect(lines == scene.driven.frame.lines.filter { $0.words != "Press" }.map(\.words))
    }

    @Test func aSelectionsHighlightSlidesWithItsRow() throws {
        let model = Model()
        let scene = try Scene(Controls(model: model))
        func seen(at time: Double) throws -> (row: Double, highlight: Double) {
            scene.clock.now = time
            let frame = scene.driven.frame
            let row = try #require(frame.lines.first { $0.words == "Row 3" }).frame.minY
            let fills = Drawn.read(frame.bytes).compactMap { command -> CGRect? in
                if case .fill(let shape, _) = command { return shape.box }
                return nil
            }
            let highlight = try #require(fills.first { $0.width > 250 && $0.height > 20 && $0.height < 40 })
            return (row, highlight.minY)
        }
        let start = try seen(at: 150)
        scene.change { model.items = [1, 3] }
        let part = try seen(at: 200.1)
        let end = try seen(at: 201)
        #expect(end.row < start.row)
        #expect(abs((start.row - part.row) / (start.row - end.row) - progress(0.1)) < 0.01)
        #expect(abs((start.highlight - part.highlight) - (start.row - part.row)) < 0.01)
    }

    @Test func aControlSlides() throws {
        let model = Model()
        let scene = try Scene(Controls(model: model))
        func top(at time: Double) throws -> Double {
            scene.clock.now = time
            return try #require(scene.driven.frame.element("On")).frame.minY
        }
        let start = try top(at: 150)
        scene.change { model.tall = true }
        #expect(try top(at: 200) == start)
        let part = try top(at: 200.1)
        #expect(abs((part - start) / (try top(at: 201) - start) - progress(0.1)) < 0.01)
    }

    @Test func aClipGoesWithWhatIsInIt() throws {
        let model = Model()
        let scene = try Scene(ClippedBar(model: model))
        scene.change { model.tall = true }
        scene.clock.now = 200.1
        let clips = Drawn.read(scene.driven.frame.bytes).compactMap { command -> CGRect? in
            if case .clip(let shape) = command { return shape.box }
            return nil
        }
        let box = try #require(scene.boxes(at: 200.1)[30])
        #expect(clips.contains { abs($0.minY - box.minY) < 0.01 })
    }
}
