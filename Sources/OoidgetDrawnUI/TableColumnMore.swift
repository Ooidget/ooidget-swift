import Foundation
import OoidgetAppKit

extension String.StandardComparator {
    public static var localizedStandard: String.StandardComparator { .lexical }
}

extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    public init<V: Comparable, C: SortComparator>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V> & Sendable, comparator: C,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) }, comparator: KeyPathComparator(value))
    }
    public init<V: Comparable, C: SortComparator>(
        _ title: Text, value: KeyPath<RowValue, V> & Sendable, comparator: C,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        column = _TableColumn(
            title: AnyView(title), cell: { AnyView(content($0)) }, comparator: KeyPathComparator(value))
    }
}
extension TableColumn where RowValue: NSObject, Sort == SortDescriptor<RowValue>, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String> & Sendable,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) }, comparator: KeyPathComparator(value))
    }
    public init(
        _ title: Text, value: KeyPath<RowValue, String> & Sendable,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(title), cell: { AnyView(content($0)) }, comparator: KeyPathComparator(value))
    }
}
extension TableColumn where RowValue: NSObject, Sort == SortDescriptor<RowValue>, Content == Text, Label == Text {
    public init(_ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String> & Sendable) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(Text($0[keyPath: value])) },
            comparator: KeyPathComparator(value))
    }
    public init(_ title: Text, value: KeyPath<RowValue, String> & Sendable) {
        column = _TableColumn(
            title: AnyView(title), cell: { AnyView(Text($0[keyPath: value])) },
            comparator: KeyPathComparator(value))
    }
    public init<S: StringProtocol>(_ title: S, value: KeyPath<RowValue, String> & Sendable) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(Text($0[keyPath: value])) },
            comparator: KeyPathComparator(value))
    }
}
