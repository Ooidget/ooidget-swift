import Foundation
import OoidgetAppKit

extension TableColumn where Label == Text {
    public func width() -> TableColumn { self }
}
extension TableColumn where Sort == Never, Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: @escaping (RowValue) -> Content) {
        column = _TableColumn(title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) })
    }
    public init(_ title: Text, @ViewBuilder content: @escaping (RowValue) -> Content) {
        column = _TableColumn(title: AnyView(title), cell: { AnyView(content($0)) })
    }
}
extension TableColumn where Sort: SortComparator, RowValue == Sort.Compared, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, sortUsing comparator: Sort,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) })
    }
    public init(
        _ title: Text, sortUsing comparator: Sort, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(title), cell: { AnyView(content($0)) })
    }
    public init<S: StringProtocol>(
        _ title: S, sortUsing comparator: Sort, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(title: AnyView(Text(title)), cell: { AnyView(content($0)) })
    }
}
extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    public init<V: Comparable>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V> & Sendable,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) }, comparator: KeyPathComparator(value))
    }
    public init<V: Comparable>(
        _ title: Text, value: KeyPath<RowValue, V> & Sendable,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(title), cell: { AnyView(content($0)) }, comparator: KeyPathComparator(value))
    }
}
extension TableColumn where Sort == KeyPathComparator<RowValue>, Content == Text, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String> & Sendable,
        comparator: String.StandardComparator = .localizedStandard
    ) {
        self.init(titleKey, value: value) { Text($0[keyPath: value]) }
    }
    public init(
        _ title: Text, value: KeyPath<RowValue, String> & Sendable,
        comparator: String.StandardComparator = .localizedStandard
    ) {
        self.init(title, value: value) { Text($0[keyPath: value]) }
    }
}

extension TableColumnContent {
    public func alignment(_ alignment: TableColumnAlignment) -> some TableColumnContent {
        self
    }
    public func customizationID(_ id: String) -> some TableColumnContent { self }
    public func defaultVisibility(_ visibility: Visibility) -> some TableColumnContent { self }
    public func disabledCustomizationBehavior(_ behavior: TableColumnCustomizationBehavior) -> some TableColumnContent {
        self
    }
}

/// Repeating columns for each element of a collection.
public struct TableColumnForEach<Data: RandomAccessCollection, ID: Hashable, Content: TableColumnContent>:
    TableColumnContent
{
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableColumnSortComparator = Content.TableColumnSortComparator
    public typealias TableColumnBody = Never
    public var data: Data
    public var content: (Data.Element) -> Content
    public var _columns: [_TableColumn<Content.TableRowValue>] {
        data.flatMap { content($0)._columns }
    }
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
    }
}
extension TableColumnForEach where Data.Element: Identifiable, ID == Data.Element.ID {
    public init(_ data: Data, content: @escaping (Data.Element) -> Content) {
        self.init(data, id: \.id, content: content)
    }
}
extension TableColumnForEach where Data == Range<Int>, ID == Int {
    public init(_ range: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) {
        self.init(range, id: \.self, content: content)
    }
}

/// A table's user customization of its columns.
public struct TableColumnCustomization<RowValue: Identifiable>: Codable, Equatable {
    var visibility: [String: Visibility] = [:]
    public init() {}
    public subscript(visibility id: String) -> Visibility {
        get { visibility[id] ?? .automatic }
        set { visibility[id] = newValue }
    }
    public mutating func resetOrder() {}
    public init(from decoder: Decoder) throws {}
    public func encode(to encoder: Encoder) throws {}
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
    associatedtype TableRowValue: Identifiable
    associatedtype TableRowBody: TableRowContent = Never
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
    public func selectionDisabled(_ disabled: Bool = true) -> some TableRowContent { self }
    public func onHover(perform action: @escaping (Bool) -> Void) -> some TableRowContent { self }
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> some TableRowContent { self }
    public func contextMenu<M: View, P: View>(
        @ViewBuilder menuItems: () -> M, @ViewBuilder preview: () -> P
    ) -> some TableRowContent { self }
    public func itemProvider(_ provider: (() -> NSItemProvider?)?) -> some TableRowContent { self }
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
    public init<D: RandomAccessCollection, C: TableColumnContent>(
        _ data: D, columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> C
    ) where D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Never {
        self.init(Array(data), nil, nil, columns()._columns)
    }
    public init<D: RandomAccessCollection, Sort: SortComparator, C: TableColumnContent>(
        _ data: D, sortOrder: Binding<[Sort]>, columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> C
    )
    where
        D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        Sort.Compared == Value
    {
        self.init(Array(data), nil, Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<D: RandomAccessCollection, C: TableColumnContent>(
        _ data: D, selection: Binding<Value.ID?>, columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> C
    ) where D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Never {
        self.init(Array(data), List<Value.ID, EmptyView>.one(selection), nil, columns()._columns)
    }
    public init<D: RandomAccessCollection, Sort: SortComparator, C: TableColumnContent>(
        _ data: D, selection: Binding<Value.ID?>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> C
    )
    where
        D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        Sort.Compared == Value
    {
        self.init(
            Array(data), List<Value.ID, EmptyView>.one(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
    public init<D: RandomAccessCollection, C: TableColumnContent>(
        _ data: D, selection: Binding<Set<Value.ID>>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> C
    ) where D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Never {
        self.init(Array(data), List<Value.ID, EmptyView>.several(selection), nil, columns()._columns)
    }
    public init<D: RandomAccessCollection, Sort: SortComparator, C: TableColumnContent>(
        _ data: D, selection: Binding<Set<Value.ID>>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> C
    )
    where
        D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        Sort.Compared == Value
    {
        self.init(
            Array(data), List<Value.ID, EmptyView>.several(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
}
