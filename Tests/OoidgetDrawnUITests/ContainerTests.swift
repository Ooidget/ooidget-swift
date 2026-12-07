import Foundation
import Testing

@testable import OoidgetDrawnUI

private struct Cells: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
            ForEach(0..<5, id: \.self) { Text("cell \($0)") }
        }
        .frame(width: 330)
    }
}

private struct Table: View {
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
            GridRow {
                Text("a")
                Text("one")
            }
            GridRow {
                Text("longer label")
                Text("two")
            }
        }
    }
}

private struct Folding: View {
    @State private var open = false
    @State private var picked = "one"
    @State private var changes: [String] = []
    @State private var sheet = false
    var body: some View {
        VStack {
            DisclosureGroup("More", isExpanded: $open) { Text("hidden text") }
            TabView(selection: $picked) {
                Tab("One", systemImage: "1.circle", value: "one") { Text("first page") }
                Tab("Two", systemImage: "2.circle", value: "two") { Text("second page") }
            }
            Text("changes \(changes.joined(separator: ","))")
            Button("Sheet") { sheet = true }
        }
        .onChange(of: picked) { old, new in changes.append("\(old)>\(new)") }
        .sheet(isPresented: $sheet) { Button("Close sheet") { sheet = false } }
    }
}

@MainActor @Suite struct ContainerTests {
    @Test func anAdaptiveGridFitsAsManyColumnsAsTheWidthAllows() throws {
        let view = try Driven(Cells(), size: CGSize(width: 360, height: 300))
        let lines = view.frame.lines.filter { $0.words.hasPrefix("cell") }
        #expect(lines.count == 5)
        // (330 wide, 100 least and 10 between: three columns, then a second row of two)
        #expect(Set(lines.map { $0.frame.minY.rounded() }).count == 2)
        #expect(Set(lines.map { ($0.frame.midX / 20).rounded() }).count == 3)
    }

    @Test func aGridMakesEachColumnAsWideAsItsWidestCell() throws {
        let view = try Driven(Table(), size: CGSize(width: 300, height: 100))
        let lines = view.frame.lines
        let one = try #require(lines.first { $0.words == "one" }).frame.minX
        let two = try #require(lines.first { $0.words == "two" }).frame.minX
        #expect(abs(one - two) < 0.5)
        let long = try #require(lines.first { $0.words == "longer label" }).frame
        #expect(one > long.maxX)
    }

    @Test func disclosureTabsChangesAndSheetsWork() throws {
        let view = try Driven(Folding(), size: CGSize(width: 400, height: 400))
        #expect(!view.texts.contains("hidden text") && view.texts.contains("first page"))
        view.click(try view.element("More"))
        #expect(view.texts.contains("hidden text"))
        view.click(try view.element("Two"))
        #expect(view.texts.contains("second page") && !view.texts.contains("first page"))
        #expect(view.texts.contains("changes one>two"))
        view.click(try view.element("Sheet"))
        _ = try view.element("Close sheet")
        view.click(try view.element("Close sheet"))
        #expect(!view.frame.elements.contains { $0.label == "Close sheet" })
    }
}
