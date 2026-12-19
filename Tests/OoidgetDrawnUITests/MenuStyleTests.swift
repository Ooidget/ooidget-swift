import Foundation
import OoidgetAppKit
import Testing

@testable import OoidgetDrawnUI

private enum Look: String, CaseIterable, Sendable {
    case automatic, button, plainButton, borderlessButton, plainAlone, borderlessAlone, borderlessMenu

    var bare: Bool { self == .plainButton || self == .borderlessButton || self == .borderlessMenu }
}

private struct Styled: View {
    let look: Look
    let indicator: Visibility

    var body: some View {
        styled.menuIndicator(indicator).fixedSize()
    }

    @ViewBuilder private var styled: some View {
        let menu = Menu {
            Button("One") {}
        } label: {
            Text("Label")
        }
        switch look {
        case .automatic: menu
        case .button: menu.menuStyle(.button)
        case .plainButton: menu.menuStyle(.button).buttonStyle(.plain)
        case .plainAlone: menu.buttonStyle(.plain)
        case .borderlessButton: menu.menuStyle(.button).buttonStyle(.borderless)
        case .borderlessAlone: menu.buttonStyle(.borderless)
        case .borderlessMenu: menu.menuStyle(.borderlessButton)
        }
    }
}

private struct Contents: View {
    @State private var device = "Phone"
    @State private var sort = 2
    @State private var fast = false
    @State private var sent = "none"
    var custom = false

    var body: some View {
        VStack {
            Menu("Open") {
                Picker("Viewer", selection: $device) {
                    ForEach(["Phone", "Tablet"], id: \.self) { Text($0).tag($0) }
                    if custom {
                        Divider()
                        Text("Custom").tag("Custom")
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                Section("Extras") {
                    Toggle("Fast", isOn: $fast)
                }
                Picker("Sort", selection: $sort) {
                    ForEach([1, 2, 3], id: \.self) { Text("By \($0)") }
                }
                .pickerStyle(.menu)
                Menu("More") {
                    Button("Send") { sent = "sent" }
                }
            }
            Text("\(device) \(sort) \(fast ? "fast" : "slow") \(sent)")
        }
    }
}

private struct Titled: View {
    var body: some View {
        Menu("Open") {
            Picker("Thinking", selection: .constant(0)) { Text("Low").tag(0) }
                .pickerStyle(.inline)
        }
    }
}

private struct Styles: View {
    var body: some View {
        Menu("Open") {
            picker("Unstyled")
            picker("Radio").pickerStyle(.radioGroup)
            Section("Head") {
                Menu("Empty") {}
                Menu("Full") { Button("Within") {} }
            }
        }
    }

    private func picker(_ title: String) -> some View {
        Picker(title, selection: .constant(0)) { Text("\(title) option").tag(0) }
    }
}

private struct Shortcut: View {
    var body: some View {
        Menu("Open") {
            Divider()
            Section {
                Menu("Inner") { Button("Deep") {} }
            }
            Divider()
            Divider()
            Button("Last") {}
            Divider()
        }
    }
}

private struct WindowName: FocusedValueKey { typealias Value = String }
extension FocusedValues {
    fileprivate var windowName: String? {
        get { self[WindowName.self] }
        set { self[WindowName.self] = newValue }
    }
}

private struct DeepCommands: Commands {
    let run: @MainActor (String?) -> Void
    @FocusedValue(\.windowName) private var name
    var body: some Commands {
        CommandMenu("Things") {
            Menu("Inner") { Button("Deep") { run(name) }.keyboardShortcut("e") }
        }
    }
}

@Suite(.serialized) @MainActor struct MenuStyleTests {
    @Test func anItemInASubmenuOfTheMenuBarReadsTheFocusedValue() throws {
        var read: [String?] = []
        let view = try Driven(
            VStack {
                MenuBar(app: "Thing", commands: [DeepCommands { read.append($0) }], save: {})
                Text("x").focusedSceneValue(\.windowName, "front")
            }, size: CGSize(width: 400, height: 300))
        view.host.render()
        view.host.render()
        view.click(try view.element("Things"))
        view.click(try view.element("Inner", role: "menuitem"))
        view.click(try view.element("Deep", role: "menuitem"))
        #expect(view.host.performShortcut(69, ctrl: true, shift: false, alt: false))
        #expect(read == ["front", "front"])
    }

    @Test func onlyInlineAndRadioPickersPutTheirOptionsInTheMenu() throws {
        let view = try Driven(Styles(), size: CGSize(width: 500, height: 400))
        view.click(try view.element("Open", role: "popup"))
        #expect(!view.texts.contains("Unstyled option"))
        #expect(view.texts.contains("Radio option"))
        view.click(try view.element("Unstyled", role: "menuitem"))
        #expect(try view.element("Unstyled option", role: "menuitem").selected)
    }

    @Test func anEmptySubmenuIsGreyedAndAHeaderPutsASubmenuAway() throws {
        let view = try Driven(Styles(), size: CGSize(width: 500, height: 400))
        view.click(try view.element("Open", role: "popup"))
        #expect(try !view.element("Empty", role: "menuitem").enabled)
        view.click(try view.element("Full", role: "menuitem"))
        #expect(view.texts.contains("Within"))
        let head = try view.element("Head", role: "menuheader").frame
        view.host.handle(.move(x: head.midX, y: head.midY, w: 500, h: 400, modifiers: .init()))
        #expect(!view.texts.contains("Within"))
    }

    @Test func theStyleAndTheIndicatorSayWhatIsDrawnAroundTheLabel() throws {
        let words = try Driven(Text("Label").fixedSize()).host.idealSize()
        for look in Look.allCases {
            for indicator in [Visibility.automatic, .visible, .hidden] {
                let view = try Driven(Styled(look: look, indicator: indicator))
                let size = try view.element("Label", role: "popup").frame.size
                // (tango tasks/linux/oracle: h4_menu, _borderless, _no_indicator and _plain)
                let shown = indicator == .visible || (indicator == .automatic && look != .plainButton)
                let added: Double = look.bare ? (shown ? 19.5 : 0) : (shown ? 47.5 : 24)
                #expect(abs(size.width - words.width - added) < 0.01, "\(look) \(indicator)")
                #expect(abs(size.height - (look.bare ? words.height : 24)) < 0.01, "\(look) \(indicator)")
            }
        }
    }

    @Test func aPickersOptionsAreItemsWithTheSelectedOneChecked() throws {
        let view = try Driven(Contents(), size: CGSize(width: 500, height: 400))
        view.click(try view.element("Open", role: "popup"))
        #expect(try view.element("Phone", role: "menuitem").selected)
        #expect(try !view.element("Tablet", role: "menuitem").selected)
        #expect(!view.frame.elements.contains { $0.label == "Viewer" })
        #expect(try !view.element("Extras", role: "menuheader").enabled)
        #expect(try !view.element("Fast", role: "menuitem").selected)
        view.click(try view.element("Tablet", role: "menuitem"))
        #expect(view.texts.contains("Tablet 2 slow none"))
        view.click(try view.element("Open", role: "popup"))
        view.click(try view.element("Fast", role: "menuitem"))
        #expect(view.texts.contains("Tablet 2 fast none"))
    }

    @Test func aMenuPickerAndAMenuAreSubmenus() throws {
        let view = try Driven(Contents(), size: CGSize(width: 500, height: 400))
        view.click(try view.element("Open", role: "popup"))
        #expect(!view.texts.contains("By 2"))
        view.click(try view.element("Sort", role: "menuitem"))
        #expect(try view.element("By 2", role: "menuitem").selected)
        view.click(try view.element("By 3", role: "menuitem"))
        #expect(view.texts.contains("Phone 3 slow none"))
        view.click(try view.element("Open", role: "popup"))
        // (pointing opens a submenu, and pointing elsewhere puts it away)
        let more = try view.element("More", role: "menuitem").frame
        view.host.handle(.move(x: more.midX, y: more.midY, w: 500, h: 400, modifiers: .init()))
        #expect(view.texts.contains("Send"))
        let fast = try view.element("Fast", role: "menuitem").frame
        view.host.handle(.move(x: fast.midX, y: fast.midY, w: 500, h: 400, modifiers: .init()))
        #expect(!view.texts.contains("Send"))
        view.click(try view.element("More", role: "menuitem"))
        view.click(try view.element("Send", role: "menuitem"))
        #expect(view.texts.contains("Phone 3 slow sent"))
    }

    @Test func aPickersDividerAndTitleAreKept() throws {
        let custom = try Driven(Contents(custom: true), size: CGSize(width: 500, height: 400))
        custom.click(try custom.element("Open", role: "popup"))
        #expect(try !custom.element("Custom", role: "menuitem").selected)
        let titled = try Driven(Titled())
        titled.click(try titled.element("Open", role: "popup"))
        _ = try titled.element("Thinking", role: "menuheader")
        #expect(try titled.element("Low", role: "menuitem").selected)
    }

    @Test func noLineStandsAtAnEndOrBesideAnother() {
        let graph = Context(
            pass: Pass(graph: Graph(), interaction: Interaction(), surface: NSView()), environment: EnvironmentValues())
        let items = graph.items(Shortcut().body)
        #expect(items.map(\.isDivider) == [false])
    }
}
