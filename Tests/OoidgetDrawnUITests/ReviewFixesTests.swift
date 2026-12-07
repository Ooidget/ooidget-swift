import Foundation
import OoidgetAppKit
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// Ten points a character, counting what it is asked to measure.
private final class Counting: TextMeasuring {
    var measured = 0
    func width(_ text: String, font: Font) -> Double {
        measured += text.count
        return Double(text.count) * 10
    }
}

private struct Choosing: View {
    let log: Log
    @State private var shown = true

    var body: some View {
        Text("body")
            .alert("Sure?", isPresented: $shown) {
                Button("First") { log.lines.append("first") }
                Button("Second") { log.lines.append("second") }
                Button("Delete", role: .destructive) { log.lines.append("delete") }.disabled(true)
            } message: {
                Text("message")
            }
    }
}

private struct Pulling: View {
    var body: some View {
        Menu {
            Section("Group") {
                Button("One") {}
                Button("Two") {}
            }
            Button("Three") {}
        } label: {
            Text("More")
        }
    }
}

private struct Checking: View {
    @State private var on = false
    var body: some View {
        Toggle("a label long enough to need several lines of this width", isOn: $on).frame(width: 100)
    }
}

private struct Going: View {
    let log: Log
    var body: some View { Text("going").onDisappear { log.lines.append("gone") } }
}

@MainActor @Suite struct ReviewFixesTests {
    @Test func aToggleLabelIsPlacedAtTheWidthItWasMeasuredAt() throws {
        let view = try Driven(Checking(), size: CGSize(width: 100, height: 200))
        // (a checkbox takes 20 beside its label)
        let widest = view.frame.lines.map(\.frame.width).max() ?? 0
        #expect(widest <= 80.5)
    }

    @Test func everyButtonOfAMenuSectionIsAChoice() throws {
        let view = try Driven(Pulling())
        view.click(try view.element("More"))
        #expect(["One", "Two", "Three"].allSatisfy { view.texts.contains($0) })
    }

    @Test func returnPressesTheFirstButtonOfAnAlertAndADisabledOneNothing() throws {
        let log = Log()
        let view = try Driven(Choosing(log: log))
        _ = view.frame
        view.press(VirtualKey.enter)
        #expect(log.lines == ["first"])
        let again = try Driven(Choosing(log: log))
        _ = again.frame
        again.click(try again.element("Delete"))
        #expect(log.lines == ["first"])
    }

    @Test func tabStaysUnderAnAlertThatHoldsNoField() throws {
        let view = try Driven(Choosing(log: Log()))
        _ = view.frame
        #expect(view.host.handle(.key(key: VirtualKey.tab, modifiers: .init())))
    }

    @Test func twoIdsThatDifferOnlyInTheirEscapingStayApart() {
        #expect(Context.step("/") != Context.step("%2F"))
        #expect(Context.step("a/b").contains("/") == false)
    }

    @Test func aNewlineOfAnyKindBreaksALine() {
        let node = TextNode(spans: [Span(text: "one\r\ntwo\rthree\u{2028}four")], environment: EnvironmentValues())
        #expect(node.lines(1000, Counting()).map { $0.map(\.text).joined() } == ["one", "two", "three", "four"])
    }

    @Test func aLongLineIsMeasuredWordByWordNotAgainAtEveryWord() {
        let words = (0..<300).map { "word\($0)" }.joined(separator: " ")
        let measure = Counting()
        _ = TextNode(spans: [Span(text: words)], environment: EnvironmentValues()).lines(nil, measure)
        #expect(measure.measured < words.count * 3)
    }

    @Test func pathDataWithTabsAndReturnsReadsAsWithSpaces() {
        let plain = SVGPath.parsed("M 1 2 L 3 4 Z", scale: 1, origin: .zero)
        let rough = SVGPath.parsed("M\t1\r\n2\tL 3,4\tZ", scale: 1, origin: .zero)
        #expect(plain.path.verbs == rough.path.verbs)
        #expect(rough.rest.isEmpty)
    }

    @Test func pathDataThatIsNotReadToTheEndSaysWhereItStopped() {
        let parsed = SVGPath.parsed("M 0 0 L 1 1 R 2 2 3 3", scale: 1, origin: .zero)
        #expect(parsed.path.verbs.count == 2)
        #expect(parsed.rest == "R 2 2 3 3")
    }

    @Test func aHostedViewThatLeavesItsWindowEndsWhatItStarted() throws {
        let log = Log()
        let view = try Driven(Going(log: log))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100))
        window.contentView = NSHostingView(host: view.host)
        _ = window._display()
        #expect(log.lines.isEmpty)
        window.close()
        #expect(log.lines == ["gone"])
    }
}
