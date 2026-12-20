import Foundation
import Observation
import Testing

@testable import OoidgetDrawnUI

// `onScrollGeometryChange`, `onScrollPhaseChange` and `defaultScrollAnchor`.

private let size = CGSize(width: 200, height: 300)

@Observable private final class Model {
    var lines = 20
    var closed = false
}

@MainActor private final class Said {
    var offsets: [(Double, Double)] = []
    var heights: [(Double, Double)] = []
    var phases: [(ScrollPhase, ScrollPhase)] = []
    var geometry: ScrollGeometry?
    var proxy: ScrollViewProxy?
    var up = false
    func keep(_ proxy: ScrollViewProxy) { self.proxy = proxy }
}

/// Lines 40 high, as many as the model says, and what the scroll view tells of them.
private struct Lines: View {
    let model: Model
    let said: Said
    var anchor: UnitPoint?
    var body: some View {
        ScrollViewReader { proxy in
            let _ = said.keep(proxy)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(0..<model.lines, id: \.self) { Text("line \($0)").frame(height: 40) }
                }
            }
            .defaultScrollAnchor(anchor)
            .onScrollPhaseChange { old, new, context in
                said.phases.append((old, new))
                said.geometry = context.geometry
            }
            .onScrollGeometryChange(for: Double.self) {
                $0.contentOffset.y
            } action: {
                said.offsets.append(($0, $1))
            }
            .onScrollGeometryChange(for: Double.self) {
                $0.contentSize.height
            } action: {
                said.heights.append(($0, $1))
            }
        }
    }
}

/// Tango's agent-mode chat: it follows what is written unless the person has scrolled up.
private struct Chat: View {
    let model: Model
    let said: Said
    @State private var isScrolledUp = false
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(0..<model.lines, id: \.self) { Text("line \($0)").frame(height: 40) }
                    Color.clear.frame(height: 1).id("bottom")
                }
            }
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.top, for: .alignment)
            .onChange(of: model.lines) {
                guard !isScrolledUp else { return }
                withAnimation(.snappy(duration: 0.22)) { proxy.scrollTo("bottom", anchor: .bottom) }
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                let distance = geometry.contentSize.height - (geometry.contentOffset.y + geometry.containerSize.height)
                return distance > 72
            } action: { _, scrolledUp in
                said.up = scrolledUp
                if isScrolledUp != scrolledUp {
                    withAnimation(.snappy(duration: 0.2)) { isScrolledUp = scrolledUp }
                }
            }
        }
    }
}

/// A chat that can be closed and opened again.
private struct Closable: View {
    let model: Model
    let said: Said
    var body: some View {
        if model.closed {
            Text("closed")
        } else {
            Chat(model: model, said: said)
        }
    }
}

private struct Plain: View {
    var body: some View {
        ScrollView { Color.black.frame(width: 10, height: 1000) }
    }
}

/// One callback over two scroll views side by side.
private struct Siblings: View {
    let said: Said
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { _ in
                ScrollView { Color.black.frame(width: 100, height: 1000) }
            }
        }
        .onScrollPhaseChange { said.phases.append(($0, $1)) }
        .onScrollGeometryChange(for: Double.self) {
            $0.contentOffset.y
        } action: {
            said.offsets.append(($0, $1))
        }
    }
}

/// Each change of the content makes another.
private struct Runaway: View {
    @State private var height = 1000.0
    var body: some View {
        ScrollView { Color.black.frame(width: 10, height: height) }
            .onScrollGeometryChange(for: Double.self) {
                $0.contentSize.height + $0.contentOffset.y
            } action: { old, new in
                // (not at the first layout: the wheel is to start it)
                if old != new { height += 1 }
            }
    }
}

/// Filled bars, each its number's tens wide, held at the end.
private struct Bars: View {
    let model: Model
    var said = Said()
    var body: some View {
        ScrollViewReader { proxy in
            let _ = said.keep(proxy)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(1...model.lines, id: \.self) {
                        Rectangle().fill(Color.black).frame(width: CGFloat($0 * 10), height: 40)
                    }
                }
            }
            .defaultScrollAnchor(.bottom)
            .opacity(model.closed ? 0.99 : 1)
        }
    }
}

@MainActor private final class Timers {
    var asked: [(seconds: Double, run: @MainActor () -> Void)] = []
    var later: @MainActor (Double, @escaping @MainActor () -> Void) -> @MainActor () -> Void {
        { seconds, run in
            self.asked.append((seconds, run))
            return {}
        }
    }
}

@MainActor private final class Clock {
    var now = 100.0
}

@MainActor private struct Stage<Root: View> {
    let driven: Driven<Root>
    let clock = Clock()

    init(_ root: Root) throws {
        driven = try Driven(root, size: size)
        driven.host.clock = { [clock] in clock.now }
        _ = driven.frame
    }

    /// The frame after everything on its way has come.
    @discardableResult func rest() -> RenderedFrame {
        var frame = driven.frame
        // (frame by frame, as a window draws them: a spring is stepped in time)
        for _ in 0..<90 {
            clock.now += 1.0 / 60
            frame = driven.frame
        }
        return frame
    }

    /// The wheel turned by notches, down the content when positive.
    func wheel(_ notches: Double) {
        driven.host.handle(.wheel(x: 100, y: 100, w: 200, h: 300, dx: 0, dy: -notches, modifiers: .init()))
    }

    /// Where the filled box `width` wide is drawn.
    func bar(_ width: Int) -> CGRect? {
        for command in Drawn.read(driven.frame.bytes) {
            if case .fill(let shape, _) = command, Int(shape.box.width.rounded()) == width { return shape.box }
        }
        return nil
    }

    /// Whether the line is wholly shown with its bottom at the view's.
    func isAtTheEnd(_ line: Int) -> Bool {
        driven.frame.texts.contains("line \(line)")
            && driven.frame.lines.contains { $0.words == "line \(line)" && abs($0.frame.midY - (size.height - 20)) < 2 }
    }
}

@MainActor private final class Seen {
    var bodies = 0
    var places: [Double] = []
}

@MainActor @Observable private final class Word { var text = "before" }

/// Rows with a mark that is kept where the scroll view's top is, and how often all of it is made.
private struct Pinned: View {
    let seen: Seen
    let word: Word
    var body: some View {
        seen.bodies += 1
        return ScrollView {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<30, id: \.self) { Text("\(word.text) \($0)").frame(height: 40) }
                }
                GeometryReader { over in mark(-over.frame(in: .scrollView).minY) }
            }
        }
    }
    private func mark(_ offset: Double) -> some View {
        seen.places.append(offset)
        return Rectangle().fill(Color.black).frame(width: 37, height: 5).offset(y: offset)
    }
}

/// A line that is there only while the top of the scroll view's content is near.
private struct Leaving: View {
    let seen: Seen
    var body: some View {
        ScrollView {
            GeometryReader { all in
                if all.frame(in: .scrollView).minY > -30 { Text("near").onDisappear { seen.bodies += 1 } }
            }
            .frame(height: 900)
        }
    }
}

@MainActor @Suite struct ScrollPositionTests {
    @Test func partsOfANotchBetweenTwoFramesAddUp() throws {
        let seen = Seen()
        let stage = try Stage(Pinned(seen: seen, word: Word()))
        stage.rest()
        stage.wheel(0.5)
        stage.wheel(0.25)
        _ = stage.driven.frame
        #expect(seen.places.last == 30)
    }

    @Test func whatGoesAsItIsScrolledIsToldSo() throws {
        let seen = Seen()
        let stage = try Stage(Leaving(seen: seen))
        stage.driven.host.easesWheel = true
        stage.rest()
        #expect(stage.driven.frame.texts.contains("near") && seen.bodies == 0)
        stage.wheel(2)
        for _ in 0..<12 {
            _ = stage.driven.frame
            stage.clock.now += 0.01
        }
        #expect(!stage.driven.frame.texts.contains("near") && seen.bodies == 1)
    }

    @Test func aScrollPlacesTheSameTreeAgain() throws {
        let (seen, word) = (Seen(), Word())
        let stage = try Stage(Pinned(seen: seen, word: word))
        stage.driven.host.easesWheel = true
        stage.rest()
        let made = seen.bodies
        stage.wheel(2)
        // (it sets off at this frame)
        _ = stage.driven.frame
        var last = 0.0
        for _ in 0..<6 {
            stage.clock.now += 0.01
            let frame = stage.driven.frame
            let offset = try #require(seen.places.last)
            #expect(offset > last && offset < 80)
            last = offset
            #expect(seen.bodies == made)
            // (what stays where the scroll view is seen does)
            #expect(abs(try #require(stage.bar(37)).minY) < 0.01)
            // (made from nothing at the same moment it is the same frame)
            let bodies = seen.bodies
            stage.driven.host.root = Pinned(seen: seen, word: word)
            #expect(stage.driven.frame.bytes == frame.bytes)
            #expect(seen.bodies > bodies)
            seen.bodies = made
        }
        // (a change on the way is shown, and the scroll goes on)
        word.text = "after"
        #expect(stage.driven.frame.texts.contains { $0.hasPrefix("after") })
        stage.rest()
        #expect(seen.places.last == 80)
    }

    @Test func aWheelTurnedBeforeAnAnimatedChangeIsNotAnimated() throws {
        let (seen, word) = (Seen(), Word())
        let stage = try Stage(Pinned(seen: seen, word: word))
        stage.rest()
        stage.wheel(0.5)
        withAnimation(.linear(duration: 1)) { word.text = "after" }
        _ = stage.driven.frame
        #expect(seen.places.last == 20)
    }

    @Test func aNotchGlidesAndSeveralGoTheWholeWay() throws {
        let said = Said()
        let stage = try Stage(Lines(model: Model(), said: said))
        stage.driven.host.easesWheel = true
        stage.rest()
        func offset() throws -> Double { try #require(said.offsets.last).1 }
        stage.wheel(1)
        _ = stage.driven.frame
        stage.clock.now += 0.03
        _ = stage.driven.frame
        #expect(try offset() > 0 && offset() < 40)
        stage.wheel(1)
        stage.rest()
        #expect(try offset() == 80)
        // (a touchpad's: at once)
        stage.wheel(0.5)
        _ = stage.driven.frame
        #expect(try offset() == 100)
    }

    @Test func theGeometryIsToldWhenItChangesAndOnlyThen() throws {
        let (model, said) = (Model(), Said())
        let stage = try Stage(Lines(model: model, said: said))
        stage.rest()
        stage.rest()
        // (at the first layout the geometry is told once, as both values, as on a Mac; the phase is not)
        #expect(said.offsets.count == 1 && said.offsets[0] == (0, 0))
        #expect(said.heights.count == 1 && said.heights[0] == (800, 800))
        #expect(said.phases.isEmpty)
        stage.wheel(3)
        _ = stage.driven.frame
        #expect(said.offsets.count == 2 && said.offsets[1] == (0, 120))
        try #require(said.proxy).scrollTo(19, anchor: .top)
        stage.rest()
        #expect(try #require(said.offsets.last) == (120, 500))
        #expect(said.heights.count == 1)
        model.lines = 30
        stage.rest()
        #expect(said.heights.count == 2 && said.heights[1] == (800, 1200))
        let count = said.offsets.count
        stage.rest()
        #expect(said.offsets.count == count && said.heights.count == 2)
    }

    @Test func theWheelIsToldAsInteractingUntilItRests() throws {
        let said = Said()
        let stage = try Stage(Lines(model: Model(), said: said))
        stage.wheel(1)
        _ = stage.driven.frame
        #expect(said.phases.map(\.1) == [.interacting])
        #expect(said.geometry?.contentOffset.y == 40)
        #expect(said.geometry?.visibleRect == CGRect(x: 0, y: 40, width: 200, height: 300))
        stage.clock.now += 0.1
        _ = stage.driven.frame
        #expect(said.phases.count == 1)
        stage.clock.now += 0.1
        _ = stage.driven.frame
        #expect(said.phases.map(\.1) == [.interacting, .idle])
    }

    @Test func aWheelAsksForOneFrameWhenItRestsAndOnlyWherePhasesAreFollowed() throws {
        let timers = Timers()
        let plain = try Stage(Plain())
        plain.driven.host.later = timers.later
        plain.wheel(1)
        _ = plain.driven.frame
        #expect(timers.asked.isEmpty && !plain.driven.host.isAnimating)

        let said = Said()
        let stage = try Stage(Lines(model: Model(), said: said))
        stage.driven.host.later = timers.later
        var frames = 0
        stage.driven.host.changed = { frames += 1 }
        stage.wheel(1)
        _ = stage.driven.frame
        _ = stage.driven.frame
        #expect(timers.asked.count == 1 && abs(timers.asked[0].seconds - 0.15) < 0.001)
        #expect(!stage.driven.host.isAnimating)
        stage.clock.now += 0.16
        let before = frames
        timers.asked[0].run()
        #expect(frames == before + 1)
        _ = stage.driven.frame
        #expect(said.phases.map(\.1) == [.interacting, .idle])
        #expect(timers.asked.count == 1)
    }

    @Test func aCallbackIsOfTheFirstScrollViewUnderIt() throws {
        let said = Said()
        let stage = try Stage(Siblings(said: said))
        for x in [150.0, 50] {
            stage.driven.host.handle(.wheel(x: x, y: 100, w: 200, h: 300, dx: 0, dy: -1, modifiers: .init()))
            _ = stage.driven.frame
        }
        #expect(said.offsets.count == 2 && said.offsets[1] == (0, 40))
        #expect(said.phases.map(\.1) == [.interacting])
    }

    @Test func aCallbackThatNeverComesToRestIsSaidOnce() throws {
        let stage = try Stage(Runaway())
        #expect(!stage.driven.host.saidScrollUnsettled)
        stage.wheel(1)
        _ = stage.driven.frame
        #expect(stage.driven.host.saidScrollUnsettled)
    }

    @Test(arguments: [false, true]) func anAnchorThatMovesInAnAnimatedChangeTakesTheRowsAlong(short: Bool) throws {
        let model = Model()
        model.lines = short ? 11 : 10
        let stage = try Stage(Bars(model: model))
        // (bars 10, 20… wide and 40 high, held at the end: the last one's top is at 260)
        let width = short ? 100 : 90
        let top = try #require(stage.bar(width)?.minY)
        stage.clock.now = 200
        withAnimation(.linear(duration: 1)) { model.lines = short ? 10 : 11 }
        _ = stage.driven.frame
        for part in [0.0, 0.25, 0.5, 0.75, 1] {
            stage.clock.now = 200 + part
            let shift = (short ? 40 : -40) * part
            #expect(abs(try #require(stage.bar(width)?.minY) - top - shift) < 0.6, "at \(part)")
            // (the rows keep their places among themselves)
            #expect(abs(try #require(stage.bar(width)?.minY) - (try #require(stage.bar(width - 10)?.minY)) - 40) < 0.6)
            if !short {
                // (the new one too)
                #expect(abs(try #require(stage.bar(110)?.minY) - (try #require(stage.bar(100)?.minY)) - 40) < 0.6)
            }
        }
    }

    @Test func aScrollAtOnceJustBeforeAnAnimatedChangeIsNotAnimated() throws {
        let (model, said) = (Model(), Said())
        model.lines = 10
        let stage = try Stage(Bars(model: model, said: said))
        let proxy = try #require(said.proxy)
        stage.clock.now = 200
        let top = try #require(stage.bar(80)?.minY)
        // (the change brings the frame that shows the scroll under its animation)
        proxy.scrollTo(8, anchor: .bottom)
        withAnimation(.linear(duration: 1)) { model.closed = true }
        stage.clock.now = 200.25
        #expect(abs(try #require(stage.bar(80)?.minY) - top - 80) < 0.6)
    }

    @Test func anAnimatedScrollIsToldAsAnimating() throws {
        let said = Said()
        let stage = try Stage(Lines(model: Model(), said: said))
        let proxy = try #require(said.proxy)
        withAnimation(.linear(duration: 1)) { proxy.scrollTo(19, anchor: .top) }
        stage.clock.now += 0.5
        _ = stage.driven.frame
        stage.rest()
        #expect(said.phases.map(\.1) == [.animating, .idle])
    }

    @Test func aChatOpensAtItsEndAndFollowsWhileThere() throws {
        let (model, said) = (Model(), Said())
        let stage = try Stage(Chat(model: model, said: said))
        #expect(stage.isAtTheEnd(19))
        for lines in 21...30 {
            model.lines = lines
            stage.rest()
        }
        #expect(stage.isAtTheEnd(29))
        #expect(!said.up)
    }

    @Test func aChatScrolledUpIsNotPulledBack() throws {
        let (model, said) = (Model(), Said())
        let stage = try Stage(Chat(model: model, said: said))
        stage.wheel(-5)
        stage.rest()
        #expect(said.up)
        let shown = stage.driven.texts
        for lines in 21...30 {
            model.lines = lines
            stage.rest()
        }
        #expect(stage.driven.texts == shown)
        // (back at the end, it follows again)
        stage.wheel(100)
        stage.rest()
        #expect(!said.up)
        model.lines = 31
        stage.rest()
        #expect(stage.isAtTheEnd(30))
    }

    @Test func aChatReopenedIsAtItsEndAgain() throws {
        let (model, said) = (Model(), Said())
        let stage = try Stage(Closable(model: model, said: said))
        stage.wheel(-5)
        model.closed = true
        _ = stage.driven.frame
        #expect(!stage.driven.host.isAnimating)
        model.closed = false
        stage.rest()
        #expect(stage.isAtTheEnd(19))
    }

    @Test func theBottomAnchorStaysPinnedOnlyAtTheBottom() throws {
        let (model, said) = (Model(), Said())
        let stage = try Stage(Lines(model: model, said: said, anchor: .bottom))
        #expect(stage.isAtTheEnd(19))
        model.lines = 25
        #expect(stage.isAtTheEnd(24))
        stage.wheel(-2)
        _ = stage.driven.frame
        let shown = stage.driven.texts
        model.lines = 30
        #expect(stage.driven.texts == shown)
    }

    @Test func contentShorterThanTheViewGoesToTheAnchorAndIsFollowedOnceItOverflows() throws {
        let (model, said) = (Model(), Said())
        model.lines = 2
        let stage = try Stage(Lines(model: model, said: said, anchor: .bottom))
        #expect(stage.isAtTheEnd(1))
        model.lines = 20
        #expect(stage.isAtTheEnd(19))
    }
}
