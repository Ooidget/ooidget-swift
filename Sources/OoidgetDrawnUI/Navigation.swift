public import Foundation
import OoidgetAppKit

public struct ToolbarItemGroup<Content: View>: Primitive {
    let content: Content
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] { context.child("items").resolve(content) }
}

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
        // (the detail first: its title is the window's, over one the whole view is given)
        let main = context.child("detail").single(detail)
        if visibility?.wrappedValue == .detailOnly { return [main] }
        return [SplitNode(sidebar: side.single(sidebar), detail: main, pass: context.pass)]
    }
}

final class SplitNode: Node {
    let sidebar: Node
    let detail: Node
    let pass: Pass
    static let bar = 52.0
    init(sidebar: Node, detail: Node, pass: Pass) {
        self.sidebar = sidebar
        self.detail = detail
        self.pass = pass
    }
    override var children: [Node] { [sidebar, detail] }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(
            width: proposal.width.map { $0.isFinite ? $0 : 900 } ?? 900,
            height: proposal.height.map { $0.isFinite ? $0 : 640 } ?? 640)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let asked = sidebar.find(ColumnWidthNode.self)?.width ?? .init(least: 180, ideal: 220, most: 320)
        let width = min(max(asked.ideal, asked.least), asked.most)
        let side = CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height)
        let main = CGRect(x: side.maxX, y: rect.minY, width: rect.width - width, height: rect.height)
        // (the sidebar's material, behind the window: as the window's own fill, in `ViewHost`)
        canvas.fill(side, canvas.pick((0xf2f2f3, 1), (0x232930, 1)))
        var below = CGRect(x: side.minX, y: side.minY + Self.bar, width: side.width, height: side.height - Self.bar)
        if let search = pass.sidebarSearch {
            let height = search.size(Proposal(width: Double(below.width), height: nil), canvas.measure).height
            search.place(CGRect(x: below.minX, y: below.minY, width: below.width, height: height), &canvas)
            below = CGRect(x: below.minX, y: below.minY + height, width: below.width, height: below.height - height)
        }
        sidebar.placeAligned(in: below, .top, &canvas)
        detail.placeAligned(
            in: CGRect(x: main.minX, y: main.minY + Self.bar, width: main.width, height: main.height - Self.bar),
            .center, &canvas)
        toolbar(CGRect(x: main.minX, y: main.minY, width: main.width, height: Self.bar), &canvas)
        // (the divider lies on the sidebar's last half point)
        canvas.fill(CGRect(x: side.maxX - 0.5, y: rect.minY, width: 0.5, height: rect.height), canvas.rgba(.separator))
    }

    private func toolbar(_ bar: CGRect, _ canvas: inout PaintCanvas) {
        // (the title bar's material, behind the window: as the window's own fill, in `ViewHost`)
        canvas.fill(bar, canvas.pick((0xffffff, 1), (0x2a2c2e, 1)))
        canvas.fill(CGRect(x: bar.minX, y: bar.maxY - 1, width: bar.width, height: 1), canvas.rgba(.separator))
        let items = pass.toolbar
        let sizes = items.map { $0.size(Proposal(width: nil, height: nil), canvas.measure) }
        let total = sizes.reduce(0) { $0 + Double($1.width) } + 4 * Double(max(items.count - 1, 0))
        var x = Double(bar.maxX) - 12 - total
        if !items.isEmpty {
            let capsule = CGRect(x: x - 4, y: Double(bar.midY) - 18, width: total + 8, height: 36)
            let outline = Outline(capsule, radius: 18)
            canvas.outside(outline) { $0.shadow(capsule, radius: 18, alpha: 0.1, blur: 8, y: 1) }
            canvas.backdrop(outline, .glass(.regular, dark: canvas.appearance._isDark, size: capsule.size))
        }
        for (item, size) in zip(items, sizes) {
            item.place(
                CGRect(
                    x: x, y: Double(bar.midY - size.height / 2), width: Double(size.width), height: Double(size.height)),
                &canvas)
            x += Double(size.width) + 4
        }
        if let title = pass.title {
            let font = Font(size: 15, weight: 700)
            canvas.text(
                title, x: Double(bar.minX) + 18, top: Double(bar.midY) - font.line.height / 2, font: font,
                canvas.rgba(.primary))
            canvas.texts.append(title)
            canvas.element(
                "title", title,
                CGRect(
                    x: Double(bar.minX) + 18, y: Double(bar.midY) - font.line.height / 2,
                    width: canvas.width(title, font), height: font.line.height))
        }
    }
}
