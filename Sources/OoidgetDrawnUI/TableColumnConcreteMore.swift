import Foundation
import OoidgetAppKit

private struct _FallbackSortComparator<Value>: SortComparator {
    typealias Compared = Value
    var order: SortOrder = .forward
    func compare(_ lhs: Value, _ rhs: Value) -> ComparisonResult { .orderedSame }
}

extension TableColumn where RowValue: NSObject, Sort == SortDescriptor<RowValue>, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Bool>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool>()))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Bool>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool>()))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Bool>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool>()))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Bool>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool>()))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Bool?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool?>()))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Bool?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool?>()))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Bool?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool?>()))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Bool?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value), comparator: _FallbackSortComparator<Bool?>()))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Date>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Date>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Date>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Date>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Date?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Date?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Date?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Date?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Double>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Double>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Double>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Double>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Double?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Double?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Double?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Double?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Float>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Float>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Float>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Float>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Float?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Float?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Float?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Float?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Int64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Int64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, Int64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UInt64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UInt64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UInt64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UUID>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UUID>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UUID>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UUID>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, UUID?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleKey)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UUID?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(titleResource)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, UUID?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(Text(title)), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
    public init(
        _ text: Text, value: KeyPath<RowValue, UUID?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        column = _TableColumn(
            title: AnyView(text), cell: { AnyView(content($0)) },
            comparator: KeyPathComparator(_sendableKeyPath(value)))
    }
}
