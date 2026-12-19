import Combine
import Foundation
import Observation
import OoidgetAppKit
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// What a test's view is told, and what it shows.
@MainActor @Observable private final class Model {
    var items = ["a", "b", "c", "d", "e"]
    var one: String?
    var several: Set<String> = []
    var open = true
    var opened: [Set<String>] = []
    var deleted = 0
    var tab = 1
    var path: [Int] = []
    var sort = [KeyPathComparator(\Person.name)]
}
private struct Person: Identifiable {
    let id: Int
    let name: String
}

private let size = CGSize(width: 240, height: 300)

@MainActor extension Driven {
    fileprivate func row(_ label: String) throws -> CGRect { try element(label, role: "row").frame }
    fileprivate func press(at point: CGPoint, shift: Bool = false, ctrl: Bool = false) {
        let held = SlotEvent.Modifiers(shift: shift, ctrl: ctrl)
        host.handle(.down(x: point.x, y: point.y, w: 0, h: 0, modifiers: held))
        host.handle(.up(x: point.x, y: point.y, w: 0, h: 0, modifiers: held))
    }
    fileprivate func pressRow(_ label: String, shift: Bool = false, ctrl: Bool = false) throws {
        let row = try row(label)
        press(at: CGPoint(x: row.midX, y: row.midY), shift: shift, ctrl: ctrl)
    }
    fileprivate func line(_ words: String) throws -> CGRect {
        try #require(frame.lines.first { $0.words == words }, "no \(words)").frame
    }
}

private struct Several: View {
    @Bindable var model: Model
    var body: some View {
        List(selection: $model.several) { ForEach(model.items, id: \.self) { Text($0).tag($0) } }
            .onDeleteCommand { model.deleted += 1 }
    }
}

private struct One: View {
    @Bindable var model: Model
    var body: some View {
        List(selection: $model.one) {
            ForEach(model.items, id: \.self) { Text($0).tag($0) }
                .onMove { model.items.move(from: $0, to: $1) }
        }
        .contextMenu(forSelectionType: String.self) { chosen in
            Button("Use \(chosen.sorted().joined(separator: "+"))") { model.opened.append(chosen) }
        } primaryAction: {
            model.opened.append($0)
        }
    }
}

extension Array {
    /// As SwiftUI's `move(fromOffsets:toOffset:)`.
    fileprivate mutating func move(from source: IndexSet, to: Int) {
        let moved = source.map { self[$0] }
        let before = source.filter { $0 < to }.count
        for index in source.reversed() { remove(at: index) }
        insert(contentsOf: moved, at: to - before)
    }
}

@MainActor @Suite struct ListTests {
    private func tops<V: View>(_ view: V, _ words: [String]) throws -> [CGPoint] {
        let driven = try Driven(view, size: size)
        return try words.map { try driven.line($0).origin }
    }

    /// The Mac's, in tango's tasks/linux/oracle (`h5_rows_*_rows` and `_sections`).
    @Test func eachStyleHasItsOwnRows() throws {
        let rows = Group {
            Text("First")
            Text("Second")
        }
        let words = ["First", "Second"]
        func points(_ x: Double, _ first: Double, _ second: Double) -> [CGPoint] {
            [CGPoint(x: x, y: first), CGPoint(x: x, y: second)]
        }
        #expect(try tops(List { rows }, words) == points(16, 14, 38))
        #expect(try tops(List { rows }.listStyle(.inset), words) == points(16, 14, 38))
        #expect(try tops(List { rows }.listStyle(.plain), words) == points(8, 4, 28))
        #expect(try tops(List { rows }.listStyle(.bordered), words) == points(7, 5, 29))
        #expect(try tops(List { rows }.listStyle(.sidebar), words) == points(16, 18, 50))
    }

    @Test func sectionsStandApartByTheStyle() throws {
        let sections = Group {
            Section("Header") { Text("First") }
            Section {
                Text("Second")
            } header: {
                Text("Other")
            } footer: {
                Text("Footer")
            }
        }
        let words = ["Header", "First", "Other", "Second"]
        #expect(try tops(List { sections }, words).map(\.y) == [7, 42, 89, 114])
        #expect(try tops(List { sections }.listStyle(.plain), words).map(\.y) == [7, 32, 59, 84])
        #expect(try tops(List { sections }.listStyle(.sidebar), words).map(\.y) == [15.5, 40, 79.5, 104])
        // (a sidebar shows no footer)
        #expect(try Driven(List { sections }, size: size).texts.contains("Footer"))
        #expect(try !Driven(List { sections }.listStyle(.sidebar), size: size).texts.contains("Footer"))
    }

    @Test func ofARowsInsetsTheNearestCountsAndItsContentStaysInTheMiddle() throws {
        let list = List {
            Text("First").listRowInsets(EdgeInsets(top: 10, leading: 30, bottom: 2, trailing: 0))
                .listRowInsets(EdgeInsets(top: 0, leading: 50, bottom: 0, trailing: 0))
            Text("Second")
        }
        #expect(try tops(list, ["First", "Second"]) == [CGPoint(x: 46, y: 20), CGPoint(x: 16, y: 50)])
    }

    @Test func aBadgeStandsAtTheRowsEndAndNoughtHasNone() throws {
        let driven = try Driven(
            List {
                Text("Inbox").badge(4)
                Text("Sent").badge(0)
            }, size: size)
        #expect(try abs(driven.line("4").maxX - 219.5) <= 0.5)
        #expect(!driven.texts.contains("0"))
    }

    @Test func severalRowsAreChosenWithTheKeysAMacHas() throws {
        let model = Model()
        let driven = try Driven(Several(model: model), size: size)
        try driven.pressRow("b")
        #expect(model.several == ["b"])
        try driven.pressRow("d", shift: true)
        #expect(model.several == ["b", "c", "d"])
        try driven.pressRow("c", ctrl: true)
        #expect(model.several == ["b", "d"])
        try driven.pressRow("a", ctrl: true)
        #expect(model.several == ["a", "b", "d"])
        try driven.pressRow("e")
        #expect(model.several == ["e"])
        driven.press(VirtualKey.up)
        #expect(model.several == ["d"])
        _ = driven.frame
        driven.host.handle(.key(key: VirtualKey.up, modifiers: .init(shift: true)))
        _ = driven.frame
        driven.host.handle(.key(key: VirtualKey.up, modifiers: .init(shift: true)))
        #expect(model.several == ["b", "c", "d"])
        _ = driven.frame
        driven.host.handle(.key(key: VirtualKey.down, modifiers: .init(shift: true)))
        #expect(model.several == ["c", "d"])
    }

    @Test func deleteIsOnlyForWhatIsChosen() throws {
        let model = Model()
        let driven = try Driven(Several(model: model), size: size)
        try driven.pressRow("b", ctrl: true)
        try driven.pressRow("b", ctrl: true)
        #expect(model.several.isEmpty)
        _ = driven.frame
        driven.press(VirtualKey.backspace)
        #expect(model.deleted == 0)
        try driven.pressRow("b")
        _ = driven.frame
        driven.press(VirtualKey.backspace)
        #expect(model.deleted == 1)
    }

    @Test func aDoubleClickDoesTheMenusPrimaryAction() throws {
        let model = Model()
        let driven = try Driven(One(model: model), size: size)
        try driven.pressRow("b")
        try driven.pressRow("c")
        #expect(model.opened.isEmpty)
        try driven.pressRow("c")
        #expect(model.opened == [["c"]])
        // (a third click begins again)
        try driven.pressRow("c")
        #expect(model.opened == [["c"]])
    }

    @Test func aRightClicksMenuIsForTheRowUnderIt() throws {
        let model = Model()
        let driven = try Driven(One(model: model), size: size)
        try driven.pressRow("b")
        let row = try driven.row("d")
        driven.host.handle(.context(x: row.midX, y: row.midY, w: 0, h: 0, modifiers: .init()))
        _ = driven.frame
        driven.click(try driven.element("Use d"))
        #expect(model.opened == [["d"]])
        #expect(model.one == "b")
    }

    @Test func aRowIsDraggedToAnotherPlace() throws {
        let model = Model()
        let driven = try Driven(One(model: model), size: size)
        func drag(_ from: String, to y: Double) throws {
            let start = try driven.row(from)
            let held = SlotEvent.Modifiers()
            driven.host.handle(.down(x: 100, y: start.midY, w: 0, h: 0, modifiers: held))
            driven.host.handle(.move(x: 100, y: y, w: 0, h: 0, modifiers: held))
            _ = driven.frame
            driven.host.handle(.up(x: 100, y: y, w: 0, h: 0, modifiers: held))
        }
        try drag("a", to: try driven.row("c").maxY - 2)
        #expect(model.items == ["b", "c", "a", "d", "e"])
        try drag("e", to: try driven.row("b").minY + 2)
        #expect(model.items == ["e", "b", "c", "a", "d"])
        // (a press that hardly moves, and a row put back, move nothing)
        try drag("b", to: try driven.row("b").midY + 9)
        #expect(model.items == ["e", "b", "c", "a", "d"])
        // (the line where a row would go comes once the pointer has gone 4 points, and goes with a drag called off)
        let still = driven.frame.bytes
        let middle = try driven.row("e").midY
        driven.host.handle(.down(x: 100, y: middle, w: 0, h: 0, modifiers: .init()))
        let pressed = driven.frame.bytes
        driven.host.handle(.move(x: 100, y: middle + 3, w: 0, h: 0, modifiers: .init()))
        #expect(driven.frame.bytes == pressed)
        driven.host.handle(.move(x: 100, y: middle + 9, w: 0, h: 0, modifiers: .init()))
        #expect(driven.frame.bytes != pressed)
        driven.host.handle(.cancel(modifiers: .init()))
        #expect(driven.frame.bytes == pressed && still != pressed)
    }

    @Test func allThatAreChosenAreDraggedTogether() throws {
        struct Movable: View {
            @Bindable var model: Model
            var body: some View {
                List(selection: $model.several) {
                    ForEach(model.items, id: \.self) { Text($0) }.onMove { model.items.move(from: $0, to: $1) }
                }
            }
        }
        let model = Model()
        let driven = try Driven(Movable(model: model), size: size)
        try driven.pressRow("a")
        try driven.pressRow("c", ctrl: true)
        let (start, end) = (try driven.row("c"), try driven.row("d"))
        driven.host.handle(.down(x: 100, y: start.midY, w: 0, h: 0, modifiers: .init()))
        driven.host.handle(.move(x: 100, y: end.maxY - 2, w: 0, h: 0, modifiers: .init()))
        driven.host.handle(.up(x: 100, y: end.maxY - 2, w: 0, h: 0, modifiers: .init()))
        #expect(model.items == ["b", "d", "a", "c", "e"])
        #expect(model.several == ["a", "c"])
        // (pressed and let go where it is, one of them is chosen alone)
        try driven.pressRow("c")
        #expect(model.several == ["c"])
    }

    @Test func aRowMadeOfDataIsChosenByItsId() throws {
        struct Plain: View {
            @Bindable var model: Model
            var body: some View {
                List(selection: $model.one) {
                    ForEach([1, 2], id: \.self) { number in
                        Section("Section \(number)") {
                            ForEach(["a\(number)", "b\(number)"], id: \.self) { name in
                                // (what is in a row is not the row)
                                HStack {
                                    Text(name)
                                    ForEach(["x", "y"], id: \.self) { Text($0).tag($0) }
                                }
                            }
                        }
                    }
                    ForEach([7], id: \.self) { Text("number \($0)") }
                    Text("no").tag("no").selectionDisabled()
                }
            }
        }
        let model = Model()
        let driven = try Driven(Plain(model: model), size: CGSize(width: 240, height: 400))
        #expect(driven.texts.contains("Section 2"))
        try driven.pressRow("b2 x y")
        #expect(model.one == "b2")
        // (an id of another type is nothing this list can choose, nor is a row that says it is not)
        try driven.pressRow("number 7")
        try driven.pressRow("no")
        #expect(model.one == "b2")
        driven.press(VirtualKey.down)
        #expect(model.one == "b2")
    }

    @Test func shiftSelectsFromWhatTheAppHasChosenSince() throws {
        let model = Model()
        let driven = try Driven(Several(model: model), size: size)
        try driven.pressRow("a")
        model.several = ["d"]
        _ = driven.frame
        driven.host.handle(.key(key: VirtualKey.down, modifiers: .init(shift: true)))
        #expect(model.several == ["d", "e"])
        // (and on from there, whichever way it goes)
        model.several = ["d"]
        for _ in 0..<2 {
            _ = driven.frame
            driven.host.handle(.key(key: VirtualKey.up, modifiers: .init(shift: true)))
        }
        #expect(model.several == ["b", "c", "d"])
        model.several = ["b"]
        try driven.pressRow("c", shift: true)
        #expect(model.several == ["b", "c"])
    }

    @Test func aGridInARowKeepsItsColumns() throws {
        let grid = Grid {
            ForEach(["a", "b"], id: \.self) { name in
                GridRow {
                    Text(name)
                    Text("wide " + name)
                }
            }
        }
        let driven = try Driven(List { grid }, size: size)
        #expect(try driven.line("a").midY == driven.line("wide a").midY)
    }

    @Test func anElementsTwoRowsStayApartInAMotion() throws {
        struct Pairs: View {
            @Bindable var model: Model
            var body: some View {
                VStack {
                    List(selection: $model.one) {
                        ForEach(["x"], id: \.self) {
                            Text("first " + $0)
                            Text("second " + $0)
                        }
                    }
                    Text(model.open ? "open" : "closed")
                }
            }
        }
        let model = Model()
        let driven = try Driven(Pairs(model: model), size: size)
        let before = [try driven.line("first x"), try driven.line("second x")]
        withAnimation(.linear(duration: 10)) { model.open = false }
        let frame = driven.frame
        #expect(frame.texts.contains("closed"))
        #expect(["first x", "second x"].compactMap { name in frame.lines.first { $0.words == name }?.frame } == before)
    }

    @Test func aClosedSectionKeepsItsHeader() throws {
        struct Closing: View {
            @Bindable var model: Model
            let grouped: Bool
            @ViewBuilder private var parts: some View {
                Section(isExpanded: $model.open) {
                    Text("Inside")
                } header: {
                    Text("Header")
                }
                Section("Empty") {}
            }
            var body: some View {
                if grouped { Form { parts }.formStyle(.grouped) } else { List { parts } }
            }
        }
        for grouped in [true, false] {
            let model = Model()
            let driven = try Driven(Closing(model: model, grouped: grouped), size: size)
            driven.click(try driven.element("Header", role: "button"))
            #expect(!driven.texts.contains("Inside") && !driven.texts.contains("Empty"))
            driven.click(try driven.element("Header", role: "button"))
            #expect(driven.texts.contains("Inside"))
        }
    }

    @Test func alternatingRowsMayBeTurnedOffInATable() throws {
        let table = Table([Person(id: 1, name: "Ada"), Person(id: 2, name: "Bob")]) {
            TableColumn("Name", value: \Person.name)
        }
        let plain = try Driven(table, size: size).frame.bytes
        #expect(try Driven(table.alternatingRowBackgrounds(.disabled), size: size).frame.bytes != plain)
        #expect(try Driven(table.alternatingRowBackgrounds(.automatic), size: size).frame.bytes == plain)
    }

    @Test func nothingInAListATabViewOrATableIsDrawn() throws {
        _ = try Driven(List {}, size: size).frame
        _ = try Driven(List { Text("narrow") }.frame(width: 5), size: size).frame
        _ = try Driven(TabView {}, size: size).frame
        _ = try Driven(Table([Person]()) { TableColumn("Name", value: \Person.name) }, size: size).frame
    }

    @Test func aGroupIsRowsOfItsList() throws {
        struct Grouped: View {
            @Bindable var model: Model
            var body: some View {
                List {
                    DisclosureGroup("Details", isExpanded: $model.open) { Text("Inside") }
                    Text("After")
                }
            }
        }
        let model = Model()
        let driven = try Driven(Grouped(model: model), size: size)
        #expect(try driven.line("Details").origin == CGPoint(x: 25, y: 14))
        #expect(try driven.line("Inside").origin == CGPoint(x: 38, y: 38))
        #expect(try driven.line("After").origin == CGPoint(x: 25, y: 62))
        // (its words do nothing, its mark closes it)
        driven.press(at: CGPoint(x: 60, y: 22))
        #expect(model.open)
        driven.click(try driven.element("Details", role: "button"))
        #expect(!model.open)
        #expect(try driven.line("After").origin == CGPoint(x: 25, y: 38))
    }

    @Test func aTreeOpensRowByRow() throws {
        struct Leaf: Identifiable {
            let id: String
            var under: [Leaf]?
        }
        let tree = [Leaf(id: "root", under: [Leaf(id: "branch", under: [Leaf(id: "leaf")])]), Leaf(id: "other")]
        let driven = try Driven(List(tree, children: \.under) { Text($0.id) }, size: size)
        #expect(!driven.texts.contains("branch"))
        driven.click(try driven.element("root", role: "button"))
        driven.click(try driven.element("branch", role: "button"))
        #expect(try driven.line("leaf").minX == 25 + 2 * 13)
        #expect(driven.frame.elements.filter { $0.role == "button" }.map(\.label) == ["root", "branch"])
    }
}

@MainActor @Suite struct TabAndStackTests {
    @Test func aTabViewWithNoSelectionKeepsItsOwn() throws {
        let view = TabView {
            Text("first page").tabItem { Label("One", systemImage: "star") }
            Text("second page").tabItem { Text("Two") }
        }
        let driven = try Driven(view, size: size)
        #expect(driven.texts.contains("first page") && !driven.texts.contains("second page"))
        driven.click(try driven.element("Two"))
        #expect(driven.texts.contains("second page") && !driven.texts.contains("first page"))
    }

    @Test func aTabIsChosenByItsViewsTag() throws {
        struct Tabs: View {
            @Bindable var model: Model
            var body: some View {
                TabView(selection: $model.tab) {
                    Text("first page").tabItem { Text("One") }.tag(1)
                    Text("second page").tag(2).tabItem { Text("Two") }
                }
            }
        }
        let model = Model()
        let driven = try Driven(Tabs(model: model), size: size)
        driven.click(try driven.element("Two"))
        #expect(model.tab == 2 && driven.texts.contains("second page"))
        model.tab = 1
        #expect(driven.texts.contains("first page"))
    }

    @Test func onlyTheTabShownIsThere() throws {
        struct Counting: View {
            let model: Model
            let name: String
            @State private var count = 0
            var body: some View {
                Button("\(name) \(count)") { count += 1 }
                    .onAppear { model.items.append("+" + name) }
                    .onDisappear { model.items.append("-" + name) }
            }
        }
        struct Tabs: View {
            @Bindable var model: Model
            var body: some View {
                TabView(selection: $model.tab) {
                    Tab("One", value: 1) { Counting(model: model, name: "first") }
                    Tab("Two", value: 2) { Counting(model: model, name: "second") }
                }
            }
        }
        let model = Model()
        model.items = []
        let driven = try Driven(Tabs(model: model), size: size)
        driven.click(try driven.element("first 0"))
        _ = driven.frame
        #expect(model.items == ["+first"])
        model.tab = 2
        _ = driven.frame
        #expect(model.items.sorted() == ["+first", "+second", "-first"])
        // (what it keeps is there when it is shown again)
        model.tab = 1
        #expect(driven.texts.contains("first 1"))
    }

    @Test func aTabThatComesBackStartsAgain() async throws {
        final class Heard {
            var made = 0, loads = 0
            var heard: [Int] = []
        }
        struct Native: NSViewRepresentable {
            let heard: Heard
            func makeNSView(context: NSViewRepresentableContext<Native>) -> NSView {
                heard.made += 1
                return NSView()
            }
            func updateNSView(_ view: NSView, context: NSViewRepresentableContext<Native>) {}
        }
        struct Tabs: View {
            @Bindable var model: Model
            let heard: Heard
            let signal: PassthroughSubject<Int, Never>
            var body: some View {
                TabView(selection: $model.tab) {
                    Tab("One", value: 1) {
                        Native(heard: heard).onReceive(signal) { heard.heard.append($0) }.task(id: 1) {
                            heard.loads += 1
                        }
                    }
                    Tab("Two", value: 2) { Text("second") }
                }
            }
        }
        let (model, heard, signal) = (Model(), Heard(), PassthroughSubject<Int, Never>())
        let driven = try Driven(Tabs(model: model, heard: heard, signal: signal), size: size)
        func until(_ isSo: () -> Bool) async { for _ in 0..<1000 where !isSo() { await Task.yield() } }
        _ = driven.frame
        signal.send(1)
        await until { heard.loads == 1 && heard.heard == [1] }
        #expect(heard.made == 1 && heard.loads == 1 && heard.heard == [1])
        model.tab = 2
        _ = driven.frame
        signal.send(2)
        model.tab = 1
        _ = driven.frame
        signal.send(3)
        await until { heard.loads == 2 && heard.heard.count == 2 }
        // (what was sent while it was not there it never hears)
        #expect(heard.made == 2 && heard.loads == 2 && heard.heard == [1, 3])
    }

    @Test func aTabsOwnValueCountsBeforeItsElements() throws {
        struct Tabs: View {
            @Bindable var model: Model
            var body: some View {
                TabView(selection: $model.tab) {
                    ForEach(["One", "Two"], id: \.self) { name in
                        Tab(name, value: name == "One" ? 1 : 2) { Text("page \(name)") }
                    }
                }
            }
        }
        let model = Model()
        let driven = try Driven(Tabs(model: model), size: size)
        driven.click(try driven.element("Two"))
        #expect(model.tab == 2 && driven.texts.contains("page Two"))
    }

    @Test func aViewGoneToFollowsWhatItWasMadeOf() throws {
        struct Counter: View {
            @State private var count = 0
            var body: some View {
                NavigationStack {
                    NavigationLink("Open") {
                        Button("More") { count += 1 }
                        NavigationLink("Further") {
                            Button("Yet more") { count += 1 }
                            Text("inner \(count)")
                        }
                        Text("count \(count)")
                    }
                }
            }
        }
        let driven = try Driven(Counter(), size: size)
        driven.click(try driven.element("Open"))
        driven.click(try driven.element("More"))
        #expect(driven.texts.contains("count 1"))
        driven.click(try driven.element("Further"))
        driven.click(try driven.element("Yet more"))
        #expect(driven.texts.contains("inner 2"))
    }

    @Test func anotherValueInThePathIsAnotherView() throws {
        struct Page: View {
            let number: Int
            @State private var count = 0
            var body: some View { Button("page \(number) \(count)") { count += 1 } }
        }
        struct Pages: View {
            @Bindable var model: Model
            var body: some View {
                NavigationStack(path: $model.path) {
                    Text("root").navigationDestination(for: Int.self) { Page(number: $0) }
                }
            }
        }
        let model = Model()
        model.path = [1]
        let driven = try Driven(Pages(model: model), size: size)
        driven.click(try driven.element("page 1 0"))
        #expect(driven.texts.contains("page 1 1"))
        model.path = [2]
        #expect(driven.texts.contains("page 2 0"))
    }

    @Test func aSidebarsLinkShowsItsViewInTheDetailsPlace() throws {
        struct Tally: View {
            @State private var count = 0
            var body: some View { Button("tally \(count)") { count += 1 } }
        }
        struct Split: View {
            @State private var count = 0
            var body: some View {
                NavigationSplitView {
                    List {
                        NavigationLink("First") {
                            Button("count \(count)") { count += 1 }.navigationTitle("The first")
                            Tally()
                        }
                        NavigationLink("Second") { Text("second view") }
                    }
                } detail: {
                    Text("nothing yet")
                }
            }
        }
        let driven = try Driven(Split(), size: CGSize(width: 600, height: 300))
        #expect(driven.texts.contains("nothing yet"))
        driven.click(try driven.element("First"))
        driven.click(try driven.element("count 0"))
        #expect(driven.texts.contains("count 1") && driven.frame.title == "The first")
        #expect(!driven.texts.contains("nothing yet"))
        // (with the sidebar hidden too)
        driven.click(try driven.element("Toggle Sidebar"))
        driven.click(try driven.element("count 1"))
        #expect(driven.texts.contains("count 2") && !driven.texts.contains("First"))
        driven.click(try driven.element("Toggle Sidebar"))
        // (the link of the view that is shown changes nothing)
        driven.click(try driven.element("tally 0"))
        driven.click(try driven.element("First"))
        #expect(driven.texts.contains("tally 1"))
        driven.click(try driven.element("Second"))
        #expect(driven.texts.contains("second view") && !driven.texts.contains("count 2"))
    }

    @Test func aSplitViewOfThreeHidesItsSidebarAlone() throws {
        struct Three: View {
            @State private var columns = NavigationSplitViewVisibility.all
            var body: some View {
                NavigationSplitView(columnVisibility: $columns) {
                    Text("sidebar")
                } content: {
                    Text("middle")
                } detail: {
                    Button("detail") { columns = .detailOnly }
                }
            }
        }
        let driven = try Driven(Three(), size: CGSize(width: 700, height: 300))
        func shown() -> [String] { ["sidebar", "middle", "detail"].filter(driven.texts.contains) }
        #expect(shown() == ["sidebar", "middle", "detail"])
        driven.click(try driven.element("Toggle Sidebar"))
        #expect(shown() == ["middle", "detail"])
        driven.click(try driven.element("Toggle Sidebar"))
        #expect(shown() == ["sidebar", "middle", "detail"])
        driven.click(try driven.element("detail"))
        #expect(shown() == ["detail"])
    }

    @Test func aStackGoesOnAndBack() throws {
        let view = NavigationStack {
            NavigationLink("Open") { NavigationLink("Further") { Text("third") }.navigationTitle("Second") }
                .navigationTitle("First")
        }
        let driven = try Driven(view, size: size)
        #expect(driven.frame.title == "First")
        driven.click(try driven.element("Open"))
        #expect(driven.frame.title == "Second" && !driven.texts.contains("Open"))
        driven.click(try driven.element("Further"))
        #expect(driven.texts.contains("third"))
        driven.click(try driven.element("Back"))
        #expect(driven.texts.contains("Further"))
        driven.click(try driven.element("Back"))
        #expect(driven.texts.contains("Open"))
        #expect(!driven.frame.elements.contains { $0.label == "Back" })
    }

    @Test func aStackFollowsThePathOfTheApp() throws {
        struct Numbers: View {
            @Bindable var model: Model
            var body: some View {
                NavigationStack(path: $model.path) {
                    NavigationLink("To seven", value: 7)
                        .navigationDestination(for: Int.self) { number in
                            VStack {
                                Text("number \(number)")
                                NavigationLink("On", value: number + 1)
                            }
                        }
                }
            }
        }
        let model = Model()
        let driven = try Driven(Numbers(model: model), size: size)
        driven.click(try driven.element("To seven"))
        #expect(model.path == [7] && driven.texts.contains("number 7"))
        driven.click(try driven.element("On"))
        #expect(model.path == [7, 8] && driven.texts.contains("number 8"))
        driven.click(try driven.element("Back"))
        #expect(model.path == [7] && driven.texts.contains("number 7"))
        model.path = []
        #expect(driven.texts.contains("To seven"))
    }

    @Test func aStackShowsWhatABindingPresents() throws {
        struct Presenting: View {
            @State private var shown = false
            var body: some View {
                NavigationStack {
                    Button("Show") { shown = true }.navigationDestination(isPresented: $shown) { Text("presented") }
                }
            }
        }
        let driven = try Driven(Presenting(), size: size)
        driven.click(try driven.element("Show"))
        #expect(driven.texts.contains("presented"))
        driven.click(try driven.element("Back"))
        #expect(driven.texts.contains("Show") && !driven.texts.contains("presented"))
    }
}

@MainActor @Suite struct TableTests {
    private struct People: View {
        @Bindable var model: Model
        @State private var chosen: Int?
        private let people = [Person(id: 1, name: "Bob"), Person(id: 2, name: "Ada")]
        var body: some View {
            VStack(spacing: 0) {
                Table(people.sorted(using: model.sort), selection: $chosen, sortOrder: $model.sort) {
                    TableColumn("Name", value: \.name)
                    TableColumn("Number", value: \.id) { Text("no. \($0.id)") }.width(60)
                }
                Text("chosen \(chosen ?? 0)")
            }
        }
    }

    @Test func columnsShareTheWidthAndRowsFollowTheOrder() throws {
        let model = Model()
        let driven = try Driven(People(model: model), size: size)
        // (240 less 16 at each side: 60 for the second column, 17 between, 131 for the first)
        #expect(try driven.line("Ada").origin == CGPoint(x: 16, y: 37))
        #expect(try driven.line("Bob").origin == CGPoint(x: 16, y: 61))
        #expect(try driven.line("no. 2").origin == CGPoint(x: 16 + 131 + 17, y: 37))
        driven.click(try driven.element("Name", role: "button"))
        #expect(try driven.line("Bob").minY < driven.line("Ada").minY)
        driven.click(try driven.element("Number", role: "button"))
        #expect(try driven.line("no. 1").minY < driven.line("no. 2").minY)
        #expect(model.sort.count == 2)
        driven.click(try driven.element("Ada no. 2", role: "row"))
        #expect(driven.texts.contains("chosen 2"))
    }

    @Test func aColumnAtItsLeastLeavesTheRestToTheOthers() {
        let layout = TableLayout([
            .init(least: 100, ideal: nil, most: .infinity), .init(least: 10, ideal: nil, most: 20),
            .init(least: 10, ideal: nil, most: .infinity),
        ])
        #expect(layout.places(234).map(\.width) == [100, 20, 80])
        #expect(layout.places(234).map(\.x) == [0, 117, 154])
    }
}

@MainActor @Suite struct FormStyleTests {
    @Test func aFormIsInColumnsUnlessItIsGrouped() throws {
        let form = Form {
            TextField("Name", text: .constant("Ada"))
            TextField("Longer name", text: .constant("Bob"))
            HStack {
                Text("In")
                TextField("It", text: .constant("Cy"))
            }
        }
        let columns = try Driven(form, size: size)
        let (name, longer) = (try columns.line("Name"), try columns.line("Longer name"))
        #expect(abs(name.maxX - longer.maxX) <= 0.5 && longer.minX == 0)
        #expect(try columns.line("Ada").minX == columns.line("Bob").minX)
        // (a title within a row of the form's own lines up too)
        #expect(try abs(columns.line("It").maxX - name.maxX) <= 0.5)
        let grouped = try Driven(form.formStyle(.grouped), size: size)
        #expect(try grouped.line("Name").minX == 30)
        #expect(try abs(grouped.line("Ada").maxX - 210) < 0.5)
    }

    @Test func aListInAFormIsNoPartOfItsColumns() throws {
        let field = TextField("Name", text: .constant("Ada"))
        let form = try Driven(Form { List { field } }, size: size)
        #expect(try form.line("Ada").minX == Driven(List { field }, size: size).line("Ada").minX)
    }

    @Test func aGroupedFieldWithNoLabelLeads() throws {
        let form = Form { TextField("Name", text: .constant("Ada")).labelsHidden() }.formStyle(.grouped)
        let driven = try Driven(form, size: size)
        #expect(try driven.line("Ada").minX == 30)
        #expect(!driven.texts.contains("Name"))
    }
}
