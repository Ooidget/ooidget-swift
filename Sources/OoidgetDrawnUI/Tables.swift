public import Foundation
import OoidgetAppKit

// Rows of columns under a header (tango tasks/linux/oracle, `h5_table_*`), and trees of rows.

/// Linux Foundation's comparator initializers require a sendable key path; Apple's public API does not.
func _sendableKeyPath<Root, Value>(_ keyPath: KeyPath<Root, Value>) -> any KeyPath<Root, Value> & Sendable {
    unsafeBitCast(keyPath, to: (any KeyPath<Root, Value> & Sendable).self)
}

/// A column as its table lays it out, whatever it shows.
public struct _TableColumn<RowValue: Identifiable> {
    var title: AnyView
    var cell: @MainActor (RowValue) -> AnyView
    /// What sorts by it.
    var comparator: KeyPathComparator<RowValue>?
    var least = 10.0
    var ideal: Double?
    var most = Double.infinity
}

@MainActor public protocol TableColumnContent<TableRowValue, TableColumnSortComparator> {
    associatedtype TableRowValue: Identifiable = TableColumnBody.TableRowValue
    associatedtype TableColumnSortComparator: SortComparator = TableColumnBody.TableColumnSortComparator
    associatedtype TableColumnBody: TableColumnContent
    var tableColumnBody: TableColumnBody { get }
    var _columns: [_TableColumn<TableRowValue>] { get }
}
extension TableColumnContent where TableColumnBody == Never {
    public var tableColumnBody: Never { fatalError("Never has no table column body") }
}
extension Never: TableColumnContent {
    public typealias TableRowValue = Never
    public typealias TableColumnSortComparator = Never
    public typealias TableColumnBody = Never
    public var tableColumnBody: Never { fatalError("Never has no table column body") }
    public var _columns: [_TableColumn<Never>] { [] }
}
extension Optional: TableColumnContent where Wrapped: TableColumnContent {
    public typealias TableRowValue = Wrapped.TableRowValue
    public typealias TableColumnSortComparator = Wrapped.TableColumnSortComparator
    public typealias TableColumnBody = Never
    public typealias TableRowBody = Never
    public var tableColumnBody: Never { fatalError("Never has no table column body") }
    public var _columns: [_TableColumn<Wrapped.TableRowValue>] { self?._columns ?? [] }
}

public struct TableColumn<RowValue: Identifiable, Sort: SortComparator, Content: View, Label: View>:
    TableColumnContent
{
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort
    public typealias TableColumnBody = Never
    var column: _TableColumn<RowValue>
    public var _columns: [_TableColumn<RowValue>] { [column] }
    /// As wide as this.
    public func width(_ width: CGFloat? = nil) -> TableColumn {
        guard let width else { return self }
        return self.width(min: width, ideal: width, max: width)
    }
    public func width(min: CGFloat? = nil, ideal: CGFloat? = nil, max: CGFloat? = nil) -> TableColumn {
        var copy = self
        if let min { copy.column.least = Double(min) }
        if let max { copy.column.most = Double(max) }
        copy.column.ideal = ideal.map { Double($0) } ?? copy.column.ideal
        return copy
    }
}
extension TableColumn where Sort == Never, Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: @escaping (RowValue) -> Content) {
        column = _TableColumn(title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) })
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) })
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(Text(title)), cell: { AnyView(content($0)) })
    }
    public init(_ text: Text, @ViewBuilder content: @escaping (RowValue) -> Content) {
        column = _TableColumn(title: AnyView(text), cell: { AnyView(content($0)) })
    }
}
extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    public init<V: Comparable>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<V: Comparable>(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, V>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol, V: Comparable>(
        _ title: S, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init<V: Comparable>(
        _ text: Text, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) }, comparator: KeyPathComparator(_sendableKeyPath(value))
        )
    }
}
extension TableColumn where Sort == KeyPathComparator<RowValue>, Content == Text, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(Text($0[keyPath: value])) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(Text($0[keyPath: value])) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(Text($0[keyPath: value])) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(Text($0[keyPath: value])) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
}
extension TableColumn where Sort == Never, Content == Text, Label == Text {
    public init(_ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String>) {
        column = _TableColumn(title: AnyView(Text(titleKey)), cell: { AnyView(Text($0[keyPath: value])) })
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>) {
        column = _TableColumn(title: AnyView(Text(titleResource)), cell: { AnyView(Text($0[keyPath: value])) })
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, value: KeyPath<RowValue, String>) {
        column = _TableColumn(title: AnyView(Text(title)), cell: { AnyView(Text($0[keyPath: value])) })
    }
    public init(_ text: Text, value: KeyPath<RowValue, String>) {
        column = _TableColumn(title: AnyView(text), cell: { AnyView(Text($0[keyPath: value])) })
    }
}

public struct TupleTableColumnContent<RowValue: Identifiable, Sort: SortComparator, T>: TableColumnContent {
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort
    public typealias TableColumnBody = Never
    public var value: T
    public let _columns: [_TableColumn<RowValue>]
    init(_ value: T, valueType: RowValue.Type, sortType: Sort.Type) {
        self.value = value
        self._columns = []
    }
    init(_ value: T, columns: [_TableColumn<RowValue>]) {
        self.value = value
        self._columns = columns
    }
}

extension _ConditionalContent: TableColumnContent
where
    First: TableColumnContent, Second: TableColumnContent, First.TableRowValue == Second.TableRowValue,
    First.TableColumnSortComparator == Second.TableColumnSortComparator
{
    public typealias TableRowValue = First.TableRowValue
    public typealias TableColumnSortComparator = First.TableColumnSortComparator
    public typealias TableColumnBody = Never
    public var tableColumnBody: Never { fatalError("Never has no table column body") }
    public var _columns: [_TableColumn<First.TableRowValue>] {
        switch branch {
        case .first(let content): content._columns
        case .second(let content): content._columns
        }
    }
}

@resultBuilder @MainActor public struct TableColumnBuilder<RowValue: Identifiable, Sort: SortComparator> {
    public static func buildExpression<Content: View, Label: View>(
        _ column: TableColumn<RowValue, Sort, Content, Label>
    ) -> TableColumn<RowValue, Sort, Content, Label> { column }
    @_disfavoredOverload public static func buildExpression<Content: View, Label: View>(
        _ column: TableColumn<RowValue, Never, Content, Label>
    ) -> TableColumn<RowValue, Never, Content, Label> { column }
    public static func buildExpression<C: TableColumnContent>(_ column: C) -> C
    where RowValue == C.TableRowValue, Sort == C.TableColumnSortComparator { column }
    @_disfavoredOverload public static func buildExpression<C: TableColumnContent>(_ column: C) -> C
    where RowValue == C.TableRowValue, C.TableColumnSortComparator == Never { column }
    public static func buildBlock<C: TableColumnContent>(_ column: C) -> C
    where RowValue == C.TableRowValue, Sort == C.TableColumnSortComparator { column }
    @_disfavoredOverload public static func buildBlock<C: TableColumnContent>(_ column: C) -> C
    where RowValue == C.TableRowValue, C.TableColumnSortComparator == Never { column }
    public static func buildIf<C: TableColumnContent>(_ column: C?) -> C?
    where RowValue == C.TableRowValue, Sort == C.TableColumnSortComparator { column }
    @_disfavoredOverload public static func buildIf<C: TableColumnContent>(_ column: C?) -> C?
    where RowValue == C.TableRowValue, C.TableColumnSortComparator == Never { column }
    public static func buildEither<T: TableColumnContent, F: TableColumnContent>(first: T)
        -> _ConditionalContent<T, F>
    where
        RowValue == T.TableRowValue, Sort == T.TableColumnSortComparator,
        T.TableColumnSortComparator == F.TableColumnSortComparator,
        T.TableRowValue == F.TableRowValue
    {
        _ConditionalContent(branch: .first(first))
    }
    @_disfavoredOverload public static func buildEither<T: TableColumnContent, F: TableColumnContent>(first: T)
        -> _ConditionalContent<T, F>
    where
        RowValue == T.TableRowValue, T.TableColumnSortComparator == Never, T.TableRowValue == F.TableRowValue,
        F.TableColumnSortComparator == Never
    {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<T: TableColumnContent, F: TableColumnContent>(second: F)
        -> _ConditionalContent<T, F>
    where
        RowValue == T.TableRowValue, Sort == F.TableColumnSortComparator,
        T.TableColumnSortComparator == F.TableColumnSortComparator,
        T.TableRowValue == F.TableRowValue
    {
        _ConditionalContent(branch: .second(second))
    }
    @_disfavoredOverload public static func buildEither<T: TableColumnContent, F: TableColumnContent>(second: F)
        -> _ConditionalContent<T, F>
    where
        RowValue == T.TableRowValue, T.TableColumnSortComparator == Never, T.TableRowValue == F.TableRowValue,
        F.TableColumnSortComparator == Never
    {
        _ConditionalContent(branch: .second(second))
    }
    public static func buildLimitedAvailability(_ content: any TableColumnContent<RowValue, Sort>)
        -> some TableColumnContent<RowValue, Sort>
    {
        LimitedAvailabilityTableColumnContent(base: content)
    }
    @_disfavoredOverload public static func buildLimitedAvailability(
        _ content: any TableColumnContent<RowValue, Never>
    ) -> some TableColumnContent<RowValue, Never> {
        LimitedAvailabilityTableColumnContent(base: content)
    }
}

struct LimitedAvailabilityTableColumnContent<RowValue: Identifiable, Sort: SortComparator>: TableColumnContent {
    typealias TableRowValue = RowValue
    typealias TableColumnSortComparator = Sort
    typealias TableColumnBody = Never
    let base: any TableColumnContent<RowValue, Sort>
    public var _columns: [_TableColumn<RowValue>] { base._columns }
}

public struct Table<Value, Rows, Columns>: Primitive
where
    Value == Rows.TableRowValue, Rows: TableRowContent, Columns: TableColumnContent,
    Rows.TableRowValue == Columns.TableRowValue
{
    let data: [Value]
    let selection: ListSelection?
    let sortOrder: Binding<[KeyPathComparator<Value>]>?
    let columns: [_TableColumn<Value>]

    init(
        _ data: [Value], _ selection: ListSelection?, _ sortOrder: Binding<[KeyPathComparator<Value>]>?,
        _ columns: [_TableColumn<Value>]
    ) {
        self.data = data
        self.selection = selection
        self.sortOrder = sortOrder
        self.columns = columns
    }
    public init<Data>(
        _ data: Data, @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Columns.TableRowValue == Data.Element
    {
        self.init(Array(data), nil, nil, columns()._columns)
    }
    public init<Data, Sort>(
        _ data: Data, sortOrder: Binding<[Sort]>, @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Sort: SortComparator,
        Columns.TableRowValue == Data.Element, Data.Element == Sort.Compared
    {
        self.init(Array(data), nil, Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<Data>(
        _ data: Data, selection: Binding<Value.ID?>, @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Columns.TableRowValue == Data.Element
    {
        self.init(Array(data), List<Value.ID, EmptyView>.one(selection), nil, columns()._columns)
    }
    public init<Data, Sort>(
        _ data: Data, selection: Binding<Value.ID?>, sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Sort: SortComparator,
        Columns.TableRowValue == Data.Element, Data.Element == Sort.Compared
    {
        self.init(
            Array(data), List<Value.ID, EmptyView>.one(selection), Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<Data>(
        _ data: Data, selection: Binding<Set<Value.ID>>, @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Columns.TableRowValue == Data.Element
    {
        self.init(Array(data), List<Value.ID, EmptyView>.several(selection), nil, columns()._columns)
    }
    public init<Data, Sort>(
        _ data: Data, selection: Binding<Set<Value.ID>>, sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Sort: SortComparator,
        Columns.TableRowValue == Data.Element, Data.Element == Sort.Compared
    {
        self.init(
            Array(data), List<Value.ID, EmptyView>.several(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }

    static func keyPathSortOrder<Sort: SortComparator>(_ binding: Binding<[Sort]>) -> Binding<
        [KeyPathComparator<Value>]
    >? {
        binding as? Binding<[KeyPathComparator<Value>]>
    }

    func nodes(_ context: Context) -> [Node] {
        let layout = TableLayout(columns.map { .init(least: $0.least, ideal: $0.ideal, most: $0.most) })
        var inner = context.child("rows")
        inner.environment.place = .list
        inner.environment.formColumns = false
        inner.environment.stackAxis = nil
        inner.environment.lineLimit = 1
        inner.environment.scrolling = ScrollBehavior()
        let container = ContainerSize(Proposal(width: nil, height: nil))
        inner.environment.container = container
        inner.environment.isSelectedTag = selection?.isSelected
        let columns = columns
        let rows = ForEach(data) { value in TableCells(value: value, columns: columns, layout: layout) }
        let nodes = zip(inner.resolve(rows), data).map { TagNode($0, tag: AnyHashable($1.id)) }
        let sections = nodes.isEmpty ? [] : [SectionNode(header: nil, rows: nodes, footer: nil)]
        let list = RowsNode(
            sections: sections, selection: selection, metrics: .table(columns: columns.count),
            context: context.with { $0.alternatingRows = $0.alternatingRows ?? true })
        return [
            StackNode(
                axis: .vertical, spacing: 0, alignment: .center,
                children: [
                    header(layout, context),
                    ScrollNode(
                        id: context.path + "/scroll", axis: .vertical, context: context, container: container, list),
                ])
        ]
    }

    private func header(_ layout: TableLayout, _ context: Context) -> Node {
        var own = context.child("header")
        own.environment.font = Font(size: 11, weight: 500)
        own.environment.lineLimit = 1
        own.environment.place = .plain
        let sortOrder = sortOrder
        let first = sortOrder?.wrappedValue.first
        let titles = columns.enumerated().map { index, column in
            let isFirst = first != nil && column.comparator?.keyPath == first?.keyPath
            var sort: (@MainActor () -> Void)?
            if let sortOrder, var next = column.comparator {
                sort = {
                    // (a second press on the column that sorts turns the order round)
                    if isFirst { next.order = first?.order == .forward ? .reverse : .forward }
                    sortOrder.wrappedValue = [next] + sortOrder.wrappedValue.filter { $0.keyPath != next.keyPath }
                }
            }
            return TableHeaderNode.Title(
                node: own.child("\(index)").single(column.title), sort: sort,
                ascending: isFirst ? first?.order == .forward : nil)
        }
        return TableHeaderNode(titles, layout, id: own.path, mover: context.placing)
    }
}

/// How wide a table's columns are: those that say, as they say; the rest share what is left.
struct TableLayout {
    struct Column { let least: Double, ideal: Double?, most: Double }
    private let columns: [Column]
    /// Between one column's content and the next one's.
    static let gap = 17.0
    init(_ columns: [Column]) { self.columns = columns }

    /// Where each begins and how wide it is, in the width a row's content has.
    func places(_ width: Double) -> [(x: Double, width: Double)] {
        let room = width - Self.gap * Double(max(columns.count - 1, 0))
        var widths = columns.map { $0.ideal.map { _ in 0 } ?? $0.least }
        for (index, column) in columns.enumerated() {
            if let ideal = column.ideal { widths[index] = min(max(ideal, column.least), column.most) }
        }
        var open = columns.indices.filter { columns[$0].ideal == nil }
        var left = room - columns.indices.filter { columns[$0].ideal != nil }.reduce(0) { $0 + widths[$1] }
        // (one at its least or its most leaves the rest to the others)
        while !open.isEmpty {
            let share = left / Double(open.count)
            let bound = open.filter { share < columns[$0].least || share > columns[$0].most }
            if bound.isEmpty {
                for index in open { widths[index] = share }
                break
            }
            for index in bound {
                widths[index] = min(max(share, columns[index].least), columns[index].most)
                left -= widths[index]
            }
            open.removeAll { bound.contains($0) }
        }
        var x = 0.0
        return widths.map { width in
            defer { x += width + Self.gap }
            return (x, width)
        }
    }
}

/// A row's cells, each in its column.
struct TableCells<Value: Identifiable>: Primitive {
    let value: Value
    let columns: [_TableColumn<Value>]
    let layout: TableLayout
    func nodes(_ context: Context) -> [Node] {
        let cells = columns.enumerated().map { context.child("\($0.offset)").single($0.element.cell(value)) }
        return [TableRowNode(cells, layout)]
    }
}
final class TableRowNode: Node {
    private let cells: [Node]
    private let layout: TableLayout
    init(_ cells: [Node], _ layout: TableLayout) {
        self.cells = cells
        self.layout = layout
    }
    override var children: [Node] { cells }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 240
        let tallest = zip(cells, layout.places(width)).reduce(0.0) {
            max($0, Double($1.0.size(Proposal(width: $1.1.width, height: nil), measure).height))
        }
        return CGSize(width: width, height: tallest)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        for (cell, place) in zip(cells, layout.places(Double(rect.width))) {
            cell.placeAligned(
                in: CGRect(x: rect.minX + place.x, y: rect.minY, width: place.width, height: rect.height), .leading,
                &canvas)
        }
    }
}

/// The titles of a table's columns, and what sorts by each.
final class TableHeaderNode: Node {
    struct Title {
        let node: Node
        let sort: (@MainActor () -> Void)?
        /// For the column that sorts: whether the least is first.
        let ascending: Bool?
    }
    private let titles: [Title]
    private let layout: TableLayout
    private let id: String
    private let mover: Mover
    init(_ titles: [Title], _ layout: TableLayout, id: String, mover: Mover) {
        self.titles = titles
        self.layout = layout
        self.id = id
        self.mover = mover
    }
    override var children: [Node] { titles.map(\.node) }
    private static let height = 28.0, outset = 2.0
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 240, height: Self.height)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let shown = mover.frame(rect)
        let ink = canvas.pick((0x000000, 0.1), (0xffffff, 0.1))
        canvas.fill(CGRect(x: shown.minX, y: shown.maxY - 1, width: shown.width, height: 1), ink)
        let lead = ListMetrics.inset.lead
        let places = layout.places(Double(rect.width) - lead - ListMetrics.inset.trail)
        for (index, (title, place)) in zip(titles, places).enumerated() {
            let x = lead + place.x
            if index > 0 {
                canvas.fill(
                    CGRect(x: shown.minX + x - TableLayout.gap / 2, y: shown.minY + 6, width: 1, height: 16), ink)
            }
            let box = CGRect(x: shown.minX + x - 6, y: shown.minY, width: place.width + 12, height: Self.height - 1)
            if let sort = title.sort {
                canvas.region("\(id) \(index)", box) { $0.press = sort }
                canvas.element("button", title.node.words, box, selected: title.ascending != nil)
            }
            if let ascending = title.ascending {
                canvas.chevron(
                    CGPoint(x: box.maxX - 10, y: box.midY), up: ascending, half: 3, rise: 3,
                    canvas.rgba(.secondary), width: 1.25)
            }
            title.node.placeAligned(
                in: CGRect(
                    x: rect.minX + x + Self.outset, y: rect.minY, width: max(0, place.width - Self.outset),
                    height: Self.height), .leading, &canvas)
        }
    }
}

// MARK: Trees

@MainActor private func _outlineBindingChildren<C: MutableCollection & RandomAccessCollection, E>(
    _ row: Binding<E>, _ children: WritableKeyPath<E, C?>
) -> Binding<C>? where E == C.Element {
    guard row.wrappedValue[keyPath: children] != nil else { return nil }
    return Binding(
        get: { row.wrappedValue[keyPath: children]! },
        set: { newValue in
            var element = row.wrappedValue
            element[keyPath: children] = newValue
            row.wrappedValue = element
        }
    )
}

/// A row for each element, those with children under them opening onto them.
@MainActor public struct OutlineGroup<Data: RandomAccessCollection, ID: Hashable, Parent, Leaf, Subgroup> {
    let rows: [Data.Element]
    let idOf: (Data.Element) -> ID
    let childrenOf: (Data.Element) -> Data?
    let content: (Data.Element) -> Leaf

    init(
        rows: [Data.Element], idOf: @escaping (Data.Element) -> ID, childrenOf: @escaping (Data.Element) -> Data?,
        content: @escaping (Data.Element) -> Leaf
    ) {
        self.rows = rows
        self.idOf = idOf
        self.childrenOf = childrenOf
        self.content = content
    }

    func flatElements(_ roots: [Data.Element]) -> [Data.Element] {
        var all: [Data.Element] = []
        func visit(_ element: Data.Element) {
            all.append(element)
            if let under = childrenOf(element) {
                for child in under { visit(child) }
            }
        }
        for root in roots { visit(root) }
        return all
    }
}

extension OutlineGroup: View where Parent: View, Leaf: View, Subgroup: View {
    public var body: some View { ForEach(rows, id: idOf) { branch($0) } }
    private func branch(_ element: Data.Element) -> AnyView {
        guard let under = childrenOf(element) else { return AnyView(content(element)) }
        return AnyView(
            DisclosureGroup {
                Self(rows: Array(under), idOf: idOf, childrenOf: childrenOf, content: content)
            } label: {
                content(element)
            })
    }
}

extension OutlineGroup
where
    ID == Data.Element.ID, Parent: View, Parent == Leaf,
    Subgroup == DisclosureGroup<Parent, OutlineSubgroupChildren>, Data.Element: Identifiable
{
    public init<DataElement>(
        _ root: DataElement, children: KeyPath<DataElement, Data?>,
        @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement: Identifiable, DataElement == Data.Element {
        self.init(
            rows: [root], idOf: { $0.id }, childrenOf: { $0[keyPath: children] }, content: content)
    }
    public init<DataElement>(
        _ data: Data, children: KeyPath<DataElement, Data?>,
        @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement: Identifiable, DataElement == Data.Element {
        self.init(
            rows: Array(data), idOf: { $0.id }, childrenOf: { $0[keyPath: children] }, content: content)
    }
    public init<C, E>(
        _ root: Binding<E>, children: WritableKeyPath<E, C?>,
        @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    )
    where
        Data == Binding<C>, ID == E.ID, C: MutableCollection, C: RandomAccessCollection, E: Identifiable,
        E == C.Element
    {
        self.init(
            rows: [root], idOf: { $0.id },
            childrenOf: { _outlineBindingChildren($0, children) }, content: content)
    }
    public init<C, E>(
        _ data: Binding<C>, children: WritableKeyPath<E, C?>,
        @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    )
    where
        Data == Binding<C>, ID == E.ID, C: MutableCollection, C: RandomAccessCollection, E: Identifiable,
        E == C.Element
    {
        self.init(
            rows: Array(data), idOf: { $0.id },
            childrenOf: { _outlineBindingChildren($0, children) }, content: content)
    }
}

extension OutlineGroup
where Parent: View, Parent == Leaf, Subgroup == DisclosureGroup<Parent, OutlineSubgroupChildren> {
    public init<DataElement>(
        _ root: DataElement, id: KeyPath<DataElement, ID>, children: KeyPath<DataElement, Data?>,
        @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where DataElement == Data.Element {
        self.init(
            rows: [root], idOf: { $0[keyPath: id] }, childrenOf: { $0[keyPath: children] }, content: content)
    }
    public init<DataElement>(
        _ data: Data, id: KeyPath<DataElement, ID>, children: KeyPath<DataElement, Data?>,
        @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where DataElement == Data.Element {
        self.init(
            rows: Array(data), idOf: { $0[keyPath: id] }, childrenOf: { $0[keyPath: children] }, content: content)
    }
    public init<C, E>(
        _ root: Binding<E>, id: KeyPath<E, ID>, children: WritableKeyPath<E, C?>,
        @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    ) where Data == Binding<C>, C: MutableCollection, C: RandomAccessCollection, E == C.Element {
        self.init(
            rows: [root], idOf: { $0.wrappedValue[keyPath: id] },
            childrenOf: { _outlineBindingChildren($0, children) }, content: content)
    }
    public init<C, E>(
        _ data: Binding<C>, id: KeyPath<E, ID>, children: WritableKeyPath<E, C?>,
        @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    ) where Data == Binding<C>, C: MutableCollection, C: RandomAccessCollection, E == C.Element {
        self.init(
            rows: Array(data), idOf: { $0.wrappedValue[keyPath: id] },
            childrenOf: { _outlineBindingChildren($0, children) }, content: content)
    }
}

extension OutlineGroup
where
    ID == Data.Element.ID, Parent: TableRowContent, Parent == Leaf, Leaf == Subgroup,
    Data.Element == Parent.TableRowValue
{
    public init<DataElement>(
        _ root: DataElement, children: KeyPath<DataElement, Data?>
    )
    where
        ID == DataElement.ID, Parent == TableRow<DataElement>, Leaf == TableRow<DataElement>,
        Subgroup == TableRow<DataElement>, DataElement: Identifiable, DataElement == Data.Element
    {
        self.init(rows: [root], idOf: { $0.id }, childrenOf: { $0[keyPath: children] }, content: { TableRow($0) })
    }
    public init<DataElement>(
        _ data: Data, children: KeyPath<DataElement, Data?>
    )
    where
        ID == DataElement.ID, Parent == TableRow<DataElement>, Leaf == TableRow<DataElement>,
        Subgroup == TableRow<DataElement>, DataElement: Identifiable, DataElement == Data.Element
    {
        self.init(
            rows: Array(data), idOf: { $0.id }, childrenOf: { $0[keyPath: children] }, content: { TableRow($0) })
    }
    public init<DataElement>(
        _ root: DataElement, children: KeyPath<DataElement, Data?>,
        @TableRowBuilder<DataElement> content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement == Data.Element {
        self.init(
            rows: [root], idOf: { $0.id }, childrenOf: { $0[keyPath: children] }, content: content)
    }
    public init<DataElement>(
        _ root: DataElement, id: KeyPath<DataElement, ID>, children: KeyPath<DataElement, Data?>,
        @TableRowBuilder<DataElement> content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement == Data.Element {
        self.init(
            rows: [root], idOf: { $0[keyPath: id] }, childrenOf: { $0[keyPath: children] }, content: content)
    }
    public init<DataElement>(
        _ data: Data, children: KeyPath<DataElement, Data?>,
        @TableRowBuilder<DataElement> content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement == Data.Element {
        self.init(
            rows: Array(data), idOf: { $0.id }, childrenOf: { $0[keyPath: children] }, content: content)
    }
    public init<DataElement>(
        _ data: Data, id: KeyPath<DataElement, ID>, children: KeyPath<DataElement, Data?>,
        @TableRowBuilder<DataElement> content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement == Data.Element {
        self.init(
            rows: Array(data), idOf: { $0[keyPath: id] }, childrenOf: { $0[keyPath: children] }, content: content)
    }
}

extension OutlineGroup: TableRowContent
where
    ID == Data.Element.ID, Parent: TableRowContent, Parent == Leaf, Leaf == Subgroup,
    Data.Element == Parent.TableRowValue
{
    public typealias TableRowValue = Leaf.TableRowValue

    public var tableRowBody: some TableRowContent {
        TableForEachContent(flatElements(rows))
    }
    public var _rowValue: Parent.TableRowValue? { _allRowValues.first }
    public var _allRowValues: [Parent.TableRowValue] {
        flatElements(rows).flatMap { content($0)._allRowValues }
    }
}

extension List {
    /// The rows of a tree, each chosen by its element's id.
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Data, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(selection: selection) { OutlineGroup(data, children: children, content: rowContent) }
    }
}
extension List where SelectionValue == Never {
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Data, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(chosen: nil) { OutlineGroup(data, children: children, content: rowContent) }
    }
}
