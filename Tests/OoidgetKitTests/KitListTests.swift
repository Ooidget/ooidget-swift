import Foundation
import Observation
import OoidgetKit
import OoidgetTesting
import Testing

/// The kit's list components (kit/), as pack.mjs puts them in an app's bundle, and the tokens they are drawn with.
private func listBundle() throws -> JSON {
    let kit = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../kit")
    func read(_ file: String) throws -> String {
        try String(contentsOf: kit.appendingPathComponent(file), encoding: .utf8)
    }
    guard case .object(var list)? = JSON(text: try read("ooidget_list.json")),
        let row = JSON(text: try read("ooidget_list_row.json"))
    else { throw OoidgetError(description: "the kit's components are not JSON") }
    list["module"] = .string(try read("ooidget_list.js"))
    let colours: [String: JSON] = [
        "page": "#ffffff", "ink": "#000000", "detail": "#666666", "selection": "#aaccff", "focus": "#3366cc",
    ]
    return [
        "components": ["ooidget_list": .object(list), "ooidget_list_row": row],
        "tokens": [
            "t": ["list": .object(colours.mapValues { ["$type": "color", "$value": $0] })],
            "$themes": [["name": "light", "group": "Mode", "selectedTokenSets": ["t": "enabled"]]],
            "$metadata": ["tokenSetOrder": ["t"], "activeThemes": ["Mode/light"]],
        ],
    ]
}

private let rows = (0..<10_000).map { KitList.Row(id: "r\($0)", title: "Row \($0)", detail: "\($0)") }

/// A screen that is the list itself.
@Observable private final class ListScreen: Screen {
    @ObservationIgnored let root = "ooidget_list"
    @ObservationIgnored let title = "list"
    var list = KitList(rows)
    @ObservationIgnored private(set) var events: [KitList.Event] = []
    @ObservationIgnored private(set) var pushes: [[String]] = []

    var state: JSON { .object(list.members) }
    /// A row to scroll to as a selection is taken: the app's own say.
    @ObservationIgnored var follow: String?
    func handle(_ command: String, _ params: JSON) -> [ScreenAction] {
        if let event = list.handle(command, params) { events.append(event) }
        if let follow { list.scroll(to: follow) }
        return []
    }
    func wrote(_ patch: JSON) { list.wrote(patch) }
    func keepsSelection(across changed: [String: JSON]) -> Bool {
        pushes.append(changed.keys.sorted())
        return true
    }
}

@Suite struct KitListTests {
    @Test func theMembersSayTheRowsTheSelectionByItsPlaceAndTheScroll() {
        var list = KitList(Array(rows.prefix(3)), selection: "r2")
        #expect(
            list.members == [
                "rows": [
                    ["id": "r0", "title": "Row 0", "detail": "0"], ["id": "r1", "title": "Row 1", "detail": "1"],
                    ["id": "r2", "title": "Row 2", "detail": "2"],
                ], "selected": 2, "scrollY": 0,
            ])
        list.rows.removeFirst()
        #expect(list.members["selected"] == 1, "the selection is a row's, wherever it is")
        list.rows.removeLast()
        #expect(list.members["selected"] == -1 && list.selection == "r2")
    }

    @Test func aNamedListsMembersAndCommandsAreItsOwn() {
        var list = KitList(Array(rows.prefix(3)), name: "book")
        #expect(list.members.keys.sorted() == ["bookRows", "bookScrollY", "bookSelected"])
        #expect(list.handle("listSelect", ["list": "", "id": "r1"]) == nil && list.selection == nil)
        #expect(list.handle("listSelect", ["list": "book", "id": "r1"]) == .selected(rows[1]))
        #expect(list.selection == "r1")
        list.wrote(["bookScrollY": 12, "scrollY": 99])
        #expect(list.scrollY == 12)
    }

    @Test func commandsNotItsOwnOrForRowsItDoesNotHaveAreNothing() {
        var list = KitList(Array(rows.prefix(3)))
        #expect(list.handle("save", ["list": "", "id": "r1"]) == nil)
        #expect(list.handle("listSelect", ["list": "", "id": "r3", "scrollY": 40]) == nil)
        #expect(list.handle("listOpen", ["list": "", "index": 0]) == nil)
        #expect(list.selection == nil && list.scrollY == 0)
        #expect(list.handle("listOpen", ["list": "", "id": "r0"]) == .opened(rows[0]))
        #expect(list.selection == nil, "opening selects nothing")
    }

    @Test func aCommandsRowIsFoundByItsIdWhereverItIsNow() {
        var list = KitList(Array(rows.prefix(3)))
        _ = list.members
        // (the rows changed since the window was sent them)
        list.rows.removeFirst()
        #expect(list.handle("listSelect", ["list": "", "id": "r1"]) == .selected(rows[1]))
        #expect(list.handle("listOpen", ["list": "", "id": "r0"]) == nil, "gone")
    }

    @Test func aSelectionScrollsAsTheListAsksUnlessTheAppSaysElse() {
        var list = KitList(rows)
        list.handle("listSelect", ["list": "", "id": "r30", "scrollY": 388])
        #expect(list.scrollY == 388)
        list.scroll(to: "r100")
        #expect(list.scrollY == 100 * KitList.rowHeight)
    }

    @Test func twoRowsOfOneIdAreRefused() async {
        await #expect(processExitsWith: .failure) {
            _ = KitList([KitList.Row(id: "a", title: "1"), KitList.Row(id: "a", title: "2")]).members
        }
    }

    @Test func scrollingToARowPutsItAtTheTop() {
        var list = KitList(rows)
        let found = list.scroll(to: "r5000")
        #expect(found && list.scrollY == 5000 * KitList.rowHeight)
        let missing = list.scroll(to: "none")
        #expect(!missing && list.scrollY == 5000 * KitList.rowHeight)
    }

    @Test func aScreenDrivesTenThousandRows() throws {
        let bundle = try listBundle().text
        try host.with { app, _ in
            let screen = ListScreen()
            let shown = try ScreenWindow(headless: app, showing: screen, width: 320, height: 480, bundle: bundle)
            defer { shown.window.close() }
            guard case .array(let sent)? = shown.window.state["rows"] else { return #expect(Bool(false)) }
            #expect(sent.count == 10_000)
            screen.list.selection = "r9000"
            screen.list.scroll(to: "r9000")
            // (the window's state is read back once: each time parses all its rows)
            #expect(runLoop(app) { screen.pushes.count == 2 })
            #expect(shown.window.state["selected"] == 9000)
            #expect(shown.window.state["scrollY"] == .number(9000 * KitList.rowHeight))
            #expect(screen.pushes.last == ["scrollY", "selected"], "the rows are not sent again")
            shown.command("listSelect", ["list": "", "id": "r9001", "scrollY": 251_600])
            #expect(screen.list.selection == "r9001" && shown.window.state["selected"] == 9001)
            #expect(shown.window.state["scrollY"] == 251_600)
            #expect(screen.events == [.selected(rows[9001])])
            // (the app scrolls elsewhere as it takes a selection: its scroll is the one the window gets)
            screen.follow = "r100"
            shown.command("listSelect", ["list": "", "id": "r9002", "scrollY": 251_628])
            #expect(shown.window.state["scrollY"] == .number(100 * KitList.rowHeight))
        }
    }

    /// The pointer, wheel and keys on the component, through the host (no app behind it: what it asks for is not done).
    @Test func theComponentAsksToSelectAndOpenAmongTenThousandRows() throws {
        let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
        try Data(try listBundle().text.utf8).write(to: folder.url.appendingPathComponent("list.bundle.json"))
        var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "list"))
        var list = KitList(rows)
        list.scroll(to: "r5000")
        list.selection = "r5001"
        let top = 5000 * KitList.rowHeight
        let end = 10_000 * KitList.rowHeight - 480
        drive.open("ooidget_list", 320, 480, state: .object(list.members))
        drive.picture("shown")
        // (the second row in sight)
        drive.click(100, 42)
        drive.observe("clicked")
        drive.key("Down")
        drive.observe("stepped")
        drive.key("End")
        drive.observe("end")
        drive.key("Enter")
        drive.observe("opened")
        // (nothing selected - its row gone, say -: a step takes the first row wholly in sight)
        drive.set(["selected": -1, "scrollY": .number(top + 10)])
        drive.draw()
        drive.key("Down")
        drive.observe("unselected")
        drive.key("Home")
        drive.observe("home")
        // (asked past its end, it shows its end: a notch from there moves one row, and the last row is at its foot)
        drive.set(["scrollY": 1_000_000])
        drive.draw()
        drive.click(100, 470)
        drive.observe("past")
        drive.step("wheel", [100, 100, 1])
        drive.observe("wheeled")
        let seen = try drive.run()
        /// The last command seen, as the list sends it: its name and parameters.
        func last(_ name: String) -> (command: String, params: JSON) {
            let said = seen[name]?.commands.last?.split(separator: " ", maxSplits: 1).map(String.init) ?? []
            return said.count == 2 ? (said[0], JSON(text: said[1]) ?? .null) : ("", .null)
        }
        func scroll(_ name: String) -> Double { seen[name]?.state["scrollY"]?.number ?? -1 }
        func asked(_ id: String, _ scrollY: Double) -> JSON {
            ["list": "", "id": .string(id), "scrollY": .number(scrollY)]
        }
        #expect(last("clicked") == ("listSelect", asked("r5001", top)))
        #expect(last("stepped") == ("listSelect", asked("r5002", top)))
        #expect(last("end") == ("listSelect", asked("r9999", end)))
        // (a selection writes nothing: the scroll is the app's to set, with it)
        #expect(scroll("end") == top)
        #expect(last("opened") == ("listOpen", ["list": "", "id": "r5001"]))
        #expect(last("unselected") == ("listSelect", asked("r5001", top + 10)))
        #expect(last("home") == ("listSelect", asked("r0", 0)))
        #expect(last("past") == ("listSelect", asked("r9999", end)))
        #expect(scroll("wheeled") == end - KitList.rowHeight)
        for observed in seen.values { #expect(observed.error == "") }
        // (row 5001, selected, is the second in sight)
        let shot = try drive.png("shown")
        #expect(shot.rgb(200, 42) == 0xAACCFF && shot.rgb(200, 14) == 0xFFFFFF)
    }
}
