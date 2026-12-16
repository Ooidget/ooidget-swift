import Foundation
import Testing

@testable import OoidgetDrawnUI

/// A control of a given width, for those not drawn at the Mac's size yet (a menu with no indicator, the device's
/// pop-up): it keeps their place in the toolbar.
private struct StandIn: View {
    let width: Double
    var body: some View { Color.clear.frame(width: width, height: 20) }
}

/// The editor's sidebar picker, Views and Agent.
private struct SidebarPicker: View {
    var body: some View {
        Picker("Sidebar", selection: .constant(0)) {
            Label("Views", systemImage: "square.3.layers.3d").tag(0)
            Label("Agent", systemImage: "sparkles").tag(1)
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
    }
}

/// Its view mode picker, IDE and Agents.
private struct ModePicker: View {
    var body: some View {
        Picker("View Mode", selection: .constant(0)) {
            Text("IDE").tag(0)
            Text("Agents").tag(1)
        }
        .pickerStyle(.segmented)
    }
}

/// A control marked as a picker is, and drawn as none of a pop-up's kind.
private struct MarkedControl: Primitive {
    func nodes(_ context: Context) -> [Node] {
        [OwnCapsuleNode(DrawnNode({ _, _ in CGSize(width: 75, height: 20) }, { _, _ in }))]
    }
}
/// A toggle of the editor's, with state of its own.
private struct EditorToggle: View {
    let title: String
    let symbol: String
    @State private var on: Bool

    init(_ title: String, _ symbol: String, on: Bool) {
        self.title = title
        self.symbol = symbol
        _on = State(initialValue: on)
    }

    var body: some View { Toggle(title, systemImage: symbol, isOn: $on) }
}

/// A toggle of words alone, off, beside a button of the same words to measure them by; and one tinted red, on.
private struct WordsAndTint: View {
    @State private var on = false

    var body: some View {
        NavigationSplitView {
            Text("side")
        } detail: {
            Text("detail")
        }
        .toolbar {
            ToolbarItem { Toggle("Wide words", isOn: $on) }
            ToolbarItem { Button("Wide words") {} }
            ToolbarItem { Toggle("Red", systemImage: "iphone", isOn: .constant(true)).tint(.red) }
        }
    }
}

private struct Named: ViewModifier {
    let title: String?
    func body(content: Content) -> some View {
        if let title { content.navigationTitle(title) } else { content }
    }
}

/// The items of tango's editor in its design mode (`EditorView.swift`), with no canvas and no component open.
private struct Editor: View {
    @State private var columns = NavigationSplitViewVisibility.all
    var design = true
    var named: String? = "Pinch to Zoom"

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            Text("views")
                .navigationSplitViewColumnWidth(min: 240, ideal: 300, max: 520)
                .toolbar {
                    if design {
                        ToolbarItem { SidebarPicker() }
                        ToolbarItem { Button("Group", systemImage: "folder.badge.plus") {} }
                    }
                }
        } detail: {
            Text("workspace")
        }
        .toolbar {
            if design {
                ToolbarItem(placement: .navigation) {
                    Menu("Insert", systemImage: "plus") { Button("Screen") {} }.menuIndicator(.hidden)
                }
            } else {
                ToolbarItem(placement: .navigation) { Button("New Chat", systemImage: "square.and.pencil") {} }
            }
            ToolbarItemGroup(placement: .principal) {
                EditorToggle("Canvas", "rectangle.dashed", on: false)
                EditorToggle("Patches", "point.3.connected.trianglepath.dotted", on: true)
                Button("Fit", systemImage: "arrow.up.left.and.arrow.down.right") {}
            }
            ToolbarSpacer(.fixed, placement: .principal)
            ToolbarItem(placement: .principal) { StandIn(width: 129) }
            ToolbarItemGroup(placement: .principal) {
                Button("Restart", systemImage: "arrow.counterclockwise") {}
                Button("Send to iPhone", systemImage: "iphone") {}
            }
            ToolbarItem(placement: .primaryAction) { ModePicker() }
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) { EditorToggle("Inspector", "sidebar.trailing", on: true) }
            ToolbarItem(placement: .primaryAction) { EditorToggle("Viewer", "iphone", on: true) }
        }
        .modifier(Named(title: named))
    }
}

/// A sidebar 200 wide, no items of its own, over trailing and principal stand-ins.
private struct Bar: View {
    var principal = 0.0
    var trailing = 0.0
    var cut = false

    var body: some View {
        NavigationSplitView {
            Text("side").navigationSplitViewColumnWidth(ideal: 200)
        } detail: {
            Text("detail")
        }
        .toolbar {
            if principal > 0 { ToolbarItem(placement: .principal) { StandIn(width: principal) } }
            if cut {
                ToolbarItem(placement: .primaryAction) { StandIn(width: 37) }
                ToolbarSpacer(.flexible, placement: .primaryAction)
            }
            if trailing > 0 { ToolbarItem(placement: .primaryAction) { StandIn(width: trailing) } }
            ToolbarItem(id: "unshown", showsByDefault: false) { StandIn(width: 50) }
        }
    }
}

private struct Removing: View {
    var removed: ToolbarDefaultItemKind?

    var body: some View {
        NavigationSplitView {
            Text("side").searchable(text: .constant(""), prompt: "Find").toolbar(removing: removed)
        } detail: {
            Text("detail")
        }
        .navigationTitle("Named")
    }
}

private struct Counter: View {
    let name: String
    @State private var count = 0
    var body: some View {
        Button("\(name) \(count)") { count += 1 }
    }
}

/// A sidebar with state, one made as it is placed too, and items said from inside a form and for navigation.
private struct Stateful: View {
    var body: some View {
        NavigationSplitView {
            VStack {
                Counter(name: "resolved")
                GeometryReader { _ in Counter(name: "placed") }
                Form {
                    Section {
                        Text("row").toolbar { ToolbarItem { StandIn(width: 40) } }
                    }
                }
            }
            .toolbar { ToolbarItem(placement: .navigation) { StandIn(width: 45) } }
            .navigationSplitViewColumnWidth(ideal: 300)
        } detail: {
            Text("detail")
        }
    }
}

/// Tango's Extensions window (`ExtensionManagerView.swift`).
private struct Extensions: View {
    var body: some View {
        NavigationSplitView {
            Text("keys").navigationSplitViewColumnWidth(ideal: 270)
        } detail: {
            Text("nothing selected")
        }
        .navigationTitle("Extensions")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Check for Updates", systemImage: "arrow.triangle.2.circlepath") {}
                Menu("Add", systemImage: "plus") { Button("Install Extension…") {} }
            }
        }
    }
}

@MainActor private func capsules<Root: View>(_ view: Driven<Root>) -> [CGRect] {
    view.frame.boxes.filter { $0.role == "glass" }.map(\.frame).sorted { $0.minX < $1.minX }
}

/// The capsules' places, each as close as its picture or dump gives it: 1 point, or 1.5 where `tasks/mac/windows`'
/// `editor.jpg` (the window at 0.96 of its size) is the only one to show it.
private func expect(_ boxes: [CGRect], _ spans: [(x: Double, width: Double)], within: Double = 1) {
    #expect(boxes.count == spans.count, "\(boxes)")
    for (box, span) in zip(boxes, spans) {
        #expect(abs(box.minX - span.x) <= within && abs(box.width - span.width) <= within, "\(box) for \(span)")
        #expect(box.minY == 8 && box.height == 36, "\(box)")
    }
}

@MainActor @Suite struct ToolbarTests {
    @Test func theEditorsItemsLandWhereTheMacPutsThem() throws {
        let view = try Driven(Editor(), size: CGSize(width: 1440, height: 900))
        let found = capsules(view)
        try #require(found.count == 7, "\(found)")
        // (the sidebar's pair, New Folder and its toggle, ending by the sidebar's edge: `editor.jpg`)
        expect(Array(found[..<3]), [(130, 74), (212, 36), (256, 36)], within: 1.5)
        // (+, the principal items in one, IDE and Agents, the pair: `r12/toolbar.json`; the principal group's width
        //  is made up by the stand-in for the device's pop-up: what is checked is one capsule and its place)
        expect(Array(found[3...]), [(308, 36), (716, 313.5), (1216, 131), (1355.5, 76.5)])
        let title = try view.element("Pinch to Zoom", role: "title").frame
        #expect(title.minX == 356 && abs(title.width - 103) <= 3, "\(title)")
        for title in ["Group", "Fit", "Canvas", "Patches", "Inspector", "Viewer"] {
            #expect(!view.texts.contains(title), "\(title)")
        }
    }

    /// r9's editor: a toggle is a symbol in a pill of 32 by 28, 4.5 down from the capsule's top, filled while on (its
    /// accent is that of `editor.jpg`, a key window).
    @Test(arguments: [false, true]) func theTogglesAreIconButtonsFilledWhileOn(dark: Bool) throws {
        let size = CGSize(width: 1440, height: 900)
        let view = try Driven(Editor(), size: size)
        func pills() -> [CGRect] {
            view.frame.boxes.filter { $0.role == "toggle-on" }.map(\.frame).sorted { $0.minX < $1.minX }
        }
        let titles = ["Canvas", "Patches", "Inspector", "Viewer"]
        let boxes = try titles.map { try view.element($0, role: "checkbox").frame }
        #expect(boxes.allSatisfy { $0.width == 32 && $0.height == 28 && $0.minY == 12 }, "\(boxes)")
        // (the middles of R12's items: Canvas 735.75, Patches 774, Inspector 1375.25, Viewer 1413.5. The Mac's items
        //  in a capsule differ in width, this gives each a slot of 36)
        #expect(abs(boxes[0].midX - 735.75) <= 1 && abs(boxes[1].midX - 774) <= 2, "\(boxes)")
        #expect(abs(boxes[2].midX - 1375.25) <= 1 && abs(boxes[3].midX - 1413.5) <= 2, "\(boxes)")
        #expect(pills() == [boxes[1], boxes[2], boxes[3]], "\(pills())")

        func accented() -> [CGRect] {
            Drawn.read(view.host.render(size: size, isDark: dark).bytes).fills.compactMap { box, paint in
                if case .solid(0x007a_ffff) = paint { box } else { nil }
            }
        }
        #expect(!accented().contains(boxes[0]) && boxes[1...].allSatisfy { accented().contains($0) })
        for (title, box, on) in [("Canvas", boxes[0], true), ("Patches", boxes[1], false)] {
            view.click(try view.element(title, role: "checkbox"))
            #expect(try view.element(title, role: "checkbox").value == (on ? "1" : "0"))
            #expect(pills().contains(box) == on)
            #expect(accented().contains(box) == on)
        }
        // (no toggle takes keys or the focus, as none of a Mac's toolbar does without full keyboard access)
    }

    @Test(arguments: [false, true]) func aToggleOfWordsIsAsWideAsItsButtonAndWhiteOnTheAccentWhileOn(dark: Bool) throws
    {
        let size = CGSize(width: 900, height: 400)
        let view = try Driven(WordsAndTint(), size: size)
        func drawn() -> [Drawn] { Drawn.read(view.host.render(size: size, isDark: dark).bytes) }
        func words(_ list: [Drawn], in box: CGRect) -> (x: Float, colour: UInt32)? {
            for case .text(let x, _, _, let colour, _, "Wide words") in list where box.minX...box.maxX ~= Double(x) {
                return (x, colour)
            }
            return nil
        }
        let toggle = try view.element("Wide words", role: "checkbox").frame
        let button = try view.element("Wide words", role: "button").frame
        #expect(toggle.width == button.width && toggle.height == 28, "\(toggle) beside \(button)")
        // (8 at each side of the words)
        let off = try #require(words(drawn(), in: toggle))
        #expect(abs(Double(off.x) - toggle.minX - 8) < 0.01 && off.colour != 0xffff_ffff, "\(off)")

        view.click(try view.element("Wide words", role: "checkbox"))
        #expect(try view.element("Wide words", role: "checkbox").value == "1")
        let list = drawn()
        #expect(words(list, in: toggle)?.colour == 0xffff_ffff)
        #expect(list.fills.contains { $0.0 == toggle && $0.1 == .solid(0x007a_ffff) })
    }

    @Test(arguments: [false, true]) func aTintedTogglesPillIsOfItsTint(dark: Bool) throws {
        let size = CGSize(width: 900, height: 400)
        let view = try Driven(WordsAndTint(), size: size)
        let list = Drawn.read(view.host.render(size: size, isDark: dark).bytes)
        let box = try view.element("Red", role: "checkbox").frame
        // (systemRed)
        let paints = list.fills.filter { $0.0 == box }.map(\.1)
        #expect(paints == [.solid(dark ? 0xff42_45ff : 0xff38_3cff)], "\(paints)")
    }

    /// What r9's editor shows of the two pickers: the selected segment 4 points in from the capsule's side and
    /// from its top, 28 tall, 4 between two, and its ink over the glass (240 to 220 in light, 61 to 80 in dark).
    @Test(arguments: [false, true]) func theSelectedSegmentsAreWhereAndAsTheMacDrawsThem(dark: Bool) throws {
        let size = CGSize(width: 1440, height: 900)
        let view = try Driven(Editor(), size: size)
        let list = Drawn.read(view.host.render(size: size, isDark: dark).bytes)
        let chosen = view.frame.boxes.filter { $0.role == "segment-selection" }.map(\.frame)
        try #require(chosen.count == 2)
        for (box, span) in zip(chosen, [(x: 134.0, width: 31.0), (x: 1220.0, width: 59.5)]) {
            #expect(abs(box.minX - span.x) <= 1 && abs(box.width - span.width) <= 1, "\(box)")
            #expect(box.minY == 12 && box.height == 28, "\(box)")
        }
        // (IDE and Agents: 4, 59.5, 4, 59.5, 4)
        let agents = try view.element("Agents", role: "segment").frame
        #expect(abs(agents.minX - chosen[1].maxX - 4) < 0.01 && abs(agents.width - chosen[1].width) < 0.01)
        let behind: Double = dark ? 61 : 240
        for box in chosen {
            let fill = list.fills.first { $0.0 == box }
            guard case .solid(let paint)? = fill?.1 else {
                Issue.record("no fill at \(box)")
                continue
            }
            let alpha = Double(paint & 255) / 255
            let grey = behind * (1 - alpha) + Double(paint >> 24) * alpha
            #expect(abs(grey - (dark ? 80 : 220)) <= 1, "\(grey)")
        }
    }

    @Test func theToggleShowsAndHidesTheSidebarAndItsItems() throws {
        let view = try Driven(Editor(), size: CGSize(width: 1440, height: 900))
        view.click(try view.element("Toggle Sidebar", role: "button"))
        #expect(!view.texts.contains("views"))
        // (the sidebar's items go with it; the toggle is by the window's controls, + after it: `agents-mode.jpg`)
        let found = capsules(view)
        try #require(found.count == 5, "\(found)")
        expect(Array(found[..<2]), [(95.5, 36), (139.5, 36)])
        #expect(try view.element("Pinch to Zoom", role: "title").frame.minX == 187.5)
        // (centred on the window: 722.5 in `agents-mode.jpg`)
        #expect(abs(found[2].midX - 723) <= 1)
        view.click(try view.element("Toggle Sidebar"))
        #expect(view.texts.contains("views"))
    }

    /// Extensions, 900 by 640: `tasks/mac/windows/extensions.jpg`, and `r12/toolbar.json` for the widths.
    @Test func theToggleEndsByTheSidebarsEdgeAndTheActionsAreTrailing() throws {
        let view = try Driven(Extensions(), size: CGSize(width: 900, height: 640))
        #expect(try view.element("Extensions", role: "title").frame.minX == 290)
        // (the toggle, then Refresh and Add, each its own: the menu has glass of its own)
        expect(capsules(view), [(226, 36), (806, 36), (850, 42)])
    }

    @Test func theLeadingItemsOfOneModeReplaceTheOthers() throws {
        let view = try Driven(Editor(design: false), size: CGSize(width: 1440, height: 900))
        #expect(try view.element("New Chat").frame.midX == 326)
        // (the sidebar has its toggle alone)
        #expect(capsules(view).count == 5)
        #expect(try view.element("Toggle Sidebar").frame.midX == 274)
    }

    @Test func aDocumentsNameTitlesItsToolbarUnlessTheViewsGiveATitle() throws {
        let size = CGSize(width: 1440, height: 900)
        let plain = try Driven(Editor(named: nil).documentTitle { "Untitled (Pinch copy)" }, size: size)
        #expect(try plain.element("Untitled (Pinch copy)", role: "title").frame.minX == 356)
        let named = try Driven(Editor().documentTitle { "Untitled" }, size: size)
        #expect(named.texts.contains("Pinch to Zoom") && !named.texts.contains("Untitled"))
    }

    @Test func aPickerHasGlassOfItsOwnHoweverItIsDrawn() throws {
        struct Marked: View {
            var body: some View {
                NavigationSplitView {
                    Text("side").navigationSplitViewColumnWidth(ideal: 300)
                        .toolbar {
                            ToolbarItem { MarkedControl() }
                            ToolbarItem { StandIn(width: 37) }
                        }
                } detail: {
                    Text("detail")
                }
            }
        }
        let view = try Driven(Marked(), size: CGSize(width: 900, height: 400))
        expect(capsules(view), [(127, 75), (210, 37), (256, 36)])
    }

    /// The floor of 108 is inferred (R12's sidebar items begin there): no picture has a sidebar too narrow for them.
    @Test func theSidebarsItemsStopAtTheWindowsControlsAndTheDetailsFollowThem() throws {
        struct Narrow: View {
            var body: some View {
                NavigationSplitView {
                    Text("side").navigationSplitViewColumnWidth(min: 100, ideal: 100)
                        .toolbar { ToolbarItem { StandIn(width: 60) } }
                } detail: {
                    Text("detail")
                }
                .toolbar { ToolbarItem(placement: .navigation) { StandIn(width: 40) } }
            }
        }
        let view = try Driven(Narrow(), size: CGSize(width: 900, height: 400))
        expect(capsules(view), [(108, 60), (176, 36), (220, 40)])
    }

    @Test func aFlexibleSpacerPartsWhatFollowsFromWhatIsPinned() throws {
        for principal in [0.0, 100] {
            let view = try Driven(
                Bar(principal: principal, trailing: 37, cut: true), size: CGSize(width: 900, height: 400))
            let found = capsules(view)
            // (the toggle, what follows it, what is at the edge; nothing for the item not shown by default)
            #expect(found.count == (principal > 0 ? 4 : 3), "\(found)")
            // (the toggle ends at 192; the sidebar's edge is 200)
            #expect(found[1].minX == 208 && found.last?.maxX == 892, "\(found)")
        }
    }

    @Test func thePrincipalItemsKeepClearOfTheirNeighbours() throws {
        // (centred they would be at 233, and the sidebar's side ends at 208)
        let left = try Driven(Bar(principal: 300), size: CGSize(width: 500, height: 400))
        #expect(capsules(left).last?.minX == 208)
        // (centred they would be at 303, over the trailing item, which begins at 592)
        let right = try Driven(Bar(principal: 300, trailing: 100), size: CGSize(width: 700, height: 400))
        #expect(capsules(right)[1].maxX == 584, "\(capsules(right))")
    }

    @Test func theDefaultItemsCanBeRemoved() throws {
        let size = CGSize(width: 700, height: 400)
        let all = try Driven(Removing(), size: size)
        #expect(all.texts.contains("Named") && all.texts.contains("Find") && capsules(all).count == 1)
        let title = try Driven(Removing(removed: .title), size: size)
        #expect(!title.texts.contains("Named") && capsules(title).count == 1)
        let toggle = try Driven(Removing(removed: .sidebarToggle), size: size)
        #expect(toggle.texts.contains("Named") && capsules(toggle).isEmpty)
        let search = try Driven(Removing(removed: .search), size: size)
        #expect(!search.texts.contains("Find"))
    }

    @Test func theViewKeepsItsOwnColumnsAndTheTitleBarStays() throws {
        let view = try Driven(Extensions(), size: CGSize(width: 900, height: 640))
        view.click(try view.element("Toggle Sidebar"))
        #expect(!view.texts.contains("keys") && view.texts.contains("Extensions"))
        #expect(try view.element("Extensions", role: "title").frame.minX == 143.5)
        #expect(capsules(view).count == 3 && capsules(view).allSatisfy { $0.minY == 8 })
        view.click(try view.element("Toggle Sidebar"))
        #expect(view.texts.contains("keys"))
    }

    @Test func aHiddenSidebarKeepsItsState() throws {
        let view = try Driven(Stateful(), size: CGSize(width: 900, height: 640))
        view.click(try view.element("resolved 0"))
        view.click(try view.element("placed 0"))
        view.click(try view.element("Toggle Sidebar"))
        #expect(!view.texts.contains("resolved 1"))
        view.click(try view.element("Toggle Sidebar"))
        #expect(view.texts.contains("resolved 1") && view.texts.contains("placed 1"), "\(view.texts)")
    }

    @Test func aSidebarsNavigationAndFormItemsShareACapsuleOverIt() throws {
        let view = try Driven(Stateful(), size: CGSize(width: 900, height: 640))
        // (all over the sidebar, ending by its edge: the navigation item and the form's in one, then the toggle)
        expect(capsules(view), [(158.5, 89.5), (256, 36)])
    }
}
