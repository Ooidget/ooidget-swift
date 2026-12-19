import Foundation
import Observation
import OoidgetAppKit
import Testing

@testable import OoidgetDrawnUI

// Views on their way to a new place: what comes among them, what is pressed, and what else is moving.

@Observable private final class Model {
    var tall = false
    var items = Array(1...3)
    var selection: Int?
    var taps: [CGPoint] = []
    var presses = 0
    var hovered = false
}

@MainActor private final class Clock {
    var now = 100.0
}

private let spring = Animation.spring(response: 0.4, dampingFraction: 0.84)

/// The spring's progress `time` after a change at 200.
///
/// Sampled at the very floating-point times the views are drawn at (200, then 200 + `time`), not at `time` from 0: the
/// spring is stepped by 1/300 s, and 200.05 - 200 is a hair under 0.05, one step fewer.
private func progress(_ time: Double) -> Double {
    var motion = Motion([0])
    motion.go(to: [1], by: spring, at: 200)
    return motion.value(at: 200 + time)[0]
}

@MainActor private struct Scene<Root: View> {
    let driven: Driven<Root>
    let clock = Clock()

    init(_ root: Root) throws {
        driven = try Driven(root, size: CGSize(width: 300, height: 200))
        driven.host.clock = { [clock] in clock.now }
        _ = driven.frame
    }

    func change(_ change: () -> Void) {
        clock.now = 200
        withAnimation(spring, change)
        _ = driven.frame
    }

    func frame(at time: Double) -> RenderedFrame {
        clock.now = time
        return driven.frame
    }

    /// The boxes filled at `time`, by their width.
    func boxes(at time: Double) -> [Int: CGRect] {
        var found: [Int: CGRect] = [:]
        for command in Drawn.read(frame(at: time).bytes) {
            if case .fill(let shape, _) = command { found[Int(shape.box.width.rounded())] = shape.box }
        }
        return found
    }
}

@MainActor private func bar(_ width: CGFloat, _ height: CGFloat = 10) -> some View {
    Rectangle().fill(Color.black).frame(width: width, height: height)
}

/// What comes at the top pushes the rest down.
private struct Pushed<Content: View>: View {
    let model: Model
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0) {
            if model.tall { bar(20, 30).transition(.identity) }
            content()
        }
        .frame(width: 300, height: 200, alignment: .top)
    }
}

private struct Gaining: View {
    let model: Model
    var body: some View {
        Pushed(model: model) {
            VStack(spacing: 0) {
                bar(30)
                if model.tall { bar(40).transition(.identity) }
            }
        }
    }
}

private struct Tabled: View {
    let model: Model
    var body: some View {
        Pushed(model: model) {
            Grid(verticalSpacing: 0) {
                GridRow { bar(30) }
                if model.tall { GridRow { bar(40).transition(.identity) } }
            }
        }
    }
}

private struct Pressed: View {
    let model: Model
    var body: some View {
        Pushed(model: model) {
            Button("Press") { model.presses += 1 }
            bar(30).onTapGesture { point in model.taps.append(point) }
            bar(40).onHover { model.hovered = $0 }
        }
    }
}

private struct Selecting: View {
    let model: Model
    var body: some View {
        List(selection: Binding(get: { model.selection }, set: { model.selection = $0 })) {
            ForEach(model.items, id: \.self) { Text("Row \($0)").tag($0) }
        }
        .frame(width: 300, height: 200)
    }
}

private struct Scrolled: View {
    let model: Model
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if model.tall { bar(20, 30).transition(.identity) }
                bar(30)
                bar(40, 400)
            }
        }
        .frame(width: 300, height: 200)
    }
}

private struct Decorated: View {
    let model: Model
    var body: some View {
        Pushed(model: model) {
            bar(30).shadow(radius: 4)
            Text("glass").glassEffect(.regular, in: Rectangle())
        }
    }
}

private struct Matched: View {
    let model: Model
    @Namespace private var space
    var body: some View {
        Pushed(model: model) {
            VStack(spacing: 0) { bar(30).matchedGeometryEffect(id: "a", in: space) }
        }
    }
}

private struct Many: View {
    let model: Model
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(model.items, id: \.self) { bar(CGFloat($0), 1) }
            }
        }
        .frame(width: 300, height: 200)
    }
}

/// A view as high as half its width, as wrapped words are higher the narrower they are.
private final class Wrapping: NSView {
    var sizes: [CGSize] = []
    override var intrinsicContentSize: CGSize { CGSize(width: Self.noIntrinsicMetric, height: frame.width / 10) }
    override func setFrameSize(_ size: CGSize) {
        sizes.append(size)
        super.setFrameSize(size)
    }
}

private struct WrappingView: NSViewRepresentable {
    let view: Wrapping
    func makeNSView(context: NSViewRepresentableContext<WrappingView>) -> Wrapping { view }
    func updateNSView(_ view: Wrapping, context: NSViewRepresentableContext<WrappingView>) {}
}

private struct Native: View {
    let model: Model
    let view: Wrapping
    var body: some View {
        Pushed(model: model) { WrappingView(view: view).frame(maxWidth: model.tall ? 200 : 100) }
    }
}

@Suite @MainActor struct LayoutMotionPlacesTests {
    @Test func whatComesIntoAMovingStackComesWhereTheRestIs() throws {
        let model = Model()
        let scene = try Scene(Gaining(model: model))
        scene.change { model.tall = true }
        for time in [0.0, 0.1, 0.2] {
            let seen = scene.boxes(at: 200 + time)
            let first = try #require(seen[30])
            #expect(abs(first.minY - 30 * progress(time)) < 0.01)
            #expect(abs(try #require(seen[40]).minY - first.maxY) < 0.01, "at \(time)")
        }
    }

    @Test func whatComesIntoAMovingGridComesWhereTheRestIs() throws {
        let model = Model()
        let scene = try Scene(Tabled(model: model))
        scene.change { model.tall = true }
        for time in [0.0, 0.1, 0.2] {
            let seen = scene.boxes(at: 200 + time)
            let first = try #require(seen[30])
            #expect(abs(first.minY - 30 * progress(time)) < 0.01)
            #expect(abs(try #require(seen[40]).minY - first.maxY) < 0.01, "at \(time)")
        }
    }

    @Test func whatIsSeenOnItsWayIsWhatIsPressed() throws {
        let model = Model()
        let scene = try Scene(Pressed(model: model))
        scene.change { model.tall = true }
        let seen = scene.boxes(at: 200.05)
        let button = try #require(scene.frame(at: 200.05).element("Press", role: "button")).frame
        // (well short of where it is going)
        #expect(button.maxY < 30 + button.height / 2)
        scene.driven.host.click(CGPoint(x: button.midX, y: button.minY + 1))
        #expect(model.presses == 1)
        let tapped = try #require(seen[30])
        scene.driven.host.click(CGPoint(x: tapped.minX + 5, y: tapped.minY + 2))
        #expect(model.taps.count == 1)
        let tap = try #require(model.taps.first)
        #expect(abs(tap.x - 5) < 0.01 && abs(tap.y - 2) < 0.01)
        let hovered = try #require(seen[40])
        scene.driven.host.handle(.move(x: hovered.midX, y: hovered.midY, w: 300, h: 200, modifiers: .init()))
        #expect(model.hovered)
    }

    @Test func aClickOnARowOnItsWaySelectsIt() throws {
        let model = Model()
        let scene = try Scene(Selecting(model: model))
        // (where Row 3 is going: the place of Row 2, which goes)
        let end = try #require(scene.frame(at: 150).element("Row 2", role: "row")).frame
        scene.change { model.items = [1, 3] }
        let row = try #require(scene.frame(at: 200.05).element("Row 3", role: "row")).frame
        #expect(row.minY - end.minY > row.height / 2)
        scene.driven.host.click(CGPoint(x: row.midX, y: row.maxY - 2))
        #expect(model.selection == 3)
    }

    @Test func aScrollOnTheWayMovesByTheScrollAlone() throws {
        let model = Model()
        let scene = try Scene(Scrolled(model: model))
        let top = try #require(scene.boxes(at: 150)[30]).minY
        scene.change { model.tall = true }
        let before = try #require(scene.boxes(at: 200.1)[30]).minY
        #expect(abs(before - top - 30 * progress(0.1)) < 0.01)
        scene.driven.host.handle(.wheel(x: 150, y: 100, w: 300, h: 200, dx: 0, dy: -1, modifiers: .init()))
        #expect(abs(try #require(scene.boxes(at: 200.1)[30]).minY - (before - 40)) < 0.01)
        #expect(abs(try #require(scene.boxes(at: 200.2)[30]).minY - (top + 30 * progress(0.2) - 40)) < 0.01)
        _ = scene.boxes(at: 210)
        #expect(abs(try #require(scene.boxes(at: 211)[30]).minY - (top + 30 - 40)) < 0.01)
    }

    @Test func aShadowAndGlassGoWithWhatTheyAreAround() throws {
        let model = Model()
        let scene = try Scene(Decorated(model: model))
        let glass = try #require(scene.frame(at: 150).boxes.first { $0.role == "glass" }).frame
        scene.change { model.tall = true }
        let frame = scene.frame(at: 200.1)
        let moved = 30 * progress(0.1)
        #expect(abs(try #require(frame.boxes.first { $0.role == "glass" }).frame.minY - glass.minY - moved) < 0.01)
        let shadows = Drawn.read(frame.bytes).compactMap { command -> CGRect? in
            if case .pushShadow(let area, _, _, _, _) = command { return area }
            return nil
        }
        // (the area is in whole points round the bar, 12 beyond it: three times the radius)
        #expect(abs(try #require(shadows.first).minY - (moved - 12)) <= 1)
    }

    @Test func aMatchedViewInAMovingStackFollowsTheSpringOnce() throws {
        let model = Model()
        let scene = try Scene(Matched(model: model))
        scene.change { model.tall = true }
        for time in [0.0, 0.1, 0.2] {
            #expect(abs(try #require(scene.boxes(at: 200 + time)[30]).minY - 30 * progress(time)) < 0.01, "at \(time)")
        }
        _ = scene.boxes(at: 210)
        #expect(scene.boxes(at: 211)[30]?.minY == 30)
    }

    @Test func manyViewsOnTheirWayComeToRest() throws {
        let model = Model()
        model.items = Array(1...200)
        let scene = try Scene(Many(model: model))
        let end = try #require(scene.boxes(at: 150)[50]).minY
        scene.change { model.items.insert(250, at: 0) }
        #expect(abs(try #require(scene.boxes(at: 200.1)[50]).minY - end - progress(0.1)) < 0.01)
        #expect(scene.driven.host.isAnimating)
        _ = scene.boxes(at: 210)
        #expect(scene.boxes(at: 211)[50]?.minY == end + 1)
        #expect(!scene.driven.host.isAnimating)
    }

    @Test func anAppKitViewIsToldItsSizeOnTheWayAndComesToRest() throws {
        let model = Model()
        let view = Wrapping()
        let scene = try Scene(Native(model: model, view: view))
        _ = scene.frame(at: 150)
        #expect(view.frame.size == CGSize(width: 100, height: 10))
        view.sizes = []
        scene.change { model.tall = true }
        _ = scene.frame(at: 200.1)
        #expect(view.frame.minY > 0 && view.frame.minY < 30)
        #expect(view.frame.width > 100 && view.frame.width < 200)
        #expect(view.sizes.contains { $0.width > 100 && $0.width < 200 })
        for step in 1...200 { _ = scene.frame(at: 200.1 + Double(step) / 60) }
        #expect(view.frame == CGRect(x: 50, y: 30, width: 200, height: 20))
        #expect(!scene.driven.host.isAnimating)
        var asked = 0
        scene.driven.host.changed = { asked += 1 }
        _ = scene.frame(at: 220)
        #expect(asked == 0)
    }
}

// A scroll view that the layout moves, and what `scrollTo` makes of it.

@MainActor private final class Proxied {
    var proxy: ScrollViewProxy?
    func keep(_ proxy: ScrollViewProxy) { self.proxy = proxy }
}

/// Rows of 20 in a scroll view 100 high, under what comes at the top.
private struct PushedScroll: View {
    let model: Model
    let said: Proxied
    var body: some View {
        VStack(spacing: 0) {
            if model.tall { bar(20, 100).transition(.identity) }
            ScrollViewReader { proxy in
                let _ = said.keep(proxy)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(model.items, id: \.self) { bar(CGFloat(100 + $0), 20) }
                    }
                }
                .frame(width: 200, height: 100)
            }
        }
        .frame(width: 300, height: 200, alignment: .top)
    }
}

@Suite @MainActor struct LayoutMotionScrollTests {
    private func scene() throws -> (Model, Proxied, Scene<PushedScroll>) {
        let model = Model()
        model.items = Array(1...60)
        let said = Proxied()
        return (model, said, try Scene(PushedScroll(model: model, said: said)))
    }

    private func clip(_ frame: RenderedFrame) throws -> CGRect {
        let clips = Drawn.read(frame.bytes).compactMap { command -> CGRect? in
            if case .clip(let shape) = command { return shape.box }
            return nil
        }
        return try #require(clips.first)
    }

    @Test func aScrollViewIsClippedAndWheeledWhereItIsSeen() throws {
        let (model, _, scene) = try scene()
        scene.change { model.tall = true }
        let moved = 100 * progress(0.05)
        #expect(abs(try clip(scene.frame(at: 200.05)).minY - moved) < 0.01)
        #expect(abs(try #require(scene.boxes(at: 200.05)[101]).minY - moved) < 0.01)
        // (above where it is going to be, on what is seen of it)
        scene.driven.host.handle(.wheel(x: 150, y: moved + 5, w: 300, h: 200, dx: 0, dy: -1, modifiers: .init()))
        #expect(abs(try #require(scene.boxes(at: 200.05)[103]).minY - moved) < 0.01)
    }

    @Test func aScrollToAsAScrollViewIsPushedEndsOnItsRow() throws {
        let (model, said, scene) = try scene()
        scene.change {
            model.tall = true
            said.proxy?.scrollTo(30, anchor: .top)
        }
        _ = scene.frame(at: 200.1)
        _ = scene.frame(at: 210)
        #expect(scene.boxes(at: 211)[130]?.minY == 100)
    }

    @Test func aScrollToOnTheWayEndsOnItsRow() throws {
        let (model, said, scene) = try scene()
        scene.change { model.tall = true }
        _ = scene.frame(at: 200.05)
        said.proxy?.scrollTo(30, anchor: .top)
        _ = scene.frame(at: 200.05)
        // (at once, as the scroll was not animated: at the top of the view where that is now)
        let top = try clip(scene.frame(at: 200.05)).minY
        #expect(abs(try #require(scene.boxes(at: 200.05)[130]).minY - top) < 0.01)
        _ = scene.frame(at: 210)
        #expect(scene.boxes(at: 211)[130]?.minY == 100)
    }

    @Test func aScrollToARowOnItsWayEndsOnIt() throws {
        let (model, said, scene) = try scene()
        scene.change {
            model.items.insert(0, at: 0)
            said.proxy?.scrollTo(30, anchor: .top)
        }
        _ = scene.frame(at: 210)
        _ = scene.frame(at: 210)
        #expect(abs(try #require(scene.boxes(at: 211)[130]).minY) < 0.01)
    }
}

/// Two rows whose tags read alike.
private struct Alike: View {
    let model: Model
    var body: some View {
        List(selection: .constant(AnyHashable?.none)) {
            if !model.tall { Text("gone").tag(AnyHashable(0)) }
            Text("number").tag(AnyHashable(1))
            Text("word").tag(AnyHashable("1"))
        }
        .frame(width: 300, height: 200)
    }
}

@Suite @MainActor struct LayoutMotionKeyTests {
    @Test func rowsWhoseTagsReadAlikeMoveApart() throws {
        let scene = try Scene(Alike(model: Model()))
        func tops(at time: Double) throws -> [Double] {
            scene.clock.now = time
            let lines = scene.driven.frame.lines
            return try ["number", "word"].map { word in try #require(lines.first { $0.words == word }).frame.minY }
        }
        let start = try tops(at: 150)
        let model = scene.driven.host.root.model
        scene.change { model.tall = true }
        let part = try tops(at: 200.1)
        _ = try tops(at: 210)
        let end = try tops(at: 211)
        for row in 0..<2 {
            #expect(abs((start[row] - part[row]) / (start[row] - end[row]) - progress(0.1)) < 0.01, "\(row)")
        }
    }
}
