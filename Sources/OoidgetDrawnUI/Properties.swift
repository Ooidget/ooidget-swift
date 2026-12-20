public import Foundation

// MARK: Stored in the defaults

/// What a user default can hold, and how a value is read from one and written to it.
public protocol _AppStorageValue {
    static func _read(_ store: UserDefaults, _ key: String) -> Self?
    func _write(_ store: UserDefaults, _ key: String)
}

extension Bool: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Bool? {
        store.object(forKey: key) == nil ? nil : store.bool(forKey: key)
    }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(self, forKey: key) }
}
extension Int: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Int? {
        store.object(forKey: key) == nil ? nil : store.integer(forKey: key)
    }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(self, forKey: key) }
}
extension Double: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Double? {
        store.object(forKey: key) == nil ? nil : store.double(forKey: key)
    }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(self, forKey: key) }
}
extension String: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> String? { store.string(forKey: key) }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(self, forKey: key) }
}
extension URL: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> URL? { store.url(forKey: key) }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(self, forKey: key) }
}
extension Data: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Data? { store.data(forKey: key) }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(self, forKey: key) }
}
extension Date: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Date? { store.object(forKey: key) as? Date }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(self, forKey: key) }
}
extension Optional: _AppStorageValue where Wrapped: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Wrapped?? {
        Wrapped._read(store, key).map { .some($0) }
    }
    public func _write(_ store: UserDefaults, _ key: String) {
        if let self { self._write(store, key) } else { store.removeObject(forKey: key) }
    }
}

/// A value kept in the user defaults under a key: read on each use, so that a change made elsewhere shows, and written as
/// it is set. A view that sets it is drawn again.
@propertyWrapper @MainActor public struct AppStorage<Value>: DynamicProperty {
    @MainActor final class Slot {
        var storage: Storage<Int>?
        let read: () -> Value
        let write: (Value) -> Void
        init(read: @escaping () -> Value, write: @escaping (Value) -> Void) {
            self.read = read
            self.write = write
        }
    }
    private let slot: Slot

    fileprivate init(
        _ key: String, _ store: UserDefaults?, _ fallback: Value, read: @escaping (UserDefaults, String) -> Value?,
        write: @escaping (Value, UserDefaults, String) -> Void
    ) {
        let defaults = store ?? .standard
        slot = Slot(read: { read(defaults, key) ?? fallback }, write: { write($0, defaults, key) })
    }

    public var wrappedValue: Value {
        get { slot.read() }
        nonmutating set {
            slot.write(newValue)
            // (what is drawn from it is drawn again)
            if let storage = slot.storage { storage.value += 1 }
        }
    }

    public var projectedValue: Binding<Value> {
        let slot = slot
        return Binding(
            get: { slot.read() },
            set: {
                slot.write($0)
                if let storage = slot.storage { storage.value += 1 }
            })
    }

    func link(_ context: Context, name: String) {
        slot.storage = context.graph.storage(context.path + "." + name, initial: 0)
    }
}

extension AppStorage where Value: _AppStorageValue {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.init(key, store, wrappedValue, read: { Value._read($0, $1) }, write: { $0._write($1, $2) })
    }
}
extension AppStorage where Value: ExpressibleByNilLiteral & _AppStorageValue {
    public init(_ key: String, store: UserDefaults? = nil) { self.init(wrappedValue: nil, key, store: store) }
}
extension AppStorage where Value: RawRepresentable, Value.RawValue == String {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.init(
            key, store, wrappedValue,
            read: { defaults, key in defaults.string(forKey: key).flatMap(Value.init(rawValue:)) },
            write: { $1.set($0.rawValue, forKey: $2) })
    }
}
extension AppStorage where Value: RawRepresentable, Value.RawValue == Int {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.init(
            key, store, wrappedValue,
            read: { defaults, key in
                defaults.object(forKey: key) == nil ? nil : Value(rawValue: defaults.integer(forKey: key))
            },
            write: { $1.set($0.rawValue, forKey: $2) })
    }
}

/// A value kept per window, restored with it: here the defaults under a key of its own (there is one window's state).
@propertyWrapper @MainActor public struct SceneStorage<Value>: DynamicProperty {
    private var stored: AppStorage<Value>
    init(stored: AppStorage<Value>) { self.stored = stored }
    public var wrappedValue: Value {
        get { stored.wrappedValue }
        nonmutating set { stored.wrappedValue = newValue }
    }
    public var projectedValue: Binding<Value> { stored.projectedValue }
    func link(_ context: Context, name: String) { stored.link(context, name: name) }
}

extension SceneStorage where Value: _AppStorageValue {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value: RawRepresentable, Value.RawValue == String {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value: RawRepresentable, Value.RawValue == Int {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value: ExpressibleByNilLiteral & _AppStorageValue {
    /// Nothing stored yet: nil.
    public init(_ key: String) { self.init(wrappedValue: nil, key) }
}
// MARK: Gesture state and names

/// State a gesture writes while it goes on, and which goes back to what it began as when the gesture ends.
@propertyWrapper @MainActor public struct GestureState<Value>: DynamicProperty {
    private let state: State<Value>
    let initial: Value
    public init(wrappedValue: Value) {
        state = State(wrappedValue: wrappedValue)
        initial = wrappedValue
    }
    public init(initialValue: Value) { self.init(wrappedValue: initialValue) }
    public var wrappedValue: Value { state.wrappedValue }
    public var projectedValue: GestureState<Value> { self }
    func link(_ context: Context, name: String) { state.link(context, name: name) }
    /// A gesture writes it while it goes on (`updating`), and it returns to its start when it ends.
    func _set(_ value: Value) { state.wrappedValue = value }
    func _reset() { state.wrappedValue = initial }
}

/// Names a namespace views are matched within (`matchedGeometryEffect`).
@propertyWrapper @MainActor public struct Namespace: DynamicProperty {
    public struct ID: Hashable, Sendable {
        let value: UUID
    }
    private let state = State(wrappedValue: ID(value: UUID()))
    public init() {}
    public var wrappedValue: ID { state.wrappedValue }
    func link(_ context: Context, name: String) { state.link(context, name: name) }
}

// MARK: Focus

/// Which part has the keyboard focus, as a value of the app's: true or false for one field, or the value of the field in
/// a set (an optional that is nil when none has it).
@propertyWrapper @MainActor public struct FocusState<Value: Hashable>: DynamicProperty {
    @MainActor public struct Binding {
        let get: () -> Value
        let set: (Value) -> Void
        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }
    }
    private let state: State<Value>

    public init() where Value == Bool { state = State(wrappedValue: false) }
    public init<T: Hashable>() where Value == T? { state = State(wrappedValue: nil) }
    public init(wrappedValue: Value) { state = State(wrappedValue: wrappedValue) }

    public var wrappedValue: Value {
        get { state.wrappedValue }
        nonmutating set { state.wrappedValue = newValue }
    }
    public var projectedValue: Binding {
        let state = state
        return Binding(get: { state.wrappedValue }, set: { state.wrappedValue = $0 })
    }
    func link(_ context: Context, name: String) { state.link(context, name: name) }
}

extension View {
    /// The part this is on has the focus when the binding is true (and sets it to true when the person gives it the focus).
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View {
        focusSynced(wants: { condition.wrappedValue }, take: { condition.wrappedValue = $0 })
    }

    /// The part has the focus when the binding holds `value` (and sets it so when the person gives it the focus).
    public func focused<V: Hashable>(_ binding: FocusState<V?>.Binding, equals value: V) -> some View {
        focusSynced(
            wants: { binding.wrappedValue == value },
            take: { binding.wrappedValue = $0 ? value : (binding.wrappedValue == value ? nil : binding.wrappedValue) })
    }

    private func focusSynced(wants: @escaping @MainActor () -> Bool, take: @escaping @MainActor (Bool) -> Void)
        -> some View
    {
        around { node, rect, canvas in
            let before = canvas.regionCount
            node.place(rect, &canvas)
            guard let id = canvas.firstKeyTaker(after: before) else { return }
            let interaction = canvas.interaction
            let has = interaction.focus == id
            let known = interaction.focusReported[id] ?? false
            if has != known {
                // (the person moved the focus: the app is told)
                interaction.focusReported[id] = has
                if wants() != has { take(has) }
            } else if wants() != has {
                // (the app asks for it, or takes it away)
                // (a field starts at its text's end, as one Tab comes to)
                if wants(), interaction.focus != id { interaction.edits[id] = nil }
                interaction.focus = wants() ? id : nil
                interaction.focusReported[id] = wants()
                interaction.changed()
            }
        }
    }
}

// MARK: Focused values (a menu command acts on what has the focus: nothing here shows menus)

public protocol FocusedValueKey {
    associatedtype Value
}

public struct FocusedValues {
    var values: [ObjectIdentifier: Any] = [:]
    public subscript<K: FocusedValueKey>(key: K.Type) -> K.Value? {
        get { values[ObjectIdentifier(key)] as? K.Value }
        set { values[ObjectIdentifier(key)] = newValue }
    }
}

/// A value the focused window publishes, read by its menus.
@propertyWrapper @MainActor public struct FocusedValue<Value>: DynamicProperty {
    private let read: @MainActor (FocusedValues) -> Value?
    public init(_ keyPath: KeyPath<FocusedValues, Value?>) { read = { $0[keyPath: keyPath] } }
    public init<K: FocusedValueKey>(_ key: K.Type) where K.Value == Value { read = { $0[key] } }
    public var wrappedValue: Value? { read(FocusedNow.values) }
    func link(_ context: Context, name: String) {}
}

extension View {
    public func focusedValue<V>(_ keyPath: WritableKeyPath<FocusedValues, V?>, _ value: V) -> some View {
        focusedSceneValue(keyPath, value)
    }
    public func focusedSceneValue<V>(_ keyPath: WritableKeyPath<FocusedValues, V?>, _ value: V) -> some View {
        wrapped { node, context in
            context.pass.focused[keyPath: keyPath] = value
            return node
        }
    }
}
