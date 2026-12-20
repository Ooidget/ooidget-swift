public import Observation

/// A property wrapper of a view.
@MainActor public protocol DynamicProperty {
    mutating func update()
}
extension DynamicProperty {
    public mutating func update() {}
}

/// A property wrapper of this module's, which the host ties to its storage before the view's body is read.
@MainActor protocol _LinkedDynamicProperty: DynamicProperty {
    func link(_ context: Context, name: String)
}

/// State that outlives the view values: one per `@State` property per view identity.
@MainActor final class Storage<Value> {
    var value: Value { didSet { if !Self.same(oldValue, value) { changed() } } }
    private let changed: () -> Void
    init(_ value: Value, changed: @escaping () -> Void) {
        self.value = value
        self.changed = changed
    }

    /// A value written over its equal changes nothing: a view that writes the same state each time it is brought up to
    /// date comes to rest. (A reference written again may have changed within.)
    private static func same(_ old: Value, _ new: Value) -> Bool {
        guard !(Value.self is AnyClass), let old = old as? any Equatable else { return false }
        return old.isEqual(new)
    }
}

extension Equatable {
    fileprivate func isEqual(_ other: Any) -> Bool { other as? Self == self }
}

@propertyWrapper @MainActor public struct State<Value>: _LinkedDynamicProperty {
    /// Shared by the copies of one view value, so that linking a copy (a mirror's) links them all.
    @MainActor final class Slot {
        var local: Value
        var storage: Storage<Value>?
        init(_ value: Value) { local = value }
        var value: Value {
            get { storage?.value ?? local }
            set { if let storage { storage.value = newValue } else { local = newValue } }
        }
    }
    private let slot: Slot

    public init(wrappedValue: Value) { slot = Slot(wrappedValue) }
    public init(initialValue: Value) { slot = Slot(initialValue) }

    public var wrappedValue: Value {
        get { slot.value }
        nonmutating set { slot.value = newValue }
    }
    public var projectedValue: Binding<Value> {
        let slot = slot
        return Binding(get: { slot.value }, set: { slot.value = $0 })
    }

    func link(_ context: Context, name: String) {
        slot.storage = context.graph.storage(context.path + "." + name, initial: slot.local)
    }
}

extension State where Value: ExpressibleByNilLiteral {
    public init() { self.init(wrappedValue: nil) }
}

@propertyWrapper @dynamicMemberLookup @MainActor public struct Binding<Value>: DynamicProperty {
    let read: () -> Value
    let write: (Value) -> Void

    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        read = get
        write = set
    }
    public init(get: @escaping () -> Value, set: @escaping (Value, Transaction) -> Void) {
        read = get
        write = { value in set(value, Transaction()) }
    }
    public init(projectedValue: Binding<Value>) { self = projectedValue }
    public static func constant(_ value: Value) -> Binding<Value> { Binding(get: { value }, set: { _ in }) }

    public var wrappedValue: Value {
        get { read() }
        nonmutating set { write(newValue) }
    }
    public var projectedValue: Binding<Value> { self }

    public subscript<Member>(dynamicMember path: WritableKeyPath<Value, Member>) -> Binding<Member> {
        let read = read
        let write = write
        return Binding<Member>(
            get: { read()[keyPath: path] },
            set: {
                var whole = read()
                whole[keyPath: path] = $0
                write(whole)
            })
    }
}

/// Bindings to the properties of an `@Observable` object.
@propertyWrapper @dynamicMemberLookup @MainActor public struct Bindable<Value> {
    public var wrappedValue: Value
    public var projectedValue: Bindable<Value> { self }
    @available(*, unavailable, message: "The wrapped value must be an object that conforms to Observable")
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    @available(*, unavailable, message: "The wrapped value must be an object that conforms to Observable")
    public init(projectedValue: Bindable<Value>) { self.wrappedValue = projectedValue.wrappedValue }
}
extension Bindable where Value: AnyObject {
    public subscript<Member>(dynamicMember path: ReferenceWritableKeyPath<Value, Member>) -> Binding<Member> {
        let object = wrappedValue
        return Binding(get: { object[keyPath: path] }, set: { object[keyPath: path] = $0 })
    }
}
extension Bindable where Value: AnyObject, Value: Observable {
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(_ wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(projectedValue: Bindable<Value>) { self.wrappedValue = projectedValue.wrappedValue }
}

extension Bindable: @MainActor Identifiable where Value: Identifiable {
    public typealias ID = Value.ID
    public var id: Value.ID { wrappedValue.id }
}
