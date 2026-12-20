import Foundation
import OoidgetAppKit

extension String.StandardComparator {
    public static var localizedStandard: String.StandardComparator { .lexical }
}

extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    public init<V, C: SortComparator>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V>, comparator: C,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init<V, C: SortComparator>(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, V>, comparator: C,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init<S: StringProtocol, V, C: SortComparator>(
        _ title: S, value: KeyPath<RowValue, V>, comparator: C,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    public init<V, C: SortComparator>(
        _ text: Text, value: KeyPath<RowValue, V>, comparator: C,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
}
extension TableColumn where RowValue: NSObject, Sort == SortDescriptor<RowValue>, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: comparator))
    }
}
extension TableColumn where RowValue: NSObject, Sort == SortDescriptor<RowValue>, Content == Text, Label == Text {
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
