import Combine
import Foundation

@propertyWrapper @MainActor public struct FocusedBinding<Value>: _LinkedDynamicProperty {
    let keyPath: KeyPath<FocusedValues, Binding<Value>?>
    public init(_ keyPath: KeyPath<FocusedValues, Binding<Value>?>) { self.keyPath = keyPath }
    public var wrappedValue: Value? {
        get { FocusedNow.values[keyPath: keyPath]?.wrappedValue }
        nonmutating set {
            if let newValue { FocusedNow.values[keyPath: keyPath]?.wrappedValue = newValue }
        }
    }
    public var projectedValue: Binding<Value?> {
        Binding(
            get: { wrappedValue },
            set: { wrappedValue = $0 })
    }
    func link(_ context: Context, name: String) {}
}

@propertyWrapper @MainActor public struct FocusedObject<ObjectType: ObservableObject>: _LinkedDynamicProperty {
    @MainActor @dynamicMemberLookup public struct Wrapper {
        let root: ObjectType
        public subscript<T>(dynamicMember keyPath: ReferenceWritableKeyPath<ObjectType, T>) -> Binding<T> {
            Binding(
                get: { root[keyPath: keyPath] },
                set: { root[keyPath: keyPath] = $0 })
        }
    }
    var store: ObjectType?
    public init() {}
    public var wrappedValue: ObjectType? { store }
    public var projectedValue: Wrapper? { store.map { Wrapper(root: $0) } }
    func link(_ context: Context, name: String) {}
}
