import Foundation
import Testing

@testable import OoidgetDrawnUI

/// A control of a given width, for those not drawn at the Mac's size yet (icon toggles, a menu with no indicator,
/// the device's pop-up): it keeps their place in the toolbar.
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
/// The items of tango's editor in its design mode (`EditorView.swift`), with no canvas and no component open.
private struct Editor: View {
    @State private var columns = NavigationSplitViewVisibility.all
    var design = true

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
                ToolbarItem(placement: .navigation) { StandIn(width: 37) }
            } else {
                ToolbarItem(placement: .navigation) { Button("New Chat", systemImage: "square.and.pencil") {} }
            }
            ToolbarItemGroup(placement: .principal) {
                StandIn(width: 37)
                StandIn(width: 37)
                Button("Fit", systemImage: "arrow.up.left.and.arrow.down.right") {}
            }
            ToolbarSpacer(.fixed, placement: .principal)
            ToolbarItem(placement: .principal) { StandIn(width: 126) }
            ToolbarItemGroup(placement: .principal) {
                Button("Restart", systemImage: "arrow.counterclockwise") {}
                Button("Send to iPhone", systemImage: "iphone") {}
            }
            ToolbarItem(placement: .primaryAction) { ModePicker() }
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) { StandIn(width: 37) }
            ToolbarItem(placement: .primaryAction) { StandIn(width: 37) }
        }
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

private func expect(_ boxes: [CGRect], _ spans: [(x: Double, width: Double)]) {
    #expect(boxes.count == spans.count, "\(boxes)")
    for (box, span) in zip(boxes, spans) {
        #expect(abs(box.minX - span.x) <= 1 && abs(box.width - span.width) <= 1, "\(box) for \(span)")
        #expect(box.minY == 7.5 && box.height == 37, "\(box)")
    }
}

@MainActor @Suite struct ToolbarTests {
    @Test func theEditorsItemsLandWhereTheMacPutsThem() throws {
        let view = try Driven(Editor(), size: CGSize(width: 1440, height: 900))
        // (+, the sidebar's pair and New Folder, its toggle, the principal items in one, IDE and Agents, the pair)
        expect(
            capsules(view),
            [(95.5, 37), (319.5, 75), (401.5, 37), (445.5, 37), (715.75, 314.5), (1215.5, 132), (1355, 77.5)])
        // (the principal group's width is the stand-ins', 126 for the device's pop-up among them: what this checks is
        //  that they are one capsule, and its centre)
        let principal = capsules(view)[4]
        #expect(abs(principal.midX - 873) <= 1)
        #expect(!view.texts.contains("Group") && !view.texts.contains("Fit"))
    }

    /// What r9's editor shows of the two pickers: the selected segment 4 points in from the capsule's side and 4.5
    /// from its top, 28 tall, 4 between two, and its ink over the glass (240 to 220 in light, 61 to 80 in dark).
    @Test(arguments: [false, true]) func theSelectedSegmentsAreWhereAndAsTheMacDrawsThem(dark: Bool) throws {
        let size = CGSize(width: 1440, height: 900)
        let view = try Driven(Editor(), size: size)
        let list = Drawn.read(view.host.render(size: size, isDark: dark).bytes)
        let chosen = view.frame.boxes.filter { $0.role == "segment-selection" }.map(\.frame)
        try #require(chosen.count == 2)
        for (box, span) in zip(chosen, [(x: 324.0, width: 31.0), (x: 1219.5, width: 60.0)]) {
            #expect(abs(box.minX - span.x) <= 1 && abs(box.width - span.width) <= 1, "\(box)")
            #expect(box.minY == 12 && box.height == 28, "\(box)")
        }
        // (IDE and Agents: 4, 60, 4, 60, 4)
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
        // (the sidebar's items go with it; the toggle follows the navigation items)
        #expect(capsules(view).count == 5)
        #expect(try view.element("Toggle Sidebar").frame.midX < 200)
        view.click(try view.element("Toggle Sidebar"))
        #expect(view.texts.contains("views"))
    }

    @Test func theTitleIsOverTheSidebarAndTrailingItemsFollowItWithNothingPrincipal() throws {
        let view = try Driven(Extensions(), size: CGSize(width: 900, height: 640))
        #expect(try view.element("Extensions", role: "title").frame.minX == 109)
        // (the toggle, Refresh and Add, each its own, as on the Mac: the menu has glass of its own)
        // (260 is the plan's; 312.5 and 356.5 are not among its measured boxes: G1 gives only the three's span, 260 to
        //  400. They are what the layout's gaps come to, and agree with the r9 picture by eye)
        expect(capsules(view), [(260, 37), (312.5, 37), (356.5, 44)])
    }

    @Test func theLeadingItemsOfOneModeReplaceTheOthers() throws {
        let view = try Driven(Editor(design: false), size: CGSize(width: 1440, height: 900))
        #expect(try view.element("New Chat").frame.midX == 114)
        #expect(capsules(view).count == 5)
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
        expect(capsules(view), [(319.5, 75), (401.5, 37), (445.5, 37)])
    }

    @Test func aFlexibleSpacerPartsWhatFollowsFromWhatIsPinned() throws {
        for principal in [0.0, 100] {
            let view = try Driven(
                Bar(principal: principal, trailing: 37, cut: true), size: CGSize(width: 900, height: 400))
            let found = capsules(view)
            // (the toggle, what follows it, what is at the edge; nothing for the item not shown by default)
            #expect(found.count == (principal > 0 ? 4 : 3), "\(found)")
            #expect(found[1].minX == 243 && found.last?.minX == 855.5, "\(found)")
        }
    }

    @Test func thePrincipalItemsKeepClearOfTheirNeighbours() throws {
        // (centred they would be at 233, over the sidebar's side, which ends at 243)
        let left = try Driven(Bar(principal: 300), size: CGSize(width: 560, height: 400))
        #expect(capsules(left).last?.minX == 243)
        // (centred they would be at 303, over the trailing item, which begins at 592.5)
        let right = try Driven(Bar(principal: 300, trailing: 100), size: CGSize(width: 700, height: 400))
        #expect(capsules(right)[1].maxX == 585.5, "\(capsules(right))")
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
        #expect(try view.element("Extensions", role: "title").frame.minX == 109)
        #expect(capsules(view).count == 3 && capsules(view).allSatisfy { $0.minY == 7.5 })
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

    @Test func aSidebarsItemsAreItsOwnInAFormAndItsNavigationItemsTheWindows() throws {
        let view = try Driven(Stateful(), size: CGSize(width: 900, height: 640))
        // (navigation first, past the window's controls; the form's item by the sidebar's edge, then the toggle)
        expect(capsules(view), [(95.5, 45), (319.5, 40), (366.5, 37)])
    }
}
