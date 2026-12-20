import Foundation
import Observation
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

@MainActor @Observable private final class Page {
    var typed = ""
    var rows = 0
    var asked = 0
    var downs = 0
}

/// A search field over a list of the app's own, one `FocusState` between them: the list has the keys first, and takes
/// them back when the app asks.
private struct SearchedRows: View {
    enum Part: Hashable { case search, list }
    let page: Page
    @FocusState private var focus: Part?
    var body: some View {
        VStack(spacing: 10) {
            TextField("Search", text: Binding(get: { page.typed }, set: { page.typed = $0 }))
                .textFieldStyle(.plain)
                .focused($focus, equals: .search)
                .frame(width: 200, height: 30)
            VStack(spacing: 0) {
                ForEach(0..<3) { n in
                    Text("Row \(n)").frame(width: 200, height: 40)
                        .onTapGesture {
                            page.rows += 1
                            page.asked += 1
                        }
                }
            }
            .focusable()
            .focused($focus, equals: .list)
            .onKeyPress(.downArrow) {
                page.downs += 1
                return .handled
            }
            Text(focus == .search ? "search has it" : focus == .list ? "list has it" : "no one has it")
        }
        .onAppear { focus = .list }
        .onChange(of: page.asked) { focus = .list }
    }
}

@MainActor @Suite struct SharedFocusTests {
    @Test func oneFocusStateGoesBetweenAFieldAndAFocusableView() throws {
        let page = Page()
        let view = try Driven(SearchedRows(page: page))
        func has(_ who: String) -> Bool { view.host.render().texts.contains("\(who) has it") }
        #expect(has("list"))
        view.press(VirtualKey.down)
        #expect(page.downs == 1)
        view.click(try view.element("Search"))
        #expect(has("search"))
        view.type("ak")
        #expect(page.typed == "ak")
        // (a row clicked: the app gives the list the keys)
        let row = try #require(view.host.render().boxes.first { $0.label == "Row 1" }).frame
        view.host.click(CGPoint(x: row.midX, y: row.midY))
        #expect(page.rows == 1)
        #expect(has("list"))
        view.press(VirtualKey.down)
        #expect(page.downs == 2)
        view.click(try view.element("Search"))
        #expect(has("search"))
        view.type("47")
        #expect(page.typed == "ak47")
    }

    @Test func aRangeGivesAViewForEachOfItsNumbers() throws {
        let view = try Driven(HStack { ForEach(1..<4) { Text("n\($0)") } })
        #expect(view.texts == ["n1", "n2", "n3"])
    }

    @Test func theSymbolsOfSmallButtonsHaveDrawings() throws {
        let names = ["xmark", "plus", "chevron.left", "chevron.right"]
        let view = try Driven(HStack { ForEach(names, id: \.self) { Image(systemName: $0) } })
        #expect(view.frame.missingSymbols.isEmpty)
    }
}
