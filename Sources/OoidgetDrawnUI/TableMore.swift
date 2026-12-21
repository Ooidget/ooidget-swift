import Foundation
import OoidgetAppKit

extension TableColumn {
    @available(*, deprecated, message: "Please pass one or more parameters to modify a column's width.")
    public func width() -> TableColumn { self }
}
extension TableColumn where Sort: SortComparator, RowValue == Sort.Compared, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, sortUsing comparator: Sort,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) })
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, sortUsing comparator: Sort,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) })
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, sortUsing comparator: Sort, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(Text(title)), cell: { AnyView(content($0)) })
    }
    public init(
        _ text: Text, sortUsing comparator: Sort, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(text), cell: { AnyView(content($0)) })
    }
}

extension TableColumnContent {
    public func alignment(_ alignment: TableColumnAlignment) -> some TableColumnContent<
        TableRowValue, TableColumnSortComparator
    > {
        self
    }
    public func customizationID(_ id: String) -> some TableColumnContent<TableRowValue, TableColumnSortComparator> {
        self
    }
    public func defaultVisibility(_ visibility: Visibility) -> some TableColumnContent<
        TableRowValue, TableColumnSortComparator
    > { self }
    public func disabledCustomizationBehavior(_ behavior: TableColumnCustomizationBehavior) -> some TableColumnContent<
        TableRowValue, TableColumnSortComparator
    > {
        self
    }
}

/// Repeating columns for each element of a collection.
public struct TableColumnForEach<Data, ID, RowValue, Sort, Content>: TableColumnContent
where
    Data: RandomAccessCollection, ID: Hashable, RowValue == Content.TableRowValue,
    Sort == Content.TableColumnSortComparator, Content: TableColumnContent
{
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort
    public typealias TableColumnBody = Never
    public var data: Data
    public var content: (Data.Element) -> Content
    public var _columns: [_TableColumn<RowValue>] {
        data.flatMap { content($0)._columns }
    }
    public init(
        _ data: Data, id: KeyPath<Data.Element, ID>,
        @TableColumnBuilder<RowValue, Sort> content: @escaping (Data.Element) -> Content
    ) {
        self.data = data
        self.content = content
    }
    public init(
        _ data: Data, @TableColumnBuilder<RowValue, Sort> content: @escaping (Data.Element) -> Content
    ) where ID == Data.Element.ID, Data.Element: Identifiable {
        self.init(data, id: \.id, content: content)
    }
    public init(
        _ data: Range<Int>, @TableColumnBuilder<RowValue, Sort> content: @escaping (Int) -> Content
    ) where Data == Range<Int>, ID == Int {
        self.init(data, id: \.self, content: content)
    }
}

/// A table's user customization of its columns.
public struct TableColumnCustomization<RowValue: Identifiable>: Codable, Equatable {
    private enum CodingKeys: String, CodingKey { case visibility }
    var visibility: [String: Visibility] = [:]
    public init() {}
    public subscript(visibility id: String) -> Visibility {
        get { visibility[id] ?? .automatic }
        set { visibility[id] = newValue }
    }
    public mutating func resetOrder() {}
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let stored = try container.decodeIfPresent([String: String].self, forKey: .visibility) ?? [:]
        visibility = stored.mapValues { name in
            switch name {
            case "visible": .visible
            case "hidden": .hidden
            default: .automatic
            }
        }
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        let stored = visibility.mapValues { value -> String in
            switch value {
            case .visible: "visible"
            case .hidden: "hidden"
            case .automatic: "automatic"
            }
        }
        try container.encode(stored, forKey: .visibility)
    }
    public static func == (a: TableColumnCustomization, b: TableColumnCustomization) -> Bool {
        a.visibility.mapValues { String(describing: $0) } == b.visibility.mapValues { String(describing: $0) }
    }
}

public struct AutomaticTableStyle: TableStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct BorderedTableStyle: TableStyle {
    public var alternatesRowBackgrounds = false
    public init() {}
    public init(alternatesRowBackgrounds: Bool) { self.alternatesRowBackgrounds = alternatesRowBackgrounds }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct InsetTableStyle: TableStyle {
    public var alternatesRowBackgrounds = false
    public init() {}
    public init(alternatesRowBackgrounds: Bool) { self.alternatesRowBackgrounds = alternatesRowBackgrounds }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension TableStyle where Self == AutomaticTableStyle {
    public static var automatic: AutomaticTableStyle { .init() }
}
extension TableStyle where Self == BorderedTableStyle {
    public static var bordered: BorderedTableStyle { .init() }
    public static func bordered(alternatesRowBackgrounds: Bool) -> BorderedTableStyle {
        .init(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}
extension TableStyle where Self == InsetTableStyle {
    public static var inset: InsetTableStyle { .init() }
    public static func inset(alternatesRowBackgrounds: Bool) -> InsetTableStyle {
        .init(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

/// A row's content in a table.
@MainActor public protocol TableRowContent<TableRowValue> {
    associatedtype TableRowValue: Identifiable = TableRowBody.TableRowValue
    associatedtype TableRowBody: TableRowContent
    var tableRowBody: TableRowBody { get }
    var _rowValue: TableRowValue? { get }
    var _allRowValues: [TableRowValue] { get }
}
extension TableRowContent where TableRowBody == Never {
    public var tableRowBody: Never { fatalError("Never has no table row body") }
}
extension TableRowContent {
    public var _rowValue: TableRowValue? { nil }
    public var _allRowValues: [TableRowValue] { _rowValue.map { [$0] } ?? [] }
    public func selectionDisabled(_ disabled: Bool = true) -> some TableRowContent<TableRowValue> { self }
    public func onHover(perform action: @escaping (Bool) -> Void) -> some TableRowContent<TableRowValue> { self }
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> ModifiedContent<
        Self, _ContextMenuTableRowModifier<M>
    > {
        ModifiedContent(content: self, modifier: _ContextMenuTableRowModifier())
    }
    public func contextMenu<M: View, P: View>(
        @ViewBuilder menuItems: () -> M, @ViewBuilder preview: () -> P
    ) -> ModifiedContent<Self, _ContextMenuPreviewTableRowModifier<M, P>> {
        ModifiedContent(content: self, modifier: _ContextMenuPreviewTableRowModifier())
    }
    public func itemProvider(_ provider: (() -> NSItemProvider?)?) -> ModifiedContent<
        Self, ItemProviderTableRowModifier
    > {
        ModifiedContent(content: self, modifier: ItemProviderTableRowModifier())
    }
}
extension Never: TableRowContent {
    public typealias TableRowBody = Never
    public var tableRowBody: Never { fatalError("Never has no table row body") }
    public var _rowValue: Never? { nil }
    public var _allRowValues: [Never] { [] }
}
extension _ConditionalContent: TableRowContent
where First: TableRowContent, Second: TableRowContent, First.TableRowValue == Second.TableRowValue {
    public typealias TableRowBody = Never
    public var tableRowBody: Never { fatalError("Never has no table row body") }
    public var _rowValue: First.TableRowValue? {
        switch branch {
        case .first(let content): content._rowValue
        case .second(let content): content._rowValue
        }
    }
    public var _allRowValues: [First.TableRowValue] {
        switch branch {
        case .first(let content): content._allRowValues
        case .second(let content): content._allRowValues
        }
    }
}
extension Optional: TableRowContent where Wrapped: TableRowContent {
    public typealias TableRowBody = Never
    public var tableRowBody: Never { fatalError("Never has no table row body") }
    public var _rowValue: Wrapped.TableRowValue? { self?._rowValue }
    public var _allRowValues: [Wrapped.TableRowValue] { self?._allRowValues ?? [] }
}
public struct TableRow<RowValue: Identifiable>: TableRowContent {
    public typealias TableRowBody = Never
    public let row: RowValue
    public var _rowValue: RowValue? { row }
    public var _allRowValues: [RowValue] { [row] }
    public init(_ row: RowValue) { self.row = row }
}
public struct TupleTableRowContent<RowValue: Identifiable, T>: TableRowContent {
    public typealias TableRowBody = Never
    public var value: T
    var firstValue: RowValue?
    var allValues: [RowValue]
    public var _rowValue: RowValue? { firstValue }
    public var _allRowValues: [RowValue] { allValues }
    public init() where T == () {
        value = ()
        firstValue = nil
        allValues = []
    }
    init(_ value: T, rows: [RowValue]) {
        self.value = value
        self.firstValue = rows.first
        self.allValues = rows
    }
}
@resultBuilder @MainActor public struct TableRowBuilder<Value: Identifiable> {
    public static func buildExpression<C: TableRowContent>(_ content: C) -> C where Value == C.TableRowValue {
        content
    }
    public static func buildBlock<C: TableRowContent>(_ content: C) -> C where Value == C.TableRowValue {
        content
    }
    public static func buildIf<C: TableRowContent>(_ content: C?) -> C? where Value == C.TableRowValue { content }
    public static func buildEither<T: TableRowContent, F: TableRowContent>(first: T) -> _ConditionalContent<T, F>
    where Value == T.TableRowValue, T.TableRowValue == F.TableRowValue {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<T: TableRowContent, F: TableRowContent>(second: F) -> _ConditionalContent<T, F>
    where Value == T.TableRowValue, T.TableRowValue == F.TableRowValue {
        _ConditionalContent(branch: .second(second))
    }
}

extension Table {
    public init<Data>(
        _ data: Data, columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Columns.TableRowValue == Data.Element
    {
        self.init(Array(data), nil, nil, columns()._columns)
    }
    public init<Data, Sort>(
        _ data: Data, sortOrder: Binding<[Sort]>, columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Sort: SortComparator,
        Columns.TableRowValue == Data.Element, Data.Element == Sort.Compared
    {
        self.init(Array(data), nil, Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<Data>(
        _ data: Data, selection: Binding<Value.ID?>, columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Columns.TableRowValue == Data.Element
    {
        self.init(Array(data), List<Value.ID, EmptyView>.one(selection), nil, columns()._columns)
    }
    public init<Data, Sort>(
        _ data: Data, selection: Binding<Value.ID?>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Sort: SortComparator,
        Columns.TableRowValue == Data.Element, Data.Element == Sort.Compared
    {
        self.init(
            Array(data), List<Value.ID, EmptyView>.one(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
    public init<Data>(
        _ data: Data, selection: Binding<Set<Value.ID>>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where
        Rows == TableForEachContent<Data>, Data: RandomAccessCollection, Columns.TableRowValue == Data.Element
    {
        self.init(Array(data), List<Value.ID, EmptyView>.several(selection), nil, columns()._columns)
    }
    public init<Data, Sort>(
        _ data: Data, selection: Binding<Set<Value.ID>>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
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
}
