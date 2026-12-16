public import Foundation
import OoidgetAppKit

/// Something over the window that takes all input until it goes: a sheet, an alert, a dialog.
struct Presentation {
    var node: Node
    /// What Escape does where nothing in it takes it.
    var cancel: @MainActor () -> Void
    /// A popover: where its view is, and which side of it the popover opens on. Without one, a sheet's centre and veil.
    var anchor: Anchor?

    struct Anchor {
        let box: AnchorBox
        let edge: Edge
    }
}

/// Where a view was placed, for a popover to hang from.
@MainActor final class AnchorBox {
    var rect = CGRect.zero
    nonisolated init() {}
}

/// An alert's or a confirmation dialog's panel: a mark, the title, the message and the buttons.
struct AlertPanel<Message: View>: View {
    let title: String
    let message: Message
    let items: [MenuItem]
    let close: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "app.badge").font(.system(size: 40)).foregroundStyle(.tint)
            Text(title).font(.headline).multilineTextAlignment(.center)
            message.font(Font.system(size: 11)).multilineTextAlignment(.center)
            VStack(spacing: 8) {
                ForEach(Array(ordered.enumerated()), id: \.offset) { index, item in
                    button(item, isDefault: index == defaultIndex)
                }
            }
            .padding(.top, 6)
        }
        .padding(16)
        .frame(width: 260)
    }

    // (a Mac puts the cancelling button last)
    private var ordered: [MenuItem] { items.filter { $0.role != .cancel } + items.filter { $0.role == .cancel } }

    /// Return presses one button: the first that is neither a cancel nor a destructive choice.
    private var defaultIndex: Int? { ordered.firstIndex { $0.role == nil } }

    @ViewBuilder private func button(_ item: MenuItem, isDefault: Bool) -> some View {
        let plain = Button(
            role: item.role,
            action: {
                item.action?()
                close()
            }
        ) {
            Text(item.title).frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        // (a choice that is not available stays so in the panel)
        .disabled(!item.enabled)
        if item.role == .cancel {
            plain.keyboardShortcut(items.count == 1 ? .defaultAction : .cancelAction)
        } else if isDefault {
            plain.keyboardShortcut(.defaultAction)
        } else {
            plain
        }
    }
}

extension Context {
    /// `content` presented over the window, its `dismiss` closing it. Its place is taken first: what it presents itself
    /// lies over it.
    func present(
        _ name: String, anchor: Presentation.Anchor? = nil, close: @escaping @MainActor () -> Void,
        content: (Context) -> Node
    ) {
        let at = pass.presentations.count
        var inner = child(name)
        inner.environment = EnvironmentValues()
        inner.environment.colorScheme = environment.colorScheme
        inner.environment.openURL = environment.openURL
        inner.environment.openWindow = environment.openWindow
        inner.environment.dismiss = DismissAction(action: close)
        let node = content(inner)
        pass.presentations.insert(Presentation(node: node, cancel: close, anchor: anchor), at: at)
    }
}

/// The veil, the panel and its content of a presentation.
@MainActor func drawPresentation(_ presentation: Presentation, _ canvas: inout PaintCanvas) {
    let all = CGRect(origin: .zero, size: canvas.size)
    if let anchor = presentation.anchor {
        drawPopover(presentation, anchor, all, &canvas)
        return
    }
    canvas.region("veil \(canvas.layer)", all) { $0.blocks = true }
    canvas.fill(all, canvas.pick((0x000000, 0.18), (0x000000, 0.38)))
    let size = presentation.node.size(Proposal(all.size), canvas.measure)
    let width = min(size.width, all.width)
    let height = min(size.height, all.height)
    let panel = CGRect(
        x: ((all.width - width) / 2).rounded(), y: ((all.height - height) / 2).rounded(), width: width, height: height)
    canvas.shadow(panel, radius: 14, alpha: 0.35, blur: 40, y: 14)
    canvas.fill(panel, canvas.pick((0xf6f6f6, 1), (0x2c2c2e, 1)), radius: 14)
    canvas.clipped(panel, radius: 14) { canvas in presentation.node.place(panel, &canvas) }
    canvas.border(panel, canvas.pick((0x000000, 0.1), (0xffffff, 0.14)), radius: 14, width: 0.5)
}

/// An open menu: its items under the button, a check before the chosen one.
@MainActor func drawMenu(_ menu: OpenMenu, _ canvas: inout PaintCanvas) {
    let all = CGRect(origin: .zero, size: canvas.size)
    let interaction = canvas.interaction
    let close: @MainActor () -> Void = {
        interaction.menu = nil
        interaction.changed()
    }
    canvas.region("menu veil", all) {
        $0.blocks = true
        $0.down = { _ in close() }
    }
    var items = menu.items
    var path: [Int] = []
    var panel = drawMenuPanel(items, path: path, at: menu.origin, beside: nil, &canvas)
    for index in menu.open {
        guard items.indices.contains(index), let inner = items[index].submenu, let row = panel.rows[index] else {
            break
        }
        items = inner
        path.append(index)
        panel = drawMenuPanel(
            items, path: path, at: CGPoint(x: panel.frame.maxX - 2, y: row.minY - 5), beside: panel.frame, &canvas)
    }
}

/// Where a menu's panel lies, and its rows by the item's index.
private struct MenuPanel {
    var frame: CGRect
    var rows: [Int: CGRect] = [:]
}

/// The menu's panel at `origin`; a submenu that has no room there lies on the other side of the one it is `beside`.
@MainActor private func drawMenuPanel(
    _ items: [MenuItem], path: [Int], at origin: CGPoint, beside: CGRect?, _ canvas: inout PaintCanvas
) -> MenuPanel {
    let all = CGRect(origin: .zero, size: canvas.size)
    let font = Font.body
    let lead = items.contains(where: \.selected) ? 24.0 : 12
    let width = items.reduce(120.0) {
        let after = $1.shortcut.map { canvas.width($0.words, font) + 24 } ?? ($1.submenu == nil ? 0 : 16)
        return max($0, canvas.width($1.title, font) + lead + 24 + after)
    }.rounded(.up)
    // (a menu taller than the window goes on in further columns, so that all of it is in reach)
    let room = Double(all.height) - 8
    var places: [(column: Int, top: Double)] = []
    var (column, down, tallest) = (0, 5.0, 5.0)
    for item in items {
        let tall = item.isDivider ? 11.0 : 22
        if down + tall + 5 > room, down > 5 { (column, down) = (column + 1, 5) }
        places.append((column, down))
        down += tall
        tallest = max(tallest, down)
    }
    let height = tallest + 5
    let whole = width * Double(column + 1)
    var x = Double(origin.x)
    if let beside, x + whole > Double(all.width) - 4 { x = Double(beside.minX) - whole + 2 }
    let left = max(4, min(x, Double(all.width) - whole - 4))
    let y = max(4, min(Double(origin.y), Double(all.height) - height - 4))
    var panel = MenuPanel(frame: CGRect(x: left, y: y, width: whole, height: height))
    canvas.floatingPanel(panel.frame, .menu, radius: 10, shadow: (alpha: 0.25, blur: 20, y: 6))
    canvas.region("menu \(path)", panel.frame) { $0.blocks = true }
    for (index, item) in items.enumerated() {
        let row = CGRect(
            x: left + width * Double(places[index].column) + 5, y: y + places[index].top, width: width - 10,
            height: 22)
        panel.rows[index] = row
        drawMenuItem(item, path: path + [index], in: row, lead: lead, &canvas)
    }
    return panel
}

@MainActor private func drawMenuItem(
    _ item: MenuItem, path: [Int], in row: CGRect, lead: Double, _ canvas: inout PaintCanvas
) {
    let (x, top) = (Double(row.minX) - 5, Double(row.minY))
    if item.isDivider {
        let line = CGRect(x: x + 12, y: top + 5, width: Double(row.width) - 14, height: 1)
        return canvas.fill(line, canvas.rgba(.separator))
    }
    let font = item.isHeader ? Font(size: 11, weight: 600) : Font.body
    let baseline = top + (22 - font.line.height) / 2
    let interaction = canvas.interaction
    let id = "menu item \(path)"
    // (pointing at an item shows its submenu, and puts away any other at its depth)
    let show: @MainActor () -> Void = {
        let open = item.submenu != nil && item.enabled ? path : Array(path.dropLast())
        guard let menu = interaction.menu, menu.open != open else { return }
        interaction.menu?.open = open
        interaction.changed()
    }
    if item.isHeader {
        canvas.region(id, row) { $0.hover = { if $0 { show() } } }
        canvas.text(item.title, x: x + lead, top: baseline, font: font, canvas.rgba(Color.secondary))
        canvas.element("menuheader", item.title, row, enabled: false)
        canvas.texts.append(item.title)
        return
    }
    let opened = item.submenu != nil && interaction.menu?.open.starts(with: path) == true
    let lit = (interaction.hovered.contains(id) || opened) && item.enabled
    if lit { canvas.fill(row, canvas.rgba(.accentColor), radius: 6) }
    var ink: Color = item.role == .destructive ? .red : .primary
    if !item.enabled { ink = Color.secondary }
    let color = lit ? _RGBA.white : canvas.rgba(ink)
    let quiet = lit ? _RGBA.white : canvas.rgba(Color.secondary)
    canvas.text(item.title, x: x + lead, top: baseline, font: font, color)
    if let words = item.shortcut?.words {
        canvas.text(
            words, x: Double(row.maxX) - 12 - canvas.width(words, font), top: baseline, font: font, quiet)
    }
    if item.selected { canvas.symbol("checkmark", CGRect(x: x + 9, y: top + 5, width: 12, height: 12), color) }
    if item.submenu != nil {
        canvas.symbol("chevron.right", CGRect(x: Double(row.maxX) - 16, y: top + 6, width: 10, height: 10), quiet)
    }
    canvas.region(id, row) {
        $0.hover = { if $0 { show() } }
        guard item.enabled else { return }
        $0.press = {
            if item.submenu != nil { return show() }
            interaction.menu = nil
            interaction.changed()
            item.action?()
        }
    }
    canvas.element("menuitem", item.title, row, enabled: item.enabled, selected: item.selected)
    canvas.texts.append(item.title)
}

/// A popover: no veil to see, but a click outside it closes it. It opens on the side of its view the edge names (the edge
/// its arrow would be on), kept inside the window.
@MainActor private func drawPopover(
    _ presentation: Presentation, _ anchor: Presentation.Anchor, _ all: CGRect, _ canvas: inout PaintCanvas
) {
    canvas.region("veil \(canvas.layer)", all) {
        $0.blocks = true
        $0.press = presentation.cancel
    }
    let size = presentation.node.size(Proposal(all.size), canvas.measure)
    let (width, height) = (min(size.width, all.width), min(size.height, all.height))
    let at = anchor.box.rect
    let gap = 6.0
    var x = at.midX - width / 2
    var y = at.maxY + gap
    switch anchor.edge {
    case .leading:
        (x, y) = (at.maxX + gap, at.midY - height / 2)
    case .trailing:
        (x, y) = (at.minX - gap - width, at.midY - height / 2)
    case .bottom:
        y = at.minY - gap - height
    default: break
    }
    let panel = CGRect(
        x: min(max(x, 8), max(8, all.width - width - 8)).rounded(),
        y: min(max(y, 8), max(8, all.height - height - 8)).rounded(), width: width, height: height)
    canvas.floatingPanel(panel, .popover, radius: 10, shadow: (alpha: 0.3, blur: 24, y: 8))
    canvas.clipped(panel, radius: 10) { canvas in presentation.node.place(panel, &canvas) }
}
