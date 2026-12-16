public import Foundation
import OoidgetAppKit

public struct NavigationSplitViewColumnWidth {
    var least, ideal, most: Double
}

/// A column's width, asked by a view in it.
final class ColumnWidthNode: Wrapper {
    let width: NavigationSplitViewColumnWidth
    init(_ content: Node, width: NavigationSplitViewColumnWidth) {
        self.width = width
        super.init(content)
    }
}

/// A sidebar beside a detail, under a toolbar that carries the window's title and items.
public struct NavigationSplitView<Sidebar: View, Detail: View>: Primitive {
    let sidebar: Sidebar
    let detail: Detail
    var visibility: Binding<NavigationSplitViewVisibility>?
    public init(@ViewBuilder sidebar: () -> Sidebar, @ViewBuilder detail: () -> Detail) {
        self.sidebar = sidebar()
        self.detail = detail()
    }
    func nodes(_ context: Context) -> [Node] {
        var side = context.child("sidebar")
        side.environment.place = .sidebar
        side.environment.inSidebarColumn = true
        // (with no binding of the app's, the toggle keeps the columns that show itself)
        let kept = context.graph.storage(context.path + ".columns", initial: NavigationSplitViewVisibility.automatic)
        let columns = visibility ?? Binding(get: { kept.value }, set: { kept.value = $0 })
        let shown = columns.wrappedValue != .detailOnly
        // (hidden, not gone: what it keeps is there when it comes back)
        if !shown { context.graph.keep(under: side.path) }
        // (the detail first: its title is the window's, over one the whole view is given)
        let main = context.child("detail").single(detail)
        return [
            SplitNode(
                sidebar: shown ? side.single(sidebar) : nil, detail: main,
                toggle: toggle(columns, context.child("toggle")), pass: context.pass)
        ]
    }

    private func toggle(_ columns: Binding<NavigationSplitViewVisibility>, _ context: Context) -> Node {
        var own = context
        own.environment.place = .toolbar
        own.environment.iconOnlyLabels = true
        let button = Button("Toggle Sidebar", systemImage: "sidebar.left") {
            columns.wrappedValue = columns.wrappedValue == .detailOnly ? .all : .detailOnly
        }
        return own.single(button)
    }
}

final class SplitNode: Node {
    let sidebar: Node?
    let detail: Node
    let toggle: Node
    let pass: Pass
    init(sidebar: Node?, detail: Node, toggle: Node, pass: Pass) {
        self.sidebar = sidebar
        self.detail = detail
        self.toggle = toggle
        self.pass = pass
    }
    override var children: [Node] { [sidebar, detail].compactMap { $0 } }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(
            width: proposal.width.map { $0.isFinite ? $0 : 900 } ?? 900,
            height: proposal.height.map { $0.isFinite ? $0 : 640 } ?? 640)
    }

    private func column(_ sidebar: Node, _ rect: CGRect, _ canvas: inout PaintCanvas) -> Double {
        let asked = sidebar.find(ColumnWidthNode.self)?.width ?? .init(least: 180, ideal: 220, most: 320)
        let width = min(max(asked.ideal, asked.least), asked.most)
        let side = CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height)
        // (the sidebar's material, behind the window: as the window's own fill, in `ViewHost`)
        canvas.fill(side, canvas.pick((0xf2f2f3, 1), (0x232930, 1)))
        var below = CGRect(
            x: side.minX, y: side.minY + ToolbarBar.height, width: side.width,
            height: side.height - ToolbarBar.height)
        if let search = pass.sidebarSearch, !pass.removedToolbarItems.contains(.search) {
            let height = search.size(Proposal(width: Double(below.width), height: nil), canvas.measure).height
            search.place(CGRect(x: below.minX, y: below.minY, width: below.width, height: height), &canvas)
            below = CGRect(x: below.minX, y: below.minY + height, width: below.width, height: below.height - height)
        }
        sidebar.placeAligned(in: below, .top, &canvas)
        return width
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let width = sidebar.map { column($0, rect, &canvas) }
        let x = Double(rect.minX) + (width ?? 0)
        detail.placeAligned(
            in: CGRect(
                x: x, y: Double(rect.minY) + ToolbarBar.height, width: Double(rect.maxX) - x,
                height: Double(rect.height) - ToolbarBar.height), .center, &canvas)
        let removed = pass.removedToolbarItems
        ToolbarBar(
            entries: pass.toolbar, toggle: removed.contains(.sidebarToggle) ? nil : toggle,
            title: removed.contains(.title) ? nil : pass.title,
            frame: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: ToolbarBar.height), sidebar: width
        ).draw(&canvas)
        // (the divider lies on the sidebar's last half point, under the title bar)
        if width != nil {
            canvas.fill(
                CGRect(
                    x: x - 0.5, y: Double(rect.minY) + ToolbarBar.height, width: 0.5,
                    height: Double(rect.height) - ToolbarBar.height), canvas.rgba(.separator))
        }
    }
}
