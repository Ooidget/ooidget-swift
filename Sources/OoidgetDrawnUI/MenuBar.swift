import Foundation
import OoidgetAppKit

// A Mac's menu bar is outside the window. There is none here, so a document's window has one along its top, made of the
// app's commands and the few menus every document app has. Command is Ctrl, Option is Alt.

/// What the focused window publishes (`focusedSceneValue`), read by its menus (`FocusedValue`).
@MainActor enum FocusedNow {
    static var values = FocusedValues()
}

/// Links the property wrappers of commands as they are read, while a menu bar is made.
@MainActor enum CommandLinking {
    static var link: ((Any) -> Void)?
}

struct MenuShortcut: Equatable {
    var key: Int
    var modifiers: EventModifiers

    /// One of the keys that edit a text (select all, copy, paste, cut, undo): a text being edited has them first,
    /// whatever menu item also names them.
    var edits: Bool {
        modifiers.subtracting(.shift) == .command && "ACVXZ".unicodeScalars.contains { Int($0.value) == key }
    }

    /// Whether a key pressed with these held is this shortcut. Only ones held with Command or Option are: a plain key
    /// belongs to whatever has the keyboard.
    func matches(_ code: Int, ctrl: Bool, shift: Bool, alt: Bool) -> Bool {
        let command = modifiers.contains(.command) || modifiers.contains(.control)
        let option = modifiers.contains(.option)
        guard command || option else { return false }
        return code == key && ctrl == command && alt == option && shift == modifiers.contains(.shift)
    }

    var words: String {
        var said = ""
        if modifiers.contains(.command) || modifiers.contains(.control) { said += "Ctrl+" }
        if modifiers.contains(.option) { said += "Alt+" }
        if modifiers.contains(.shift) { said += "Shift+" }
        return said + Self.name(of: key)
    }

    private static func name(of key: Int) -> String {
        let named = [
            VirtualKey.enter: "Return", VirtualKey.escape: "Esc", VirtualKey.tab: "Tab", VirtualKey.space: "Space",
            VirtualKey.backspace: "Backspace", VirtualKey.delete: "Delete", VirtualKey.up: "Up",
            VirtualKey.down: "Down",
            VirtualKey.left: "Left", VirtualKey.right: "Right", VirtualKey.home: "Home", VirtualKey.end: "End",
        ]
        if let name = named[key] { return name }
        let marks = [
            186: ";", 187: "=", 188: ",", 189: "-", 190: ".", 191: "/", 192: "`", 219: "[", 220: "\\", 221: "]",
            222: "'",
        ]
        if let mark = marks[key] { return mark }
        return UnicodeScalar(key).map { String(Character($0)) } ?? "?"
    }
}

/// The menus of a window, in order.
@MainActor func menuTitle(_ menu: _CommandMenu, app: String) -> String {
    if let title = menu.title { return title }
    let placement = menu.placement ?? .help
    if [.appInfo, .appSettings, .appTermination, .appVisibility, .systemServices].contains(placement) { return app }
    if [.newItem, .saveItem, .importExport, .printItem].contains(placement) { return "File" }
    if [.undoRedo, .pasteboard, .textEditing, .textFormatting].contains(placement) { return "Edit" }
    if [.sidebar, .toolbar].contains(placement) { return "View" }
    if placement == .help { return "Help" }
    return "Window"
}

/// The bar: the app's menus, with New, Open, Save, Undo and Redo where the app's own leave them to the system.
struct MenuBar: Primitive {
    let app: String
    let commands: [any Commands]
    let save: @MainActor () -> Void

    private func shortcut(_ character: Character, _ modifiers: EventModifiers = .command) -> MenuShortcut {
        MenuShortcut(key: KeyEquivalent(character).code, modifiers: modifiers)
    }

    func nodes(_ context: Context) -> [Node] {
        var menus: [_CommandMenu] = []
        // (what is focused is the window's, held here only while its menus are read)
        defer { FocusedNow.values = FocusedValues() }
        FocusedNow.values = context.pass.focusedBefore
        var linked = 0
        CommandLinking.link = {
            linked += 1
            context.link($0, context.child("commands/\(linked)"))
        }
        for command in commands { command._menus(&menus) }
        CommandLinking.link = nil

        let undo = context.environment.undoManager
        var titles = [app, "File", "Edit", "View"]
        var items: [String: [MenuItem]] = [:]
        // (a Mac's app menu has this for an app with a Settings scene)
        if _Scenes.scenes.contains(where: { $0.kind == .settings }) {
            let open = context.environment.openSettings
            items[app] = [MenuItem(title: "Settings…", action: { open() }, shortcut: shortcut(","))]
        }
        items["File"] = [
            MenuItem(title: "New", action: { NSDocumentController.shared.newDocument(nil) }, shortcut: shortcut("n")),
            MenuItem(
                title: "Open…", action: { NSDocumentController.shared.openDocument(nil) }, shortcut: shortcut("o")),
            MenuItem(title: "Save", action: save, shortcut: shortcut("s")),
        ]
        items["Edit"] = [
            MenuItem(
                title: "Undo", enabled: undo?.canUndo ?? false, action: { undo?.undo() }, shortcut: shortcut("z"),
                yieldsToText: true),
            MenuItem(
                title: "Redo", enabled: undo?.canRedo ?? false, action: { undo?.redo() },
                shortcut: shortcut("z", [.command, .shift]), yieldsToText: true),
        ]
        for (index, menu) in menus.enumerated() {
            let title = menuTitle(menu, app: app)
            if !titles.contains(title) { titles.append(title) }
            let found = context.child("menu\(index)").items(menu.items)
            if found.isEmpty { continue }
            if !(items[title] ?? []).isEmpty { items[title, default: []].append(MenuItem()) }
            items[title, default: []] += found
        }
        // (an item acts on what its window had focused, whichever window drew last)
        let focus = context.pass.focusedBefore
        items = items.mapValues { found in found.map { bound($0, to: focus) } }
        context.pass.menuItems = titles.flatMap { items[$0] ?? [] }
        return [MenuBarNode(id: context.path, menus: titles.compactMap { title in items[title].map { (title, $0) } })]
    }

    /// The item, and those of its submenus, with `focus` as the focused values while its action runs.
    private func bound(_ item: MenuItem, to focus: FocusedValues) -> MenuItem {
        var bound = item
        bound.submenu = item.submenu?.map { self.bound($0, to: focus) }
        if let action = item.action {
            bound.action = {
                FocusedNow.values = focus
                defer { FocusedNow.values = FocusedValues() }
                action()
            }
        }
        return bound
    }
}

final class MenuBarNode: Node {
    static let height = 26.0
    let id: String
    let menus: [(String, [MenuItem])]
    init(id: String, menus: [(String, [MenuItem])]) {
        self.id = id
        self.menus = menus
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(width: proposal.width ?? 600, height: Self.height)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.fill(rect, canvas.pick((0xf6f6f6, 1), (0x2a2a2c, 1)))
        canvas.fill(CGRect(x: rect.minX, y: rect.maxY - 1, width: rect.width, height: 1), canvas.rgba(.separator))
        let font = Font.body
        var x = Double(rect.minX) + 6
        for (title, items) in menus {
            let width = canvas.width(title, font) + 18
            let box = CGRect(x: x, y: Double(rect.minY) + 2, width: width, height: Self.height - 5)
            let part = "\(id)/\(title)"
            if canvas.interaction.hovered.contains(part) {
                canvas.fill(box, canvas.pick((0x000000, 0.08), (0xffffff, 0.12)), radius: 5)
            }
            canvas.text(
                title, x: x + 9, top: Double(box.midY) - font.line.height / 2, font: font, canvas.rgba(.primary))
            let interaction = canvas.interaction
            let origin = CGPoint(x: box.minX, y: box.maxY + 2)
            canvas.region(part, box) { $0.press = { interaction.menu = OpenMenu(items: items, origin: origin) } }
            canvas.element("popup", title, box, value: "", enabled: true)
            x += width
        }
    }
}
