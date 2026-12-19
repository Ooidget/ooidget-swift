import Foundation
import Observation
import Testing

@testable import OoidgetDrawnUI

// A view that comes or goes in an animated change with no `.transition` fades, as SwiftUI's does.

@Observable private final class Model {
    var shown = false
    var inner = true
    var other = false
    var items = [1, 2]
    var id = 0
}

@MainActor private final class Clock {
    var now = 100.0
}

@MainActor private struct Scene<Root: View> {
    let driven: Driven<Root>
    let clock = Clock()

    init(_ root: Root) throws {
        driven = try Driven(root, size: CGSize(width: 300, height: 200))
        driven.host.clock = { [clock] in clock.now }
        _ = driven.frame
    }

    /// The change made at 200 under `animation`, and its first frame.
    func change(_ animation: Animation? = .easeOut(duration: 0.2), _ change: () -> Void) {
        clock.now = 200
        if let animation { withAnimation(animation, change) } else { change() }
        _ = driven.frame
    }

    /// How much is seen of each box 10 high drawn at `time`, by its width.
    func boxes(at time: Double) -> [Int: [Double]] {
        clock.now = time
        var opacities = [1.0]
        var found: [Int: [Double]] = [:]
        for command in Drawn.read(driven.frame.bytes) {
            switch command {
            case .pushOpacity(let alpha): opacities.append((opacities.last ?? 1) * Double(alpha))
            case .popOpacity: opacities.removeLast()
            case .fill(let shape, .solid(let colour)) where shape.box.height == 10:
                let own = Double(colour & 0xff) / 255
                found[Int(shape.box.width.rounded()), default: []].append((opacities.last ?? 1) * own)
            default: continue
            }
        }
        return found
    }
}

@MainActor private func bar(_ width: CGFloat) -> some View {
    Rectangle().fill(Color.black).frame(width: width, height: 10)
}

private struct One: View {
    let model: Model
    var transition: AnyTransition?
    var body: some View {
        VStack {
            if model.shown {
                if let transition { bar(20).transition(transition) } else { bar(20) }
            }
        }
    }
}

private struct Branches: View {
    let model: Model
    var body: some View {
        VStack {
            if model.shown { bar(20) } else { bar(30) }
        }
    }
}

private struct Elements: View {
    let model: Model
    var body: some View {
        VStack {
            ForEach(model.items, id: \.self) { bar(CGFloat($0 * 10)) }
        }
    }
}

private struct Renamed: View {
    let model: Model
    var body: some View {
        VStack { bar(20).id(model.id) }
    }
}

private struct Asked: View {
    let model: Model
    let transition: AnyTransition
    var body: some View {
        VStack { bar(20).id(model.id).transition(transition) }
    }
}

private struct Stilled: View {
    let model: Model
    var body: some View {
        VStack { if model.shown { bar(20).transaction { $0.animation = nil } } }
    }
}

private struct Maybe: View {
    let model: Model
    var body: some View {
        if model.shown { bar(20) }
    }
}

private struct Slowed: View {
    let model: Model
    var body: some View {
        VStack { Maybe(model: model).transaction { $0.animation = $0.animation?.speed(0.5) } }
    }
}

private struct Matched: View {
    let model: Model
    @Namespace private var space
    var body: some View {
        VStack {
            if model.shown {
                bar(20).matchedGeometryEffect(id: "a", in: space)
            } else {
                bar(30).matchedGeometryEffect(id: "a", in: space)
            }
        }
    }
}

private struct Sheeted: View {
    let model: Model
    var body: some View {
        VStack { Text("Base") }.frame(width: 300, height: 200)
            .sheet(isPresented: Binding(get: { model.shown }, set: { model.shown = $0 })) {
                VStack {
                    if model.inner { bar(20) }
                }
            }
    }
}

private struct Listed: View {
    let model: Model
    var body: some View {
        List {
            ForEach(model.items, id: \.self) { bar(CGFloat($0 * 10)) }
        }
    }
}

private struct Beside: View {
    let model: Model
    var body: some View {
        VStack {
            if model.shown {
                bar(20)
                bar(30).transition(.move(edge: .leading))
            }
        }
    }
}

private struct Nested: View {
    let model: Model
    var body: some View {
        VStack {
            if model.shown {
                VStack {
                    bar(20)
                    if model.inner { bar(30).padding(1) }
                    bar(40).transition(.move(edge: .leading))
                }
            }
        }
    }
}

private struct Among: View {
    let model: Model
    var body: some View {
        VStack {
            if model.shown {
                bar(20)
                if model.other { bar(30).padding(1) }
                bar(40)
            }
        }
    }
}

private struct Held: View {
    let model: Model
    var body: some View {
        VStack {
            if model.shown {
                if model.inner { bar(20) }
            }
        }
    }
}

@Suite @MainActor struct DefaultFadeTests {
    /// Where `easeOut` is half way through its progress, which is before half its time.
    private var half: Double {
        let animation = Animation.easeOut(duration: 0.2)
        var motion = Motion([0])
        motion.go(to: [1], by: animation, at: 0)
        var (low, high) = (0.0, 0.2)
        for _ in 0..<50 {
            var probe = motion
            let middle = (low + high) / 2
            if probe.value(at: middle)[0] < 0.5 { low = middle } else { high = middle }
        }
        return low
    }

    @Test func aViewThatComesAndGoesFades() throws {
        let model = Model()
        let scene = try Scene(One(model: model))
        scene.change { model.shown = true }
        #expect(abs(try #require(scene.boxes(at: 200 + half)[20]?.first) - 0.5) < 0.01)
        #expect(scene.boxes(at: 201)[20] == [1])
        scene.change { model.shown = false }
        #expect(abs(try #require(scene.boxes(at: 200 + half)[20]?.first) - 0.5) < 0.01)
        #expect(scene.boxes(at: 200.19)[20] != nil)
        #expect(scene.boxes(at: 201)[20] == nil)
    }

    @Test func identityAndNoAnimationDoNotFade() throws {
        for (transition, animation) in [(AnyTransition.identity, Animation.easeOut(duration: 0.2)), (nil, nil)]
            as [(AnyTransition?, Animation?)]
        {
            let model = Model()
            let scene = try Scene(One(model: model, transition: transition))
            scene.change(animation) { model.shown = true }
            #expect(scene.boxes(at: 200.05)[20] == [1])
            scene.change(animation) { model.shown = false }
            #expect(scene.boxes(at: 200.05)[20] == nil)
        }
    }

    @Test func bothBranchesElementsAndAnIdFade() throws {
        let model = Model()
        let branches = try Scene(Branches(model: model))
        branches.change { model.shown = true }
        var seen = branches.boxes(at: 200 + half)
        #expect(abs(try #require(seen[20]?.first) - 0.5) < 0.01)
        #expect(abs(try #require(seen[30]?.first) - 0.5) < 0.01)

        let elements = try Scene(Elements(model: model))
        elements.change { model.items = [2, 3] }
        seen = elements.boxes(at: 200 + half)
        #expect(seen[20] == [1])
        #expect(abs(try #require(seen[10]?.first) - 0.5) < 0.01)
        #expect(abs(try #require(seen[30]?.first) - 0.5) < 0.01)

        let renamed = try Scene(Renamed(model: model))
        renamed.change { model.id = 1 }
        let both = try #require(renamed.boxes(at: 200 + half)[20])
        #expect(both.count == 2 && both.allSatisfy { abs($0 - 0.5) < 0.01 })
    }

    @Test func aTransitionAskedForOverANewIdIsAllThatPlays() throws {
        let model = Model()
        let faded = try Scene(Asked(model: model, transition: .opacity))
        faded.change { model.id = 1 }
        let both = try #require(faded.boxes(at: 200 + half)[20])
        #expect(both.count == 2 && both.allSatisfy { abs($0 - 0.5) < 0.01 })

        let still = try Scene(Asked(model: model, transition: .identity))
        still.change { model.id = 2 }
        #expect(still.boxes(at: 200 + half)[20] == [1])
    }

    @Test func aTransactionOnTheContentStopsTheFade() throws {
        let model = Model()
        let scene = try Scene(Stilled(model: model))
        scene.change { model.shown = true }
        #expect(scene.boxes(at: 200 + half)[20] == [1])
        _ = scene.boxes(at: 201)
        scene.change { model.shown = false }
        #expect(scene.boxes(at: 200 + half)[20] == nil)
    }

    @Test func aTransactionOutsideAppliesOnceBothWays() throws {
        let model = Model()
        let scene = try Scene(Slowed(model: model))
        for (shown, seen) in [(true, 0.25), (false, 0.75)] {
            scene.change(.linear(duration: 0.2)) { model.shown = shown }
            #expect(abs(try #require(scene.boxes(at: 200.1)[20]?.first) - seen) < 0.01, "\(shown)")
            _ = scene.boxes(at: 201)
        }
    }

    @Test func aMatchedViewDoesNotFade() throws {
        let model = Model()
        let scene = try Scene(Matched(model: model))
        scene.change { model.shown = true }
        // (one box, on its way from 30 wide to 20, and no copy of the old one)
        #expect(Array(scene.boxes(at: 200 + half).values) == [[1]])
    }

    @Test func whatASheetOpensWithDoesNotFade() throws {
        let model = Model()
        let scene = try Scene(Sheeted(model: model))
        scene.change { model.shown = true }
        let seen = try #require(scene.boxes(at: 200 + half)[20])
        #expect(seen.allSatisfy { $0 == 1 })
    }

    @Test func aListsRowsFade() throws {
        let model = Model()
        let scene = try Scene(Listed(model: model))
        for (items, row) in [([1, 2, 3], 30), ([1, 3], 20)] {
            scene.change { model.items = items }
            let seen = scene.boxes(at: 200 + half)
            #expect(seen[10] == [1])
            #expect(abs(try #require(seen[row]?.first) - 0.5) < 0.01, "\(items)")
            _ = scene.boxes(at: 201)
        }
    }

    @Test func aViewsOwnTransitionPlaysBesideOneThatFades() throws {
        let model = Model()
        let scene = try Scene(Beside(model: model))
        for shown in [true, false] {
            scene.change { model.shown = shown }
            let seen = scene.boxes(at: 200 + half)
            #expect(abs(try #require(seen[20]?.first) - 0.5) < 0.01, "\(shown)")
            #expect(seen[30] == [1], "\(shown)")
            _ = scene.boxes(at: 201)
        }
    }

    @Test func onlyTheOutermostChangingViewFades() throws {
        let model = Model()
        let scene = try Scene(Nested(model: model))
        for shown in [true, false] {
            scene.change { model.shown = shown }
            let seen = scene.boxes(at: 200 + half)
            // (each once, by the outer fade alone)
            // (an explicit transition inside does not play under it)
            for width in [20, 30, 40] {
                #expect(seen[width]?.count == 1, "\(width) \(shown)")
                #expect(abs(try #require(seen[width]?.first) - 0.5) < 0.01, "\(width) \(shown)")
            }
            _ = scene.boxes(at: 201)
        }
    }

    @Test func aViewInsideOneThatStaysFadesAlone() throws {
        let model = Model()
        model.shown = true
        model.inner = false
        let scene = try Scene(Nested(model: model))
        scene.change { model.inner = true }
        let seen = scene.boxes(at: 200 + half)
        #expect(seen[20] == [1])
        #expect(abs(try #require(seen[30]?.first) - 0.5) < 0.01)
    }

    @Test func aSiblingThatComesDoesNotFadeTheOthers() throws {
        let model = Model()
        model.shown = true
        let scene = try Scene(Among(model: model))
        for other in [true, false] {
            scene.change { model.other = other }
            let seen = scene.boxes(at: 200 + half)
            #expect(seen[20] == [1])
            #expect(seen[40] == [1])
            #expect(abs(try #require(seen[30]?.first) - 0.5) < 0.01)
            _ = scene.boxes(at: 201)
        }
    }

    @Test func aViewUnderTwoConditionsFadesByEither() throws {
        let model = Model()
        let scene = try Scene(Held(model: model))
        for shown in [true, false] {
            scene.change { model.shown = shown }
            #expect(abs(try #require(scene.boxes(at: 200 + half)[20]?.first) - 0.5) < 0.01)
            _ = scene.boxes(at: 201)
        }
    }

    @Test func whatIsThereFromTheStartDoesNotFadeIn() throws {
        let model = Model()
        model.shown = true
        let scene = try Scene(One(model: model))
        scene.change { model.other = true }
        #expect(scene.boxes(at: 200.05)[20] == [1])
    }
}
