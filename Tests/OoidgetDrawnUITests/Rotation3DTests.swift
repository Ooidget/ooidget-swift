import Foundation
import OoidgetCoreGraphics
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// What SwiftUI on the Mac draws for `rotation3DEffect`, measured by tasks/linux/oracle (h2_r3d_*): the corners of
/// a coloured box turned about an axis, read from the pictures to a twentieth of a point, and where it takes a click.
private struct Turned: View {
    let counts: Counts
    var angle = 28.0
    var perspective: CGFloat = 0.52
    var anchorZ: CGFloat = 0
    var body: some View {
        Color.red.frame(width: 100, height: 100).onTapGesture { counts.taps += 1 }
            .rotation3DEffect(
                .degrees(angle), axis: (x: 0, y: 1, z: 0), anchorZ: anchorZ, perspective: perspective)
    }
}

@MainActor private final class Counts {
    var taps = 0
    var level = 0.0
    var at = CGPoint.zero
    var ended = CGPoint.zero
}

/// A slider 200 wide, in a window of 360 by 280 where it is centred, that something is done to.
private struct Sliding<Effect: ViewModifier>: View {
    let counts: Counts
    let effect: Effect
    var body: some View {
        Slider(value: Binding(get: { counts.level }, set: { counts.level = $0 }), in: 0...1)
            .labelsHidden().frame(width: 200, height: 22).modifier(effect)
    }
}

private struct Scaled: ViewModifier {
    func body(content: Content) -> some View { content.scaleEffect(0.5) }
}

private struct Turning: ViewModifier {
    func body(content: Content) -> some View {
        content.rotation3DEffect(.degrees(28), axis: (x: 0, y: 1, z: 0), perspective: 0.52)
    }
}

private struct Dragged: View {
    let counts: Counts
    var body: some View {
        Color.red.frame(width: 100, height: 100)
            .gesture(DragGesture(minimumDistance: 0).onChanged { counts.at = $0.location })
            .scaleEffect(0.5)
    }
}

/// A box turned about its middle, which turns further (to 60 degrees) as the drag begins moving, and tells where the drag
/// is and where it ends, in its own space.
private struct Turning3D: View {
    let counts: Counts
    @State private var angle = 0.0
    var body: some View {
        Color.red.frame(width: 100, height: 100)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged {
                        counts.at = $0.location
                        angle = 60
                    }
                    .onEnded { counts.ended = $0.location }
            )
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.52)
    }
}

/// A turned box in a container narrower than it, which cuts it.
private struct Cut: View {
    let counts: Counts
    var body: some View {
        Color.red.frame(width: 100, height: 100).onTapGesture { counts.taps += 1 }
            .rotation3DEffect(.degrees(50), axis: (x: 1, y: 1, z: 0), perspective: 1)
            .frame(width: 40, height: 40).clipShape(Rectangle())
    }
}

/// `Cut` with the clip inside a scale: the clip is in a space the window sees scaled, and still bounds the clicks.
private struct ScaledCut: View {
    let counts: Counts
    var body: some View {
        Color.red.frame(width: 100, height: 100).onTapGesture { counts.taps += 1 }
            .rotation3DEffect(.degrees(50), axis: (x: 1, y: 1, z: 0), perspective: 1)
            .frame(width: 20, height: 20).clipShape(Rectangle())
            .scaleEffect(2)
    }
}

/// The same box, scaled, turned and moved aside: a card of Tango's carousel.
private struct Card: View {
    let counts: Counts
    var body: some View {
        Color.red.frame(width: 160, height: 100).onTapGesture { counts.taps += 1 }
            .scaleEffect(0.6)
            .rotation3DEffect(.degrees(28), axis: (x: 0, y: 1, z: 0), perspective: 0.52)
            .offset(x: 60, y: -30)
    }
}

/// A view turned so far that part of it is behind the eye (`perspective: 2` puts the eye half a view from the plane): what
/// is before the eye is seen, as Core Animation cuts the plane there. Its shadow is cast after the turn.
private struct PastTheEye: View {
    let counts: Counts
    var anchorZ: CGFloat = 0
    var perspective: CGFloat = 2
    var body: some View {
        Color.red.frame(width: 100, height: 100).onTapGesture { counts.taps += 1 }
            .rotation3DEffect(
                .degrees(-80), axis: (x: 0, y: 1, z: 0), anchor: .leading, anchorZ: anchorZ, perspective: perspective
            )
            .shadow(color: .black, radius: 4)
    }
}

@MainActor @Suite struct Rotation3DTests {
    private static let size = CGSize(width: 360, height: 280)

    /// The projection a view's list opens, and the area the box it holds is drawn in.
    private func projection(_ view: some View) throws -> (matrix: [Double], box: CGRect, list: [Drawn]) {
        let list = Drawn.read(try Driven(view, size: Self.size).frame.bytes)
        let opened = try #require(
            list.compactMap { drawn -> (CGRect, [Float])? in
                if case .pushProject(let area, let matrix) = drawn { (area, matrix) } else { nil }
            }.first)
        let box = try #require(list.fills.first { abs($0.0.width - 100) < 0.01 && abs($0.0.height - 100) < 0.01 }?.0)
        return (opened.1.map(Double.init), box, list)
    }

    private func through(_ m: [Double], _ x: Double, _ y: Double) -> CGPoint {
        let w = m[6] * x + m[7] * y + m[8]
        return CGPoint(x: (m[0] * x + m[1] * y + m[2]) / w, y: (m[3] * x + m[4] * y + m[5]) / w)
    }

    @Test func aSquareTurned28DegreesWithPerspective052HasTheCornersTheMacDraws() throws {
        let (m, box, _) = try projection(Turned(counts: Counts()))
        #expect(abs(box.width - 100) < 0.01 && abs(box.height - 100) < 0.01)
        // (the corners the Mac's square of 100 in a window of 360 by 280 has, from the pictures)
        let measured = [(129.73, 83.06), (219.33, 95.45), (219.33, 184.55), (129.73, 196.94)]
        let corners = [(box.minX, box.minY), (box.maxX, box.minY), (box.maxX, box.maxY), (box.minX, box.maxY)]
        for (corner, expected) in zip(corners, measured) {
            let at = through(m, Double(corner.0), Double(corner.1))
            #expect(abs(at.x - expected.0) < 0.15 && abs(at.y - expected.1) < 0.15, "\(corner) went to \(at)")
        }
    }

    @Test func withoutPerspectiveTheTurnIsAnAffineOneThatNarrowsTheBox() throws {
        // (no divisor to it, so the host draws a plain transform of the plane, not a picture seen through a matrix)
        let list = Drawn.read(try Driven(Turned(counts: Counts(), perspective: 0), size: Self.size).frame.bytes)
        #expect(!list.contains { if case .pushProject = $0 { true } else { false } })
        let narrowed = list.compactMap { drawn -> [Float]? in
            if case .pushTransform(let t) = drawn, abs(Double(t[0]) - cos(28 * Double.pi / 180)) < 1e-4 {
                t
            } else {
                nil
            }
        }.first
        let t = try #require(narrowed)
        #expect(abs(t[1]) < 1e-6 && abs(t[2]) < 1e-6 && abs(t[3] - 1) < 1e-6)
    }

    @Test func aViewNotTurnedIsDrawnAsItIs() throws {
        let list = Drawn.read(try Driven(Turned(counts: Counts(), angle: 0), size: Self.size).frame.bytes)
        #expect(!list.contains { if case .pushProject = $0 { true } else { false } })
    }

    @Test func aClickIsTakenWhereTheTurnedViewIsSeen() throws {
        let counts = Counts()
        let view = try Driven(Turned(counts: counts), size: Self.size)
        _ = view.frame
        func taken(_ x: Double, _ y: Double) -> Bool {
            let before = counts.taps
            view.host.click(CGPoint(x: x, y: y))
            return counts.taps > before
        }
        // (the square seen, from the Mac's: on the left from x 129.7 at its full height, 83 to 197, to x 219.3 at 95.5 to 184.5)
        #expect(taken(135, 140))
        #expect(taken(215, 140))
        #expect(!taken(125, 140) && !taken(224, 140))
        // (the top edge slants down to the right: a point above it, at x 200, y 92, is off the view, 100 is on it)
        #expect(!taken(200, 92) && taken(200, 98))
        #expect(taken(135, 90) && !taken(215, 90))
        #expect(!taken(135, 80) && !taken(180, 200))
    }

    @Test func aCardScaledTurnedAndMovedTakesClicksWhereItIsSeen() throws {
        let counts = Counts()
        let view = try Driven(Card(counts: counts), size: Self.size)
        _ = view.frame
        func taken(_ x: Double, _ y: Double) -> Bool {
            let before = counts.taps
            view.host.click(CGPoint(x: x, y: y))
            return counts.taps > before
        }
        // (the Mac's hits in a window of 360 by 280: x 195 to 279 for y 90 to 130, none from 150, and none at 70)
        #expect(taken(200, 110) && taken(275, 110) && taken(230, 90) && taken(230, 130))
        #expect(!taken(190, 110) && !taken(282, 110) && !taken(240, 150) && !taken(240, 70))
        // (the view where it is laid out, 100 to 260 across and 90 to 190 down, no longer takes them)
        #expect(!taken(110, 140) && !taken(180, 180))
    }

    private func send(_ view: Driven<some View>, _ x: Double, _ y: Double, _ kind: String) {
        let none = SlotEvent.Modifiers()
        switch kind {
        case "down": view.host.handle(.down(x: x, y: y, w: 0, h: 0, modifiers: none))
        case "move": view.host.handle(.move(x: x, y: y, w: 0, h: 0, modifiers: none))
        default: view.host.handle(.up(x: x, y: y, w: 0, h: 0, modifiers: none))
        }
        _ = view.host.render()
    }

    @Test func aSliderInAScaledViewSetsTheValueUnderThePointer() throws {
        let counts = Counts()
        let view = try Driven(Sliding(counts: counts, effect: Scaled()), size: Self.size)
        _ = view.frame
        // (seen half as wide about the centre: its track, 180 of 200 before, runs from 135 to 225)
        send(view, 135 + 0.75 * 90, 140, "down")
        #expect(abs(counts.level - 0.75) < 0.01, "the value is \(counts.level)")
        send(view, 135 + 0.25 * 90, 140, "move")
        #expect(abs(counts.level - 0.25) < 0.01, "the value is \(counts.level)")
        send(view, 135 + 0.25 * 90, 140, "up")
    }

    @Test func aSliderInATurnedViewSetsTheValueUnderThePointer() throws {
        let counts = Counts()
        let view = try Driven(Sliding(counts: counts, effect: Turning()), size: Self.size)
        _ = view.frame
        let turn = try #require(
            Projection.turning(
                28 * Double.pi / 180, about: (0, 1, 0), anchor: CGPoint(x: 180, y: 140), anchorZ: 0, perspective: 0.52,
                size: CGSize(width: 200, height: 22)))
        // (the track runs from 90 to 270 in the view: where a fraction of it is seen)
        func seen(_ fraction: Double) throws -> CGPoint {
            try #require(turn.apply(CGPoint(x: 90 + 180 * fraction, y: 140)))
        }
        let first = try seen(0.75)
        send(view, first.x, first.y, "down")
        #expect(abs(counts.level - 0.75) < 0.01, "the value is \(counts.level)")
        let second = try seen(0.25)
        send(view, second.x, second.y, "move")
        #expect(abs(counts.level - 0.25) < 0.01, "the value is \(counts.level)")
        send(view, second.x, second.y, "up")
    }

    @Test func aDragInAScaledViewIsToldLocalPoints() throws {
        let counts = Counts()
        let view = try Driven(Dragged(counts: counts), size: Self.size)
        _ = view.frame
        // (the box of 100 is seen from 155 to 205 across, and 115 to 165 down: 192.5 is its 75 from the left, 140 its middle)
        // (a drag reports at its first move: 200 seen is 90 across)
        send(view, 192.5, 140, "down")
        send(view, 200, 140, "move")
        #expect(abs(counts.at.x - 90) < 0.01 && abs(counts.at.y - 50) < 0.01, "at \(counts.at)")
        send(view, 200, 140, "up")
    }

    @Test func aDragOnAViewThatTurnsFurtherDuringTheDragIsToldPointsUnderThePointer() throws {
        let counts = Counts()
        let view = try Driven(Turning3D(counts: counts), size: Self.size)
        _ = view.frame
        func seen(_ angle: Double, _ x: Double, _ y: Double) throws -> CGPoint {
            let turn = try #require(
                Projection.turning(
                    angle * Double.pi / 180, about: (0, 1, 0), anchor: CGPoint(x: 180, y: 140), anchorZ: 0,
                    perspective: 0.52, size: CGSize(width: 100, height: 100)))
            // (the box of 100 is at 130, 90 in the window)
            return try #require(turn.apply(CGPoint(x: 130 + x, y: 90 + y)))
        }
        let start = try seen(0, 20, 50)
        send(view, start.x, start.y, "down")
        // (the first move turns the box to 60 degrees: from then it is seen elsewhere)
        send(view, start.x, start.y, "move")
        let there = try seen(60, 75, 30)
        send(view, there.x, there.y, "move")
        #expect(abs(counts.at.x - 75) < 0.01 && abs(counts.at.y - 30) < 0.01, "at \(counts.at)")
        send(view, there.x, there.y, "up")
        #expect(abs(counts.ended.x - 75) < 0.01 && abs(counts.ended.y - 30) < 0.01, "ended at \(counts.ended)")
    }

    @Test func aTurnedViewInAClippedContainerTakesNoClickBeyondTheClip() throws {
        let counts = Counts()
        let view = try Driven(Cut(counts: counts), size: Self.size)
        _ = view.frame
        func taken(_ x: Double, _ y: Double) -> Bool {
            let before = counts.taps
            view.host.click(CGPoint(x: x, y: y))
            return counts.taps > before
        }
        // (the container is 160 to 200 across, 120 to 160 down, the middle of the window: the box turned in perspective is seen far beyond it)
        #expect(taken(180, 140))
        var outside = 0
        for y in stride(from: 60.0, through: 220.0, by: 1) {
            for x in stride(from: 100.0, through: 260.0, by: 1) where x < 160 || x >= 200 || y < 120 || y >= 160 {
                if taken(x, y) { outside += 1 }
            }
        }
        #expect(outside == 0, "\(outside) clicks beyond the clip were taken")
    }

    @Test func aClipInsideAScaleStillBoundsTheClicksOfATurnedViewInIt() throws {
        let counts = Counts()
        let view = try Driven(ScaledCut(counts: counts), size: Self.size)
        _ = view.frame
        func taken(_ x: Double, _ y: Double) -> Bool {
            let before = counts.taps
            view.host.click(CGPoint(x: x, y: y))
            return counts.taps > before
        }
        // (the 20 pt container doubled: 160 to 200 across, 120 to 160 down, as `Cut`'s)
        #expect(taken(180, 140))
        var outside = 0
        for y in stride(from: 60.0, through: 220.0, by: 2) {
            for x in stride(from: 100.0, through: 260.0, by: 2) where x < 159 || x > 201 || y < 119 || y > 161 {
                if taken(x, y) { outside += 1 }
            }
        }
        #expect(outside == 0, "\(outside) clicks beyond the scaled clip were taken")
    }

    @Test func anAnchorInFrontScalesTheViewEvenBeforeItTurns() throws {
        // (SwiftUI's matrix divides by 1 + anchorZ / eye, as the view's longer side is over the perspective: 1.416 here)
        let divisor = 1 + 80 * 0.52 / 100
        let (m, box, _) = try projection(Turned(counts: Counts(), angle: 0.001, anchorZ: 80))
        let corner = through(m, Double(box.maxX), Double(box.maxY))
        let middle = CGPoint(x: box.midX, y: box.midY)
        #expect(abs((corner.x - middle.x) - 50 / divisor) < 0.01, "a corner at \(corner)")
        #expect(abs((corner.y - middle.y) - 50 / divisor) < 0.01, "a corner at \(corner)")
        // (not turned at all, it is a scale: a plain transform of the plane, not a picture seen through a matrix)
        let scaled = Drawn.read(
            try Driven(Turned(counts: Counts(), angle: 0, anchorZ: 80), size: Self.size).frame.bytes)
        #expect(!scaled.contains { if case .pushProject = $0 { true } else { false } })
        #expect(
            scaled.contains {
                if case .pushTransform(let t) = $0 {
                    abs(Double(t[0]) - 1 / divisor) < 1e-4 && abs(t[1]) < 1e-6
                } else {
                    false
                }
            })
        // (and no perspective, no eye to be nearer to)
        let list = Drawn.read(
            try Driven(Turned(counts: Counts(), angle: 0, perspective: 0, anchorZ: 80), size: Self.size).frame.bytes)
        #expect(!list.contains { if case .pushProject = $0 { true } else { false } })
    }

    @Test func anAxisTooLargeToSquareStillTurns() throws {
        let size = CGSize(width: 100, height: 100)
        let huge = Projection.turning(
            0.5, about: (0, 1e200, 0), anchor: .zero, anchorZ: 0, perspective: 0.5, size: size)
        let unit = Projection.turning(0.5, about: (0, 1, 0), anchor: .zero, anchorZ: 0, perspective: 0.5, size: size)
        #expect(huge != nil && huge == unit)
    }

    @Test func anAxisThatIsNotANumberTurnsNothing() throws {
        let size = CGSize(width: 100, height: 100)
        let axes: [(x: Double, y: Double, z: Double)] = [
            (.nan, 0, 0), (.infinity, 0, 0), (0, -Double.infinity, 1), (1, 0, .nan),
        ]
        for axis in axes {
            let turned = Projection.turning(
                0.5, about: axis, anchor: .zero, anchorZ: 0, perspective: 0.5, size: size)
            #expect(turned == nil, "an axis of \(axis)")
        }
        #expect(
            Projection.turning(0.5, about: (0, 1, 0), anchor: .zero, anchorZ: 0, perspective: 0.5, size: size) != nil)
    }

    @Test func theSeenPartOfAViewTurnedPastTheEyeIsWhatIsBeforeIt() throws {
        let turned = try #require(
            Projection.turning(
                -80 * Double.pi / 180, about: (0, 1, 0), anchor: CGPoint(x: 0, y: 50), anchorZ: 0, perspective: 2,
                size: CGSize(width: 100, height: 100)))
        let box = CGRect(x: 0, y: 0, width: 100, height: 100)
        // (the far corners are behind the eye: no matrix puts them anywhere, and the part before it has four corners)
        #expect(turned.apply(CGPoint(x: 100, y: 0)) == nil && turned.apply(CGPoint(x: 0, y: 0)) != nil)
        let seen = turned.seenPart(of: box)
        #expect(seen.count == 4)
        #expect(seen.allSatisfy { $0.x.isFinite && $0.y.isFinite })
        // (two of them are the box's own corners on the anchor's side, where the divisor is 1)
        #expect(seen.filter { abs($0.x) < 1e-9 }.count == 2)
        // (a view wholly before the eye is seen whole, and one wholly behind it not at all)
        #expect(Projection.identity.seenPart(of: box).count == 4)
        #expect(Projection([1, 0, 0, 0, 1, 0, 0, 0, -1]).seenPart(of: box).isEmpty)
    }

    @Test func aViewTurnedPastTheEyeTakesClicksAndCastsItsShadowWhereItIsDrawn() throws {
        let counts = Counts()
        let view = try Driven(PastTheEye(counts: counts), size: Self.size)
        let list = Drawn.read(view.frame.bytes)
        #expect(list.contains { if case .pushProject = $0 { true } else { false } })
        // (the shadow is cast by the view as it is seen: opened before the turn, its reach within what a draw list holds)
        let cast = try #require(list.firstIndex { if case .pushShadow = $0 { true } else { false } })
        let turn = try #require(list.firstIndex { if case .pushProject = $0 { true } else { false } })
        guard case .pushShadow(let area, _, _, _, _) = list[cast] else { return }
        #expect(cast < turn && list.last == .popShadow)
        // (seen from x 130 out past the window's right edge, its top and its bottom: all of that is in the host's picture)
        #expect(area.minX <= 130 && area.maxX >= 360 && area.minY <= 0 && area.maxY >= 280, "\(area)")
        #expect(abs(area.maxX) <= 5e6 && abs(area.minY) <= 5e6)
        func taken(_ x: Double, _ y: Double) -> Bool {
            let before = counts.taps
            view.host.click(CGPoint(x: x, y: y))
            return counts.taps > before
        }
        // (the view is laid out from x 130, and its leading edge, the anchor, stays: the part before the eye is seen from
        //  there out to infinity to the right, and takes the click; the part behind the eye is mirrored to the left of the
        //  anchor, where it is not seen and takes none)
        #expect(taken(135, 140) && taken(230, 140) && taken(340, 140))
        #expect(!taken(100, 140) && !taken(40, 140))
    }

    @Test func aViewWhollyBehindTheEyeDrawsNothingTakesNoClickAndCastsNoShadow() throws {
        let counts = Counts()
        // (the plane 1000 behind the eye, which is 100 from where it would be)
        let view = try Driven(PastTheEye(counts: counts, anchorZ: -1000, perspective: 1), size: Self.size)
        let list = Drawn.read(view.frame.bytes)
        // (its shadow's group reaches nothing)
        let cast = list.compactMap { if case .pushShadow(let area, _, _, _, _) = $0 { area } else { nil } }
        #expect(cast == [.zero])
        for x in stride(from: 20.0, to: 340.0, by: 40.0) {
            view.host.click(CGPoint(x: x, y: 140))
        }
        #expect(counts.taps == 0)
    }
}
