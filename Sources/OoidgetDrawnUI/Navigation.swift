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
public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: Primitive {
    let sidebar: Sidebar
    /// The column between the two, of a split view with three.
    let content: Content
    let detail: Detail
    var visibility: Binding<NavigationSplitViewVisibility>?
    public init(
        @ViewBuilder sidebar: () -> Sidebar, @ViewBuilder content: () -> Content, @ViewBuilder detail: () -> Detail
    ) {
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }
    func nodes(_ context: Context) -> [Node] {
        var side = context.child("sidebar")
        side.environment.place = .sidebar
        side.environment.inSidebarColumn = true
        let unknown = Proposal(width: nil, height: nil)
        let containers = (
            sidebar: ContainerSize(unknown), middle: ContainerSize(unknown), detail: ContainerSize(unknown)
        )
        side.environment.container = containers.sidebar
        // (with no binding of the app's, the toggle keeps the columns that show itself)
        let kept = context.graph.storage(context.path + ".columns", initial: NavigationSplitViewVisibility.automatic)
        let columns = visibility ?? Binding(get: { kept.value }, set: { kept.value = $0 })
        let hasMiddle = !(content is EmptyView)
        let showsMiddle = hasMiddle && columns.wrappedValue != .detailOnly
        let showsSidebar = columns.wrappedValue != .detailOnly && !(hasMiddle && columns.wrappedValue == .doubleColumn)
        let navigator = context.graph.storage(context.path + "/~navigator", initial: Navigator(isSplit: true)).value
        let interaction = context.interaction
        navigator.changed = { interaction.changed() }
        navigator.destinations = [:]
        navigator.presented = []
        side.environment.navigator = navigator
        let center = context.child("content").with {
            $0.inSplitView = true
            $0.navigator = navigator
            $0.container = containers.middle
        }
        // (hidden, not gone: what it keeps is there when it comes back)
        if !showsSidebar { context.graph.keep(under: side.path) }
        if hasMiddle, !showsMiddle { context.graph.keep(under: center.path) }
        func columnsBeside() -> (sidebar: Node?, middle: Node?) {
            let middle = showsMiddle ? center.single(content) : nil
            return (showsSidebar ? side.single(sidebar) : nil, middle)
        }
        // (the detail first: its title is the window's, over one the whole view is given)
        let own = context.child("detail").with {
            $0.inSplitView = true
            $0.container = containers.detail
        }
        var beside: (sidebar: Node?, middle: Node?)
        let main: Node
        if navigator.pushed.isEmpty {
            main = own.single(detail)
            beside = columnsBeside()
        } else {
            // (a link says what it shows as it is made, so here its column comes first, hidden or not; the detail's title
            // and toolbar items still go before the columns')
            let pass = context.pass
            let before = (title: pass.title, toolbar: pass.toolbar)
            (pass.title, pass.toolbar) = (nil, [])
            beside = columnsBeside()
            let columns = (title: pass.title, toolbar: pass.toolbar)
            if hasMiddle, !showsMiddle { pass.unseen { _ = center.single(content) } }
            if !showsSidebar { pass.unseen { _ = side.single(sidebar) } }
            (pass.title, pass.toolbar) = (before.title, before.toolbar)
            let pushed = navigator.pushed[0]
            main = own.child("pushed \(pushed.id)").single(pushed.view)
            pass.title = pass.title ?? columns.title
            pass.toolbar += columns.toolbar
        }
        return [
            SplitNode(
                sidebar: beside.sidebar, content: beside.middle, detail: main,
                toggle: toggle(columns, shown: showsSidebar, to: hasMiddle ? .doubleColumn : .detailOnly, context),
                pass: context.pass, containers: containers)
        ]
    }

    private func toggle(
        _ columns: Binding<NavigationSplitViewVisibility>, shown: Bool, to hidden: NavigationSplitViewVisibility,
        _ context: Context
    ) -> Node {
        var own = context.child("toggle")
        own.environment.place = .toolbar
        own.environment.iconOnlyLabels = true
        let button = Button("Toggle Sidebar", systemImage: "sidebar.left") {
            columns.wrappedValue = shown ? hidden : .all
        }
        return own.single(button)
    }
}

extension NavigationSplitView where Content == EmptyView {
    public init(@ViewBuilder sidebar: () -> Sidebar, @ViewBuilder detail: () -> Detail) {
        self.init(sidebar: sidebar, content: { EmptyView() }, detail: detail)
    }
}

final class SplitNode: Node {
    let sidebar: Node?
    let content: Node?
    let detail: Node
    let toggle: Node
    let pass: Pass
    /// How large each column is to what it holds.
    typealias Containers = (sidebar: ContainerSize, middle: ContainerSize, detail: ContainerSize)
    private let containers: Containers
    init(sidebar: Node?, content: Node?, detail: Node, toggle: Node, pass: Pass, containers: Containers) {
        self.containers = containers
        self.sidebar = sidebar
        self.content = content
        self.detail = detail
        self.toggle = toggle
        self.pass = pass
    }
    override var children: [Node] { [sidebar, content, detail].compactMap { $0 } }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(
            width: proposal.width.map { $0.isFinite ? $0 : 900 } ?? 900,
            height: proposal.height.map { $0.isFinite ? $0 : 640 } ?? 640)
    }

    private func column(_ sidebar: Node, _ rect: CGRect, _ canvas: inout PaintCanvas) -> Double {
        // (tango tasks/linux/oracle, `h6_window_*`: whatever the window's width)
        let asked = sidebar.find(ColumnWidthNode.self)?.width ?? .init(least: 144, ideal: 144, most: 144)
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
        containers.sidebar.become(Proposal(below.size), around: sidebar)
        sidebar.placeAligned(in: below, .top, &canvas)
        return width
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let width = sidebar.map { column($0, rect, &canvas) }
        let edge = Double(rect.minX) + (width ?? 0)
        let middle = content.map { content in
            let asked = content.find(ColumnWidthNode.self)?.width ?? .init(least: 200, ideal: 200, most: 200)
            return min(max(asked.ideal, asked.least), asked.most)
        }
        if let content, let middle {
            let column = CGRect(
                x: edge, y: Double(rect.minY) + ToolbarBar.height, width: middle,
                height: Double(rect.height) - ToolbarBar.height)
            containers.middle.become(Proposal(column.size), around: content)
            content.placeAligned(in: column, .center, &canvas)
        }
        // (the divider between the two has a point of its own)
        let x = edge + (middle.map { $0 + 1 } ?? 0)
        let column = CGRect(
            x: x, y: Double(rect.minY) + ToolbarBar.height, width: Double(rect.maxX) - x,
            height: Double(rect.height) - ToolbarBar.height)
        containers.detail.become(Proposal(column.size), around: detail)
        detail.placeAligned(in: column, .center, &canvas)
        let removed = pass.removedToolbarItems
        ToolbarBar(
            entries: pass.toolbar, toggle: removed.contains(.sidebarToggle) ? nil : toggle,
            title: removed.contains(.title) ? nil : pass.title ?? pass.documentTitle,
            frame: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: ToolbarBar.height), sidebar: width
        ).draw(&canvas)
        // (the divider lies on the sidebar's last half point, through the title bar)
        if width != nil {
            canvas.fill(
                CGRect(x: edge - 0.5, y: rect.minY, width: 0.5, height: rect.height), canvas.rgba(.separator))
        }
        if middle != nil {
            canvas.fill(
                CGRect(
                    x: x - 1, y: Double(rect.minY) + ToolbarBar.height, width: 1,
                    height: Double(rect.height) - ToolbarBar.height), canvas.rgba(.separator))
        }
    }
}
