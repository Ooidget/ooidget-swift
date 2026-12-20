import Foundation

/// How a table column aligns its cells.
public struct TableColumnAlignment: Equatable, Hashable, Sendable {
    enum Kind: Equatable, Hashable {
        case automatic, leading, center, trailing
        case numeric(String?)
    }
    let kind: Kind
    public static var automatic: TableColumnAlignment { .init(kind: .automatic) }
    public static var leading: TableColumnAlignment { .init(kind: .leading) }
    public static var center: TableColumnAlignment { .init(kind: .center) }
    public static var trailing: TableColumnAlignment { .init(kind: .trailing) }
    public static var numeric: TableColumnAlignment { .init(kind: .numeric(nil)) }
    public static func numeric(_ system: Locale.NumberingSystem) -> TableColumnAlignment {
        .init(kind: .numeric(String(describing: system)))
    }
}

/// What a person may customize about table columns.
public struct TableColumnCustomizationBehavior: Equatable, SetAlgebra, ExpressibleByArrayLiteral, Sendable {
    var rawValue: Int
    public typealias Element = TableColumnCustomizationBehavior
    public typealias ArrayLiteralElement = TableColumnCustomizationBehavior.Element
    public static var visibility: TableColumnCustomizationBehavior { .init(rawValue: 1 << 0) }
    public static var resize: TableColumnCustomizationBehavior { .init(rawValue: 1 << 1) }
    public static var reorder: TableColumnCustomizationBehavior { .init(rawValue: 1 << 2) }
    public static var all: TableColumnCustomizationBehavior { [.visibility, .resize, .reorder] }
    public init() { rawValue = 0 }
    init(rawValue: Int) { self.rawValue = rawValue }
    public init(arrayLiteral elements: TableColumnCustomizationBehavior...) {
        rawValue = elements.reduce(0) { $0 | $1.rawValue }
    }
    public init<S: Sequence>(_ sequence: S) where S.Element == TableColumnCustomizationBehavior {
        rawValue = sequence.reduce(0) { $0 | $1.rawValue }
    }
    public func contains(_ member: TableColumnCustomizationBehavior.Element) -> Bool {
        (rawValue & member.rawValue) == member.rawValue
    }
    public func union(_ other: TableColumnCustomizationBehavior) -> TableColumnCustomizationBehavior {
        .init(rawValue: rawValue | other.rawValue)
    }
    public func intersection(_ other: TableColumnCustomizationBehavior) -> TableColumnCustomizationBehavior {
        .init(rawValue: rawValue & other.rawValue)
    }
    public func symmetricDifference(_ other: TableColumnCustomizationBehavior) -> TableColumnCustomizationBehavior {
        .init(rawValue: rawValue ^ other.rawValue)
    }
    public mutating func formUnion(_ other: TableColumnCustomizationBehavior) { rawValue |= other.rawValue }
    public mutating func formIntersection(_ other: TableColumnCustomizationBehavior) { rawValue &= other.rawValue }
    public mutating func formSymmetricDifference(_ other: TableColumnCustomizationBehavior) {
        rawValue ^= other.rawValue
    }
    public mutating func insert(_ newMember: TableColumnCustomizationBehavior.Element)
        -> (inserted: Bool, memberAfterInsert: TableColumnCustomizationBehavior.Element)
    {
        let inserted = !contains(newMember)
        rawValue |= newMember.rawValue
        return (inserted, newMember)
    }
    public mutating func remove(_ member: TableColumnCustomizationBehavior.Element)
        -> TableColumnCustomizationBehavior.Element?
    {
        guard contains(member) else { return nil }
        rawValue &= ~member.rawValue
        return member
    }
    public mutating func update(with newMember: TableColumnCustomizationBehavior.Element)
        -> TableColumnCustomizationBehavior.Element?
    {
        let old = contains(newMember) ? newMember : nil
        rawValue |= newMember.rawValue
        return old
    }
}

/// What may be done to a list's rows.
public struct EditActions<Data>: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var delete: EditActions<Data> { .init(rawValue: 1 << 0) }
    public static var move: EditActions<Data> { .init(rawValue: 1 << 1) }
    public static var all: EditActions<Data> { [.delete, .move] }
}
