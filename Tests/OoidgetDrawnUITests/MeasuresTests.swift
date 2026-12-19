import Foundation
import Testing

@testable import OoidgetDrawnUI

/// Ten points a character.
private struct Tens: TextMeasuring {
    func width(_ text: String, font: Font) -> Double { Double(text.count) * 10 }
}

private struct Chosen: View {
    @State private var choice: String? = "one"

    var body: some View {
        NavigationSplitView {
            List(selection: $choice) {
                ForEach(["one", "two"], id: \.self) { Text($0).tag($0) }
            }
        } detail: {
            Form {
                Section("Header") { Text("row") }
            }
            .formStyle(.grouped)
        }
        .frame(width: 600, height: 300)
    }
}

/// A label in a sidebar and in a form, each beside a row of words alone, which says where the rows' content starts.
private struct Marked: View {
    var body: some View {
        NavigationSplitView {
            List {
                Text("Plain side")
                Label("Side", systemImage: "wide")
            }
        } detail: {
            Form {
                Section {
                    Text("Plain row")
                    Label("Row", systemImage: "wide")
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 600, height: 300)
    }
}

/// Measures fitted to the Mac's reference frames.
@MainActor @Suite struct MeasuresTests {
    private func text(_ words: String) -> TextNode {
        TextNode(spans: [Span(text: words)], environment: EnvironmentValues())
    }

    /// Runs `body` with a symbol "wide" that takes 20 by 14 points at 13.
    private func withAWideSymbol(
        height: Double = 14, sizes: [Double: CGSize]? = nil, _ body: () throws -> Void
    ) rethrows {
        let before = Symbols.provider
        defer { Symbols.provider = before }
        Symbols.provider = { name in
            guard name == "wide" else { return before(name) }
            return SymbolDrawing(side: 16, lineWidth: 1, sizes: sizes ?? [13: CGSize(width: 20, height: height)])
        }
        try body()
    }

    private func room(_ name: String, _ points: Double) -> CGSize {
        SymbolNode(name: name, size: points, color: .primary, tint: nil)
            .measured(Proposal(width: nil, height: nil), Tens())
    }

    @Test func aSymbolTakesTheRoomItWasMeasuredAtAndASquareWithNone() {
        withAWideSymbol {
            #expect(room("wide", 13) == CGSize(width: 20, height: 14))
            // (a size not measured: the nearest, scaled)
            #expect(room("wide", 26) == CGSize(width: 40, height: 28))
            #expect(room("unmeasured", 13) == CGSize(width: 16, height: 16))
        }
    }

    @Test func aLabelsSymbolStandsMidwayInItsColumnAndTheLabelStartsWhereItDoes() throws {
        try withAWideSymbol {
            let boxes = try Driven(Marked(), size: CGSize(width: 600, height: 300)).frame.boxes
            func box(_ kind: String, _ words: String) throws -> CGRect {
                try #require(boxes.last { $0.role == kind && $0.label == words }?.frame, "no \(kind) \(words)")
            }
            // (a form: the symbol's middle 9 from the content's edge, the title 9 beyond its side)
            let row = try box("text", "Plain row").minX
            #expect(try box("label", "Row").minX == row + 9 - 10)
            #expect(try box("text", "Row").minX == row + 9 + 10 + 9)
            // (a sidebar: the middle at 13.5, the titles in a line at 30)
            let side = try box("text", "Plain side").minX
            #expect(try box("label", "Side").minX == side + 13.5 - 10)
            #expect(try box("text", "Side").minX == side + 30)
            #expect(try box("label", "Side").height == 20)
        }
    }

    @Test func aFormsRowIsNoTallerForASymbolTallerThanItsLine() throws {
        try withAWideSymbol(height: 22) {
            let boxes = try Driven(Marked(), size: CGSize(width: 600, height: 300)).frame.boxes
            let label = try #require(boxes.last { $0.role == "label" && $0.label == "Row" })
            #expect(label.frame.height == 16)
        }
    }

    @Test func anEmptyViewsLargeSymbolIsTwentyPointsAboveItsTitle() throws {
        try withAWideSymbol(sizes: [36: CGSize(width: 50, height: 40)]) {
            let view = ContentUnavailableView("Nothing", systemImage: "wide").frame(width: 400, height: 300)
            let boxes = try Driven(view, size: CGSize(width: 400, height: 300)).frame.boxes
            let label = try #require(boxes.last { $0.role == "label" && $0.label == "Nothing" })
            // (the symbol's 40, the gap of 21 that makes the Mac's 80 of it with a title3's line of 19)
            #expect(label.frame.height == 80)
        }
    }

    @Test func aLineBrokenAtASpaceKeepsTheSpacesWidth() {
        let node = text("abcd ef")
        #expect(node.measured(Proposal(width: 60, height: nil), Tens()).width == 50)
        // (never wider than what was offered)
        #expect(node.measured(Proposal(width: 45, height: nil), Tens()).width == 45)
        #expect(node.measured(Proposal(width: nil, height: nil), Tens()).width == 70)
    }

    @Test func aWidthGoesUpToAHalfPoint() {
        struct Odd: TextMeasuring {
            func width(_ text: String, font: Font) -> Double { 10.2 }
        }
        #expect(text("a").measured(Proposal(width: nil, height: nil), Odd()).width == 10.5)
    }

    @Test func aSelectedSidebarRowAndAFormsHeaderAreSemibold() throws {
        let lines = try Driven(Chosen(), size: CGSize(width: 600, height: 300)).frame.lines
        let weights = Dictionary(lines.map { ($0.words, $0.weight) }) { first, _ in first }
        #expect(weights["one"] == 600)
        #expect(weights["two"] == 400)
        #expect(weights["Header"] == 600)
        #expect(weights["row"] == 400)
    }
}
