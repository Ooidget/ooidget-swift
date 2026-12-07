public import Foundation
import OoidgetAppKit

// Containers an app lays its views out in beyond the stacks: lazy stacks (laid out whole: nothing is made on demand),
// grids, disclosure and group boxes, split views, tabs, a view that is the first that fits.

// MARK: Lazy stacks

/// A vertical stack: laid out whole (everything is made at once; the scroll view clips it).
public struct LazyVStack<Content: View>: View {
    let alignment: HorizontalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(
        alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = [],
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: some View { VStack(alignment: alignment, spacing: spacing) { content } }
}

public struct LazyHStack<Content: View>: View {
    let alignment: VerticalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(
        alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = [],
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: some View { HStack(alignment: alignment, spacing: spacing) { content } }
}

public struct PinnedScrollableViews: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let sectionHeaders = PinnedScrollableViews(rawValue: 1)
    public static let sectionFooters = PinnedScrollableViews(rawValue: 2)
}

// MARK: Grids

public struct GridItem: Sendable {
    public enum Size: Sendable {
        case fixed(CGFloat)
        case flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity)
        case adaptive(minimum: CGFloat, maximum: CGFloat = .infinity)
    }
    public var size: Size
    public var spacing: CGFloat?
    public var alignment: Alignment?
    public init(_ size: Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {
        self.size = size
        self.spacing = spacing
        self.alignment = alignment
    }
}

/// Views in rows of columns made from the column specs, as wide as the room is. The rows are as tall as their tallest.
final class ColumnGridNode: Node {
    let columns: [GridItem]
    let spacing: Double
    let rowSpacing: Double
    let parts: [Node]
    override var children: [Node] { parts }

    init(columns: [GridItem], spacing: Double, rowSpacing: Double, parts: [Node]) {
        self.columns = columns
        self.spacing = spacing
        self.rowSpacing = rowSpacing
        self.parts = parts
    }

    /// The widths of the columns in a width.
    private func widths(in room: Double) -> [Double] {
        var made: [Double] = []
        var flexible: [(index: Int, least: Double, most: Double)] = []
        for column in columns {
            switch column.size {
            case .fixed(let width): made.append(Double(width))
            case .flexible(let least, let most):
                flexible.append((made.count, Double(least), Double(most)))
                made.append(Double(least))
            case .adaptive(let least, let most):
                let each = max(Double(least), 1)
                let count = max(1, Int(((room + spacing) / (each + spacing)).rounded(.down)))
                let width = min(Double(most), max(each, (room - Double(count - 1) * spacing) / Double(count)))
                made += Array(repeating: width, count: count)
            }
        }
        // (what the flexible columns share is what the others leave)
        let gaps = Double(max(made.count - 1, 0)) * spacing
        var taken = 0.0
        for (index, width) in made.enumerated() where !flexible.contains(where: { $0.index == index }) {
            taken += width
        }
        var left = room - taken - gaps
        var open = flexible
        while !open.isEmpty {
            let share = left / Double(open.count)
            let capped = open.filter { share > $0.most }
            if capped.isEmpty { break }
            for column in capped {
                made[column.index] = column.most
                left -= column.most
            }
            open.removeAll { entry in capped.contains { $0.index == entry.index } }
        }
        let share = open.isEmpty ? 0 : left / Double(open.count)
        for column in open { made[column.index] = max(column.least, share) }
        return made
    }

    private func rows(_ proposal: Proposal, _ measure: TextMeasuring) -> (widths: [Double], heights: [Double]) {
        let room = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        var wide = 0.0
        for column in columns {
            switch column.size {
            case .fixed(let width): wide += Double(width) + spacing
            case .flexible(let least, _), .adaptive(let least, _): wide += Double(least) + spacing
            }
        }
        let widths = widths(in: room ?? wide)
        var heights: [Double] = []
        var index = 0
        while index < parts.count {
            var tallest = 0.0
            for column in widths.indices where index + column < parts.count {
                let size = parts[index + column].size(Proposal(width: widths[column], height: nil), measure)
                tallest = max(tallest, Double(size.height))
            }
            heights.append(tallest)
            index += max(widths.count, 1)
        }
        return (widths, heights)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let (widths, heights) = rows(proposal, measure)
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? widths.reduce(0, +)
        let height = heights.reduce(0, +) + Double(max(heights.count - 1, 0)) * rowSpacing
        return CGSize(width: width, height: height)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let (widths, heights) = rows(Proposal(width: Double(rect.width), height: nil), canvas.measure)
        var y = Double(rect.minY)
        var index = 0
        for height in heights {
            var x = Double(rect.minX)
            for column in widths.indices where index + column < parts.count {
                let alignment = columns[min(column, columns.count - 1)].alignment ?? .center
                parts[index + column].placeAligned(
                    in: CGRect(x: x, y: y, width: widths[column], height: height), alignment, &canvas)
                x += widths[column] + spacing
            }
            y += height + rowSpacing
            index += max(widths.count, 1)
        }
    }
}

public struct LazyVGrid<Content: View>: Primitive {
    let columns: [GridItem]
    let spacing: CGFloat?
    let content: Content
    public init(
        columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = [], @ViewBuilder content: () -> Content
    ) {
        self.columns = columns
        self.spacing = spacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let gap = Double(spacing ?? 8)
        let across = Double(columns.first?.spacing ?? 8)
        return [ColumnGridNode(columns: columns, spacing: across, rowSpacing: gap, parts: context.resolve(content))]
    }
}

public struct LazyHGrid<Content: View>: Primitive {
    let content: Content
    let spacing: CGFloat?
    public init(
        rows: [GridItem], alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = [], @ViewBuilder content: () -> Content
    ) {
        self.spacing = spacing
        self.content = content()
    }
    /// Laid out as one row: the rows' count is not a width to share.
    func nodes(_ context: Context) -> [Node] {
        [
            StackNode(
                axis: .horizontal, spacing: Double(spacing ?? 8), alignment: .center,
                children: context.resolve(content))
        ]
    }
}

/// A row of a grid: its views are the cells.
public struct GridRow<Content: View>: Primitive {
    let content: Content
    public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] { [GridRowNode(cells: context.resolve(content))] }
}

final class GridRowNode: Node {
    let cells: [Node]
    override var children: [Node] { cells }
    init(cells: [Node]) { self.cells = cells }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let sizes = cells.map { $0.size(Proposal(width: nil, height: nil), measure) }
        return CGSize(width: sizes.reduce(0) { $0 + $1.width }, height: sizes.map(\.height).max() ?? 0)
    }
}

/// Rows of cells whose columns are as wide as the widest cell in them.
final class GridNode: Node {
    let rows: [Node]
    let horizontal: Double
    let vertical: Double
    let alignment: Alignment
    override var children: [Node] { rows }

    init(rows: [Node], horizontal: Double, vertical: Double, alignment: Alignment) {
        self.rows = rows
        self.horizontal = horizontal
        self.vertical = vertical
        self.alignment = alignment
    }

    private func cells(_ row: Node) -> [Node] { (row as? GridRowNode)?.cells ?? [row] }

    private func metrics(_ measure: TextMeasuring) -> (columns: [Double], heights: [Double]) {
        var columns: [Double] = []
        var heights: [Double] = []
        for row in rows {
            var tallest = 0.0
            for (index, cell) in cells(row).enumerated() {
                let size = cell.size(Proposal(width: nil, height: nil), measure)
                // (a row that is not a GridRow spans the grid: it makes no column wider)
                if row is GridRowNode {
                    if index >= columns.count { columns.append(0) }
                    columns[index] = max(columns[index], Double(size.width))
                }
                tallest = max(tallest, Double(size.height))
            }
            heights.append(tallest)
        }
        return (columns, heights)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let (columns, heights) = metrics(measure)
        var width = columns.reduce(0, +) + Double(max(columns.count - 1, 0)) * horizontal
        for row in rows where !(row is GridRowNode) {
            width = max(width, Double(row.size(Proposal(width: nil, height: nil), measure).width))
        }
        return CGSize(width: width, height: heights.reduce(0, +) + Double(max(heights.count - 1, 0)) * vertical)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let (columns, heights) = metrics(canvas.measure)
        var y = Double(rect.minY)
        for (row, height) in zip(rows, heights) {
            var x = Double(rect.minX)
            if row is GridRowNode {
                for (index, cell) in cells(row).enumerated() {
                    cell.placeAligned(
                        in: CGRect(x: x, y: y, width: columns[index], height: height), alignment, &canvas)
                    x += columns[index] + horizontal
                }
            } else {
                row.placeAligned(in: CGRect(x: x, y: y, width: Double(rect.width), height: height), alignment, &canvas)
            }
            y += height + vertical
        }
    }
}

public struct Grid<Content: View>: Primitive {
    let alignment: Alignment
    let horizontalSpacing: CGFloat?
    let verticalSpacing: CGFloat?
    let content: Content
    public init(
        alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        [
            GridNode(
                rows: context.resolve(content), horizontal: Double(horizontalSpacing ?? 8),
                vertical: Double(verticalSpacing ?? 8), alignment: alignment)
        ]
    }
}

// MARK: Disclosure and boxes

/// A header that opens and closes what is under it.
public struct DisclosureGroup<Label: View, Content: View>: View {
    let label: Label
    let content: Content
    let expanded: Binding<Bool>?
    @State private var own = false

    public init(isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
        expanded = isExpanded
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
        expanded = nil
    }

    private var isOpen: Binding<Bool> { expanded ?? $own }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                isOpen.wrappedValue.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isOpen.wrappedValue ? "chevron.down" : "chevron.right")
                        .font(.caption.bold()).foregroundStyle(.secondary)
                    label
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            if isOpen.wrappedValue { content.padding(.leading, 16) }
        }
    }
}

extension DisclosureGroup where Label == Text {
    public init<S: StringProtocol>(_ title: S, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

/// Content in a rounded box, with a label over it.
public struct GroupBox<Label: View, Content: View>: View {
    let label: Label
    let content: Content
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            label.font(.headline)
            content
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5), in: .rect(cornerRadius: 6))
    }
}

extension GroupBox where Label == EmptyView {
    public init(@ViewBuilder content: () -> Content) { self.init(content: content) { EmptyView() } }
}
extension GroupBox where Label == Text {
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

// MARK: Split views, tabs, choices

public struct HSplitView<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { HStack(spacing: 1) { content } }
}
public struct VSplitView<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { VStack(spacing: 1) { content } }
}

/// One tab of a tab view: the view it shows, by the value it is chosen with.
public struct Tab<Value: Hashable, Content: View>: Primitive {
    let title: String
    let value: Value
    let content: Content
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, value: Value, @ViewBuilder content: () -> Content
    ) {
        self.title = String(title)
        self.value = value
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        [TabNode(context.child("tab").single(content), title: title, value: AnyHashable(value))]
    }
}

final class TabNode: Wrapper {
    let title: String
    let value: AnyHashable
    init(_ content: Node, title: String, value: AnyHashable) {
        self.title = title
        self.value = value
        super.init(content)
    }
}

/// Tabs along the top of the view that is chosen: the view of the tab whose value is the selection is shown.
public struct TabView<SelectionValue: Hashable, Content: View>: Primitive {
    let selection: Binding<SelectionValue>
    let content: Content
    public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {
        self.selection = selection
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let tabs = context.child("tabs").resolve(content).compactMap { $0 as? TabNode }
        let current = AnyHashable(selection.wrappedValue)
        var bar: [Node] = []
        for (index, tab) in tabs.enumerated() {
            let value = tab.value.base as? SelectionValue
            let chosen = tab.value == current
            let button = Button(tab.title) { if let value { selection.wrappedValue = value } }
            let styled: AnyView =
                chosen
                ? AnyView(button.buttonStyle(BorderedProminentButtonStyle())) : AnyView(button.buttonStyle(.bordered))
            bar.append(context.child("bar \(index)").single(styled))
        }
        let strip = StackNode(axis: .horizontal, spacing: 6, alignment: Alignment.center, children: bar)
        let shown: [Node] = tabs.first { $0.value == current }.map { [$0] } ?? []
        return [StackNode(axis: .vertical, spacing: 12, alignment: Alignment.center, children: [strip] + shown)]
    }
}

/// The first of its views that fits the room offered.
public struct ViewThatFits<Content: View>: Primitive {
    let content: Content
    public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] { [FitNode(context.resolve(content))] }
}
final class FitNode: Node {
    let options: [Node]
    override var children: [Node] { options }
    init(_ options: [Node]) { self.options = options }
    private func chosen(_ proposal: Proposal, _ measure: TextMeasuring) -> Node? {
        for option in options {
            let size = option.size(Proposal(width: nil, height: nil), measure)
            if (proposal.width.map { Double(size.width) <= $0 + 0.5 } ?? true)
                && (proposal.height.map { Double(size.height) <= $0 + 0.5 } ?? true)
            {
                return option
            }
        }
        return options.last
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        chosen(proposal, measure)?.size(proposal, measure) ?? .zero
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        chosen(Proposal(width: Double(rect.width), height: Double(rect.height)), canvas.measure)?
            .place(rect, &canvas)
    }
}

// MARK: Scrolling to a view

/// Scrolls to a view by its id: not done here yet, a scroll view keeps where it is.
@MainActor public struct ScrollViewProxy {
    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {}
}

public struct ScrollViewReader<Content: View>: View {
    let content: (ScrollViewProxy) -> Content
    public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) { self.content = content }
    public var body: some View { content(ScrollViewProxy()) }
}

// MARK: Presenting and changing

extension View {
    public func sheet<V: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> V) -> some View {
        attached("sheet") { context in
            guard isPresented.wrappedValue else { return }
            context.present("sheet", close: { isPresented.wrappedValue = false }, content: { $0.single(content()) })
        }
    }

    /// `action` when the value changes, told the old and the new (and at the first frame with `initial`).
    public func onChange<V: Equatable>(
        of value: V, initial: Bool = false, _ action: @escaping @MainActor (V, V) -> Void
    ) -> some View {
        attached("onChange2") { context in
            let before = context.graph.replace(context.path, with: value)
            if before.map({ $0 != value }) ?? initial {
                let old = before ?? value
                context.graph.afterRender.append { action(old, value) }
            }
        }
    }
    /// The older form: `action` is told the new value.
    public func onChange<V: Equatable>(of value: V, perform action: @escaping @MainActor (V) -> Void) -> some View {
        onChange(of: value) { _, new in action(new) }
    }
}

extension PrimitiveButtonStyle where Self == LinkButtonStyle {
    /// A button that looks like a link.
    public static var link: LinkButtonStyle { .init() }
}
public struct LinkButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .borderless }
}
