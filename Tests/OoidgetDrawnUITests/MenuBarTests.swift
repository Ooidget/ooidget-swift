import Foundation
import Testing

@testable import OoidgetDrawnUI

private struct NameKey: FocusedValueKey { typealias Value = MenuLog }
extension FocusedValues {
    fileprivate var log: MenuLog? {
        get { self[NameKey.self] }
        set { self[NameKey.self] = newValue }
    }
}

@MainActor private final class MenuLog {
    var done: [String] = []
}

private struct MenuLogCommands: Commands {
    @FocusedValue(\.log) private var log
    var body: some Commands {
        CommandMenu("Things") {
            Button("Add") { log?.done.append("add") }
                .keyboardShortcut("e", modifiers: [.command, .option])
            Button("Off") { log?.done.append("off") }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(true)
            Toggle("Flag", isOn: Binding(get: { false }, set: { _ in log?.done.append("flag") }))
                .keyboardShortcut("g", modifiers: .command)
                .help("A flag")
                .disabled(log == nil)
        }
    }
}

@Suite(.serialized) @MainActor struct MenuBarTests {
    private func shown(_ log: MenuLog) throws -> Driven<some View> {
        let view = VStack {
            MenuBar(app: "Thing", commands: [MenuLogCommands()], save: { log.done.append("save") })
            Text("x").focusedSceneValue(\.log, log)
        }
        return try Driven(view, size: CGSize(width: 400, height: 300))
    }

    @Test func shortcutsActOnWhatTheWindowFocuses() throws {
        let log = MenuLog()
        let view = try shown(log)
        view.host.render()
        view.host.render()
        // (E with Ctrl and Alt; a plain E is whatever has the keys')
        #expect(!view.host.performShortcut(69, ctrl: false, shift: false, alt: false))
        #expect(view.host.performShortcut(69, ctrl: true, shift: false, alt: true))
        #expect(!view.host.performShortcut(70, ctrl: true, shift: false, alt: false))
        #expect(view.host.performShortcut(71, ctrl: true, shift: false, alt: false))
        #expect(view.host.performShortcut(83, ctrl: true, shift: false, alt: false))
        #expect(log.done == ["add", "flag", "save"])
    }

    @Test func theBarOpensItsMenusAndAnItemRuns() throws {
        let log = MenuLog()
        let view = try shown(log)
        view.host.render()
        view.host.render()
        view.click(try view.element("Things"))
        view.click(try view.element("Add"))
        #expect(log.done == ["add"])
    }

    /// A mark's key is not its character's code: Ctrl and the full stop must not be Ctrl and Delete.
    @Test func marksAreTheKeysThatTypeThem() {
        #expect(KeyEquivalent(".").code == 190 && KeyEquivalent("[").code == 219 && KeyEquivalent("'").code == 222)
        #expect(KeyEquivalent("e").code == 69 && KeyEquivalent("1").code == 49)
        #expect(MenuShortcut(key: 190, modifiers: .command).words == "Ctrl+.")
        #expect(MenuShortcut(key: VirtualKey.up, modifiers: .command).words == "Ctrl+Up")
    }

    @Test func aSheetKeepsTheMenusKeysAndATextKeepsUndo() throws {
        let log = MenuLog()
        let view = try Driven(
            VStack {
                MenuBar(app: "Thing", commands: [MenuLogCommands()], save: { log.done.append("save") })
                Text("x").sheet(isPresented: .constant(true)) { Text("sheet") }
            }, size: CGSize(width: 400, height: 300))
        view.host.render()
        view.host.render()
        #expect(!view.host.performShortcut(83, ctrl: true, shift: false, alt: false))
        #expect(log.done.isEmpty)
    }
}

@Suite(.serialized) @MainActor struct ButtonShortcutTests {
    /// A sheet's own Ctrl+S is its button's, not the window's Save behind it.
    @Test func aSheetsButtonHasItsShortcut() throws {
        let log = MenuLog()
        let view = try Driven(
            VStack {
                MenuBar(app: "Thing", commands: [], save: { log.done.append("document") })
                Text("x").sheet(isPresented: .constant(true)) {
                    Button("Save") { log.done.append("script") }.keyboardShortcut("s", modifiers: .command)
                }
            }, size: CGSize(width: 400, height: 300))
        view.host.render()
        view.host.render()
        #expect(view.host.performShortcut(83, ctrl: true, shift: false, alt: false))
        #expect(log.done == ["script"])
    }
}

@Suite struct EditingKeyTests {
    @Test @MainActor func theEditingKeysAreKnown() {
        #expect(MenuShortcut(key: 65, modifiers: .command).edits)
        #expect(MenuShortcut(key: 90, modifiers: [.command, .shift]).edits)
        #expect(!MenuShortcut(key: 65, modifiers: [.command, .option]).edits)
        #expect(!MenuShortcut(key: 83, modifiers: .command).edits)
    }
}
