import Foundation
import OoidgetAppKit

extension Table {
    public init<C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type,
        @TableColumnBuilder<Value, Never> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    ) where C.TableRowValue == Value, C.TableColumnSortComparator == Never, R.TableRowValue == Value {
        self.init(rows()._allRowValues, nil, nil, columns()._columns)
    }
    public init<C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, selection: Binding<Value.ID?>,
        @TableColumnBuilder<Value, Never> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    ) where C.TableRowValue == Value, C.TableColumnSortComparator == Never, R.TableRowValue == Value {
        self.init(rows()._allRowValues, List<Value.ID, EmptyView>.one(selection), nil, columns()._columns)
    }
    public init<C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, selection: Binding<Set<Value.ID>>,
        @TableColumnBuilder<Value, Never> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    ) where C.TableRowValue == Value, C.TableColumnSortComparator == Never, R.TableRowValue == Value {
        self.init(rows()._allRowValues, List<Value.ID, EmptyView>.several(selection), nil, columns()._columns)
    }
    public init<C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    ) where C.TableRowValue == Value, C.TableColumnSortComparator == Never, R.TableRowValue == Value {
        self.init(rows()._allRowValues, nil, nil, columns()._columns)
    }
    public init<C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, selection: Binding<Value.ID?>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    ) where C.TableRowValue == Value, C.TableColumnSortComparator == Never, R.TableRowValue == Value {
        self.init(rows()._allRowValues, List<Value.ID, EmptyView>.one(selection), nil, columns()._columns)
    }
    public init<C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, selection: Binding<Set<Value.ID>>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Never> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    ) where C.TableRowValue == Value, C.TableColumnSortComparator == Never, R.TableRowValue == Value {
        self.init(rows()._allRowValues, List<Value.ID, EmptyView>.several(selection), nil, columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(rows()._allRowValues, nil, Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(rows()._allRowValues, nil, Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type = Value.self, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(rows()._allRowValues, nil, Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        selection: Binding<Value.ID?>, sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(
            rows()._allRowValues, List<Value.ID, EmptyView>.one(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        selection: Binding<Set<Value.ID>>, sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(
            rows()._allRowValues, List<Value.ID, EmptyView>.several(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, selection: Binding<Value.ID?>, sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(
            rows()._allRowValues, List<Value.ID, EmptyView>.one(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type, selection: Binding<Set<Value.ID>>, sortOrder: Binding<[Sort]>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(
            rows()._allRowValues, List<Value.ID, EmptyView>.several(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type = Value.self, selection: Binding<Value.ID?>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(
            rows()._allRowValues, List<Value.ID, EmptyView>.one(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
    public init<Sort: SortComparator, C: TableColumnContent, R: TableRowContent>(
        of valueType: Value.Type = Value.self, selection: Binding<Set<Value.ID>>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>,
        @TableColumnBuilder<Value, Sort> columns: () -> C,
        @TableRowBuilder<Value> rows: () -> R
    )
    where
        Sort.Compared == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        R.TableRowValue == Value
    {
        self.init(
            rows()._allRowValues, List<Value.ID, EmptyView>.several(selection), Self.keyPathSortOrder(sortOrder),
            columns()._columns)
    }
}

extension Table {
    public init<D: RandomAccessCollection, C: TableColumnContent>(
        _ data: D, children: KeyPath<D.Element, D?>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> C
    ) where D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Never {
        self.init(Self.flatTree(data, children: children), nil, nil, columns()._columns)
    }
    public init<D: RandomAccessCollection, C: TableColumnContent>(
        _ data: D, children: KeyPath<D.Element, D?>, selection: Binding<Value.ID?>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> C
    ) where D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Never {
        self.init(
            Self.flatTree(data, children: children), List<Value.ID, EmptyView>.one(selection), nil, columns()._columns)
    }
    public init<D: RandomAccessCollection, C: TableColumnContent>(
        _ data: D, children: KeyPath<D.Element, D?>, selection: Binding<Set<Value.ID>>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> C
    ) where D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Never {
        self.init(
            Self.flatTree(data, children: children), List<Value.ID, EmptyView>.several(selection), nil,
            columns()._columns)
    }
    public init<D: RandomAccessCollection, Sort: SortComparator, C: TableColumnContent>(
        _ data: D, children: KeyPath<D.Element, D?>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> C
    )
    where
        D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        Sort.Compared == Value
    {
        self.init(
            Self.flatTree(data, children: children), nil, Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<D: RandomAccessCollection, Sort: SortComparator, C: TableColumnContent>(
        _ data: D, children: KeyPath<D.Element, D?>, selection: Binding<Value.ID?>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> C
    )
    where
        D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        Sort.Compared == Value
    {
        self.init(
            Self.flatTree(data, children: children), List<Value.ID, EmptyView>.one(selection),
            Self.keyPathSortOrder(sortOrder), columns()._columns)
    }
    public init<D: RandomAccessCollection, Sort: SortComparator, C: TableColumnContent>(
        _ data: D, children: KeyPath<D.Element, D?>, selection: Binding<Set<Value.ID>>, sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> C
    )
    where
        D.Element == Value, C.TableRowValue == Value, C.TableColumnSortComparator == Sort,
        Sort.Compared == Value
    {
        self.init(
            Self.flatTree(data, children: children), List<Value.ID, EmptyView>.several(selection),
            Self.keyPathSortOrder(sortOrder), columns()._columns)
    }

    static func flatTree<D: RandomAccessCollection>(
        _ data: D, children: KeyPath<D.Element, D?>
    ) -> [D.Element] {
        var all: [D.Element] = []
        func visit(_ element: D.Element) {
            all.append(element)
            if let nested = element[keyPath: children] {
                for child in nested { visit(child) }
            }
        }
        for element in data { visit(element) }
        return all
    }
}
