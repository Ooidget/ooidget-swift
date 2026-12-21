// swift-format-ignore-file: ReturnVoidInsteadOfEmptyTuple

import Combine
import Foundation
import Observation

/// Where a reorder moves its items.
public struct ReorderDifference<ItemID, CollectionID> {
    public struct Destination {
        public enum Position {
            case before(ItemID)
            case after(ItemID)
            case end
        }
        public var position: Position
        public var collectionID: CollectionID
        public init(position: Position, collectionID: CollectionID) {
            self.position = position
            self.collectionID = collectionID
        }
        public init(position: Position) where CollectionID == ReorderableSingleCollectionIdentifier {
            self.position = position
            collectionID = ReorderableSingleCollectionIdentifier()
        }
    }
    public var sources: [ItemID]
    public var destination: Destination
    public init(sources: [ItemID], destination: Destination) {
        self.sources = sources
        self.destination = destination
    }
}
extension ReorderDifference.Destination.Position: Equatable where ItemID: Equatable {
    public static func == (
        a: ReorderDifference<ItemID, CollectionID>.Destination.Position,
        b: ReorderDifference<ItemID, CollectionID>.Destination.Position
    ) -> Bool {
        switch (a, b) {
        case (.before(let x), .before(let y)): return x == y
        case (.after(let x), .after(let y)): return x == y
        case (.end, .end): return true
        default: return false
        }
    }
}
extension ReorderDifference.Destination.Position: Hashable where ItemID: Hashable {
    public func hash(into hasher: inout Hasher) {
        switch self {
        case .before(let id):
            hasher.combine(0 as UInt8)
            hasher.combine(id)
        case .after(let id):
            hasher.combine(1 as UInt8)
            hasher.combine(id)
        case .end:
            hasher.combine(2 as UInt8)
        }
    }
}
extension ReorderDifference.Destination.Position: Sendable where ItemID: Sendable {}
extension ReorderDifference.Destination: Equatable where ItemID: Equatable, CollectionID: Equatable {
    public static func == (
        a: ReorderDifference<ItemID, CollectionID>.Destination, b: ReorderDifference<ItemID, CollectionID>.Destination
    ) -> Bool {
        a.position == b.position && a.collectionID == b.collectionID
    }
}
extension ReorderDifference.Destination: Hashable where ItemID: Hashable, CollectionID: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(position)
        hasher.combine(collectionID)
    }
}
extension ReorderDifference.Destination: Sendable where ItemID: Sendable, CollectionID: Sendable {}
extension ReorderDifference: Equatable where ItemID: Equatable, CollectionID: Equatable {
    public static func == (a: ReorderDifference<ItemID, CollectionID>, b: ReorderDifference<ItemID, CollectionID>)
        -> Bool
    {
        a.sources == b.sources && a.destination == b.destination
    }
}
extension ReorderDifference: Hashable where ItemID: Hashable, CollectionID: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(sources)
        hasher.combine(destination)
    }
}
extension ReorderDifference: Sendable where ItemID: Sendable, CollectionID: Sendable {}

/// The collection a reorder happens in when it is the only one.
public struct ReorderableSingleCollectionIdentifier: Equatable, Hashable, Sendable {
    public init() {}
}

/// How a preview is laid out.
public struct PreviewLayout: Sendable {
    public static var device: PreviewLayout { .init() }
    public static var sizeThatFits: PreviewLayout { .init() }
    public static func fixed(width: CGFloat, height: CGFloat) -> PreviewLayout { .init() }
    public init() {}
}

/// Where an asynchronous task runs.
public struct TaskExecutor: Sendable {
    public init() {}
}

extension View {
    public func anchorPreference<T: PreferenceKey, U>(
        key: T.Type = T.self, value: Anchor<U>.Source, transform: @escaping (Anchor<U>) -> T.Value
    ) -> some View { self }
    public func containerValue<T>(_ keyPath: WritableKeyPath<ContainerValues, T>, _ value: T) -> some View { self }
    public func environmentObject<T: ObservableObject>(_ object: T) -> some View { self }
    public func environment<T: AnyObject & Observable>(_ object: T?) -> some View { self }
    public func flipsForRightToLeftLayoutDirection(_ enabled: Bool) -> some View { self }
    public func frame() -> some View { self }
    public func onInteractiveResizeChange(_ action: @escaping (Bool) -> Void) -> some View { self }
    public func onPreferenceChange<T: PreferenceKey>(
        _ key: T.Type = T.self, perform action: @escaping (T.Value) -> Void
    ) -> some View where T.Value: Equatable { self }
    public func preference<T: PreferenceKey>(key: T.Type = T.self, value: T.Value) -> some View { self }
    public func previewInterfaceOrientation(_ orientation: InterfaceOrientation) -> some View { self }
    public func previewLayout(_ layout: PreviewLayout) -> some View { self }
    public func previewDevice(_ value: PreviewDevice?) -> some View { self }
    public func previewDisplayName(_ value: String?) -> some View { self }
    public func defaultAppStorage(_ store: UserDefaults) -> some View { self }
    public func renameAction(_ binding: FocusState<Bool>.Binding) -> some View { self }
    public func renameAction(_ action: @escaping () -> Void) -> some View { self }
    public func reorderContainer<T: Identifiable, U: Hashable>(
        for type: T.Type, in collectionID: U.Type, isEnabled: Bool = true,
        move: @escaping (ReorderDifference<T.ID, U>) -> ()
    ) -> some View { self }
    public func reorderContainer<T: Identifiable>(
        for type: T.Type, isEnabled: Bool = true,
        move: @escaping (ReorderDifference<T.ID, ReorderableSingleCollectionIdentifier>) -> ()
    ) -> some View { self }
    public func reorderContainer<T, U: Hashable, V: Hashable>(
        for type: T.Type, itemID: KeyPath<T, U>, in collectionID: V.Type, isEnabled: Bool = true,
        move: @escaping (ReorderDifference<U, V>) -> ()
    ) -> some View { self }
    public func reorderContainer<T, U: Hashable>(
        for type: T.Type, itemID: KeyPath<T, U>, isEnabled: Bool = true,
        move: @escaping (ReorderDifference<U, ReorderableSingleCollectionIdentifier>) -> ()
    ) -> some View { self }
    public func splitArrangementFixedLayoutSize(horizontal: Bool = true, vertical: Bool = true) -> some View { self }
    public func splitArrangementLayoutRatio(_ ratio: CGFloat?) -> some View { self }
    public func splitArrangementLayoutRatio(
        minHorizontal: CGFloat? = nil, idealHorizontal: CGFloat? = nil, maxHorizontal: CGFloat? = nil,
        minVertical: CGFloat? = nil, idealVertical: CGFloat? = nil, maxVertical: CGFloat? = nil
    ) -> some View { self }
    public func splitArrangementLayoutSize(
        minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil,
        minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil
    ) -> some View { self }
    public func tag<T: Hashable>(_ tag: T, includeOptional: Bool = true) -> some View { self }
    @_disfavoredOverload public func task(
        name: String? = nil, executorPreference: TaskExecutor, priority: TaskPriority = .userInitiated,
        file: String = #fileID, line: Int = #line, action: sending @escaping () async -> Void
    ) -> some View { self }
    @_disfavoredOverload public func task(
        name: String? = nil, priority: TaskPriority = .userInitiated, file: String = #fileID, line: Int = #line,
        _ action: sending @escaping () async -> Void
    ) -> some View { self }
}

extension Binding {
    public init(_ base: Binding<Value?>) {
        self.init(get: { base.wrappedValue! }, set: { base.wrappedValue = $0 })
    }
    public init<T: Hashable>(_ base: Binding<T>) where Value == AnyHashable {
        self.init(
            get: { AnyHashable(base.wrappedValue) }, set: { if let value = $0.base as? T { base.wrappedValue = value } }
        )
    }
    public init<T>(_ base: Binding<T>) where Value == T? {
        self.init(get: { base.wrappedValue }, set: { if let value = $0 { base.wrappedValue = value } })
    }
    public var transaction: Transaction {
        get { Transaction() }
        set {}
    }
    public func transaction(_ transaction: Transaction) -> Binding<Value> { self }
    public func animation(_ animation: Animation? = nil) -> Binding<Value> { self }
}
extension Binding where Value: Identifiable {
    public var id: Value.ID { wrappedValue.id }
}

extension Binding: @MainActor Identifiable where Value: Identifiable {
    public typealias ID = Value.ID
}
extension Binding: @MainActor Sequence where Value: MutableCollection {
    public typealias Element = Binding<Value.Element>
    public typealias Iterator = IndexingIterator<Binding<Value>>
    public typealias SubSequence = Slice<Binding<Value>>
}
extension Binding: @MainActor Collection where Value: MutableCollection {
    public typealias Index = Value.Index
    public typealias Indices = Value.Indices
    public var startIndex: Binding<Value>.Index { wrappedValue.startIndex }
    public var endIndex: Binding<Value>.Index { wrappedValue.endIndex }
    public var indices: Value.Indices { wrappedValue.indices }
    public func index(after i: Binding<Value>.Index) -> Binding<Value>.Index {
        wrappedValue.index(after: i)
    }
    public func formIndex(after i: inout Binding<Value>.Index) { wrappedValue.formIndex(after: &i) }
    public subscript(position: Binding<Value>.Index) -> Binding<Value>.Element {
        let read = self.read
        let write = self.write
        return Binding<Value.Element>(
            get: { read()[position] },
            set: { newValue in
                var whole = read()
                whole[position] = newValue
                write(whole)
            })
    }
}
extension Binding: @MainActor BidirectionalCollection
where Value: MutableCollection, Value: BidirectionalCollection {
    public func index(before i: Binding<Value>.Index) -> Binding<Value>.Index {
        wrappedValue.index(before: i)
    }
    public func formIndex(before i: inout Binding<Value>.Index) { wrappedValue.formIndex(before: &i) }
}
extension Binding: @MainActor RandomAccessCollection
where Value: MutableCollection, Value: RandomAccessCollection {}
