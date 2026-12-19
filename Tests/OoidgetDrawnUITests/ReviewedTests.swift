import Foundation
import Observation
import OoidgetKit
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

@Observable private final class Model {
    var name = "first"
}

private struct Watching: View {
    let model: Model
    @State private var picked: Int?
    @State private var changes = 0

    var body: some View {
        VStack {
            Text(model.name)
            Text("changes \(changes)")
            Button("Pick") { picked = 1 }
        }
        .onChange(of: picked) { changes += 1 }
    }
}

private struct Helped: View {
    var body: some View {
        VStack {
            ForEach(["one", "two"], id: \.self) { Text($0) }.help("the same words")
        }
    }
}

private struct Loading: View {
    @State private var said = "loading"

    var body: some View {
        Text(said).task { said = "loaded" }
    }
}

private struct Uneven: View {
    var body: some View {
        VStack(alignment: .leading) {
            Text("Title")
            HStack(spacing: 6) {
                Text("a b")
                Text("a much longer neighbour of it")
            }
        }
    }
}

/// Ten points a character.
private struct Typewriter: TextMeasuring {
    func width(_ text: String, font: Font) -> Double { Double(text.count) * 10 }
}

@MainActor @Suite struct ReviewedTests {
    @Test func aWordCutAtTheLineLimitGainsNoSpace() {
        var environment = EnvironmentValues()
        environment.lineLimit = 1
        environment.truncationMode = .head
        let node = TextNode(spans: [Span(text: "/one/long/path/without/spaces")], environment: environment)
        let line = node.lines(120, Typewriter())[0].map(\.text).joined()
        #expect(line == "…hout/spaces")
    }

    @Test func runsThatTouchGainNoSpaceAtTheLineLimit() {
        var environment = EnvironmentValues()
        environment.lineLimit = 1
        let node = TextNode(spans: [Span(text: "foo"), Span(text: "bar", bold: true)], environment: environment)
        #expect(node.lines(55, Typewriter())[0].map(\.text).joined() == "foob…")
    }

    @Test func aViewThatFillsStillTakesWhatItsNeighbourLeaves() {
        // (as a list: 40 wide where nothing is asked, else all it is offered)
        let filling = DrawnNode(
            { proposal, _ in
                CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 40, height: 10)
            }, { _, _ in })
        let fixed = DrawnNode({ _, _ in CGSize(width: 20, height: 10) }, { _, _ in })
        let row = StackNode(axis: .horizontal, spacing: 0, alignment: .center, children: [filling, fixed])
        #expect(row.size(Proposal(width: 200, height: 10), Typewriter()).width == 200)
    }

    @Test func aLabeledRowIsAsHighAsItsSharedBaselineNeeds() {
        func block(_ height: Double, baseline: Double) -> Node {
            FrameNode(
                DrawnNode({ _, _ in CGSize(width: 10, height: baseline) }, { _, _ in }), width: .init(),
                height: .init(fixed: height), alignment: .top)
        }
        // (baselines 4 and 12 down: the first drops by 8, and reaches 8 + 20)
        let row = LabeledNode(label: block(20, baseline: 4), content: block(16, baseline: 12))
        let size = row.size(Proposal(width: 100, height: nil), Typewriter())
        #expect(size.height == 28)
        #expect(row.baseline(size, Typewriter()) == 12)
    }

    @Test func substitutesAreScaledBetweenTheFittedSizesAndLevelBeyondThem() {
        func scale(_ size: Double, _ weight: Int = 400) -> Double {
            SubstituteFit.size(Font(size: size, weight: weight)) / size
        }
        #expect(abs(scale(13) - 0.9834) < 1e-9)
        #expect(abs(scale(14) - (0.9834 + 0.9635) / 2) < 1e-9)
        #expect(abs(scale(13, 500) - (0.9834 + 1.0035) / 2) < 1e-9)
        #expect(abs(scale(8) - scale(10)) < 1e-9)
        #expect(abs(scale(40, 900) - scale(26, 700)) < 1e-9)
    }

    @Test func wordsThatAllFitAreNotWrappedForAnEvenShare() throws {
        let view = try Driven(Uneven())
        let boxes = view.host.render().boxes.filter { $0.role == "text" }
        #expect(boxes.map(\.frame.height).allSatisfy { $0 == boxes[0].frame.height })
    }

    @Test func linesAreAsHighAsTheMacs() {
        // (11: a SwiftUI text's, tango tasks/linux/oracle's h4_words_small_*)
        #expect([10, 11, 13, 15, 17].map { Font(size: $0).line.height } == [12, 14, 16, 18, 20])
        #expect(Font.caption.line.height == 13)
    }

    @Test func settlingWaitsForTheViewsTasks() async throws {
        let view = try Driven(Loading())
        await view.host.settle()
        #expect(view.texts.contains("loaded"))
    }

    @Test func oneChangeOfAnObservedObjectAsksForOneFrameHoweverManyWereDrawn() async throws {
        let model = Model()
        let view = try Driven(Watching(model: model))
        for _ in 0..<20 { view.host.render() }
        // (the trackers of frames gone by were let go as the next was drawn)
        for _ in 0..<4 { await Task.yield() }
        var asked = 0
        view.host.changed = { asked += 1 }
        model.name = "second"
        for _ in 0..<4 { await Task.yield() }
        #expect(asked == 1)
        #expect(view.texts.contains("second"))
    }

    @Test func anOptionalsFirstValueIsNoChange() throws {
        let view = try Driven(Watching(model: Model()))
        #expect(view.texts.contains("changes 0"))
        view.click(try view.element("Pick"))
        #expect(view.texts.contains("changes 1"))
    }

    @Test func aButtonCoveredWhileHeldDoesNothing() throws {
        let view = try Driven(Watching(model: Model()))
        let pick = try view.element("Pick").frame
        view.host.render()
        view.host.handle(.down(x: pick.midX, y: pick.midY, w: 0, h: 0, modifiers: .init()))
        view.host.handle(.up(x: 1, y: 1, w: 0, h: 0, modifiers: .init()))
        #expect(view.texts.contains("changes 0"))
    }

    @Test func aModifierOnSeveralViewsMakesAPartOfEach() throws {
        let view = try Driven(Helped())
        view.host.render()
        #expect(Set(view.host.tooltipParts).count == 2)
    }
}
