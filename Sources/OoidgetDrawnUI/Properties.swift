public import Foundation
import Observation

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
    public static func _read(_ store: UserDefaults, _ key: String) -> URL? {
        store.string(forKey: key).flatMap(URL.init(string:)) ?? store.url(forKey: key)
    }
    public func _write(_ store: UserDefaults, _ key: String) { store.set(absoluteString, forKey: key) }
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
@propertyWrapper @MainActor public struct AppStorage<Value>: _LinkedDynamicProperty {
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
    @_disfavoredOverload public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.init(key, store, wrappedValue, read: { Value._read($0, $1) }, write: { $0._write($1, $2) })
    }
}
extension AppStorage where Value: ExpressibleByNilLiteral & _AppStorageValue {
    @_disfavoredOverload public init(_ key: String, store: UserDefaults? = nil) {
        self.init(wrappedValue: nil, key, store: store)
    }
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
extension AppStorage {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Bool {
        self.init(
            key, store, wrappedValue, read: { $0._readBool($1) }, write: { $0._write($1, $2) })
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Int {
        self.init(
            key, store, wrappedValue, read: { $0._readInt($1) }, write: { $0._write($1, $2) })
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Double {
        self.init(
            key, store, wrappedValue, read: { $0._readDouble($1) }, write: { $0._write($1, $2) })
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == String {
        self.init(
            key, store, wrappedValue, read: { $0._readString($1) }, write: { $0._write($1, $2) })
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == URL {
        self.init(
            key, store, wrappedValue, read: { $0._readURL($1) }, write: { $0._write($1, $2) })
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Data {
        self.init(
            key, store, wrappedValue, read: { $0._readData($1) }, write: { $0._write($1, $2) })
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Date {
        self.init(
            key, store, wrappedValue, read: { $0._readDate($1) }, write: { $0._write($1, $2) })
    }
}
extension AppStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String, store: UserDefaults? = nil) where Value == Bool? {
        self.init(key, store, nil, read: { $0._readBool($1) }, write: { $0._write($1, $2) })
    }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Int? {
        self.init(key, store, nil, read: { $0._readInt($1) }, write: { $0._write($1, $2) })
    }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Double? {
        self.init(key, store, nil, read: { $0._readDouble($1) }, write: { $0._write($1, $2) })
    }
    public init(_ key: String, store: UserDefaults? = nil) where Value == String? {
        self.init(key, store, nil, read: { $0._readString($1) }, write: { $0._write($1, $2) })
    }
    public init(_ key: String, store: UserDefaults? = nil) where Value == URL? {
        self.init(key, store, nil, read: { $0._readURL($1) }, write: { $0._write($1, $2) })
    }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Data? {
        self.init(key, store, nil, read: { $0._readData($1) }, write: { $0._write($1, $2) })
    }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Date? {
        self.init(key, store, nil, read: { $0._readDate($1) }, write: { $0._write($1, $2) })
    }
}
extension AppStorage {
    public init<R>(_ key: String, store: UserDefaults? = nil)
    where Value == R?, R: RawRepresentable, R.RawValue == String {
        self.init(
            key, store, nil,
            read: { defaults, key in
                guard let raw = defaults.string(forKey: key) else { return nil }
                return R(rawValue: raw).map { Optional.some($0) }
            },
            write: { value, defaults, key in
                if let value { defaults.set(value.rawValue, forKey: key) } else { defaults.removeObject(forKey: key) }
            })
    }
    public init<R>(_ key: String, store: UserDefaults? = nil)
    where Value == R?, R: RawRepresentable, R.RawValue == Int {
        self.init(
            key, store, nil,
            read: { defaults, key in
                guard defaults.object(forKey: key) != nil else { return nil }
                return R(rawValue: defaults.integer(forKey: key)).map { Optional.some($0) }
            },
            write: { value, defaults, key in
                if let value { defaults.set(value.rawValue, forKey: key) } else { defaults.removeObject(forKey: key) }
            })
    }
    public init<RowValue>(
        wrappedValue: Value = TableColumnCustomization<RowValue>(), _ key: String, store: UserDefaults? = nil
    ) where Value == TableColumnCustomization<RowValue>, RowValue: Identifiable {
        self.init(
            key, store, wrappedValue,
            read: { defaults, key in _readStoredJSON(Value.self, defaults, key) },
            write: { _writeStoredJSON($0, $1, $2) })
    }
    public init(wrappedValue: Value = TabViewCustomization(), _ key: String, store: UserDefaults? = nil)
    where Value == TabViewCustomization {
        self.init(
            key, store, wrappedValue,
            read: { defaults, key in _readStoredJSON(Value.self, defaults, key) },
            write: { _writeStoredJSON($0, $1, $2) })
    }
    public init(wrappedValue: Value = ToolbarLabelStyle.automatic, _ key: String, store: UserDefaults? = nil)
    where Value == ToolbarLabelStyle {
        self.init(
            key, store, wrappedValue,
            read: { defaults, key in
                defaults.object(forKey: key) == nil ? nil : ToolbarLabelStyle(value: defaults.integer(forKey: key))
            },
            write: { value, defaults, key in defaults.set(value.value, forKey: key) })
    }
}

private func _readStoredJSON<T: Decodable>(_ type: T.Type, _ store: UserDefaults, _ key: String) -> T? {
    guard let data = store.data(forKey: key) else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
}

private func _writeStoredJSON<T: Encodable>(_ value: T, _ store: UserDefaults, _ key: String) {
    if let data = try? JSONEncoder().encode(value) { store.set(data, forKey: key) }
}

extension UserDefaults {
    fileprivate func _readBool(_ key: String) -> Bool? { Bool._read(self, key) }
    fileprivate func _readInt(_ key: String) -> Int? { Int._read(self, key) }
    fileprivate func _readDouble(_ key: String) -> Double? { Double._read(self, key) }
    fileprivate func _readString(_ key: String) -> String? { String._read(self, key) }
    fileprivate func _readURL(_ key: String) -> URL? { URL._read(self, key) }
    fileprivate func _readData(_ key: String) -> Data? { Data._read(self, key) }
    fileprivate func _readDate(_ key: String) -> Date? { Date._read(self, key) }
}

/// A value kept per window, restored with it: here the defaults under a key of its own (there is one window's state).
@propertyWrapper @MainActor public struct SceneStorage<Value>: _LinkedDynamicProperty {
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
    @_disfavoredOverload public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
    @_disfavoredOverload public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key, store: store))
    }
}
extension SceneStorage where Value == Bool {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value == Int {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value == Double {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value == String {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value == URL {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value == Data {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value == Date {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
}
extension SceneStorage where Value: RawRepresentable, Value.RawValue == String {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key, store: store))
    }
}
extension SceneStorage where Value: RawRepresentable, Value.RawValue == Int {
    public init(wrappedValue: Value, _ key: String) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key, store: store))
    }
}
extension SceneStorage where Value: ExpressibleByNilLiteral & _AppStorageValue {
    /// Nothing stored yet: nil.
    @_disfavoredOverload public init(_ key: String) { self.init(wrappedValue: nil, key) }
}
extension SceneStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String) where Value == Bool? { self.init(stored: AppStorage("scene." + key)) }
    public init(_ key: String) where Value == Int? { self.init(stored: AppStorage("scene." + key)) }
    public init(_ key: String) where Value == Double? { self.init(stored: AppStorage("scene." + key)) }
    public init(_ key: String) where Value == String? { self.init(stored: AppStorage("scene." + key)) }
    public init(_ key: String) where Value == URL? { self.init(stored: AppStorage("scene." + key)) }
    public init(_ key: String) where Value == Data? { self.init(stored: AppStorage("scene." + key)) }
    public init(_ key: String) where Value == Date? { self.init(stored: AppStorage("scene." + key)) }
}
extension SceneStorage {
    public init<R>(_ key: String) where Value == R?, R: RawRepresentable, R.RawValue == String {
        self.init(stored: AppStorage("scene." + key))
    }
    public init<R>(_ key: String) where Value == R?, R: RawRepresentable, R.RawValue == Int {
        self.init(stored: AppStorage("scene." + key))
    }
    public init<RowValue>(wrappedValue: Value = TableColumnCustomization<RowValue>(), _ key: String)
    where Value == TableColumnCustomization<RowValue>, RowValue: Identifiable {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key))
    }
    public init(wrappedValue: Value = TabViewCustomization(), _ key: String, store: UserDefaults? = nil)
    where Value == TabViewCustomization {
        self.init(stored: AppStorage(wrappedValue: wrappedValue, "scene." + key, store: store))
    }
}
// MARK: Gesture state and names

/// State a gesture writes while it goes on, and which goes back to what it began as when the gesture ends.
@propertyWrapper @MainActor public struct GestureState<Value>: _LinkedDynamicProperty {
    private let state: State<Value>
    let initial: Value
    public init(wrappedValue: Value) {
        state = State(wrappedValue: wrappedValue)
        initial = wrappedValue
    }
    /// What the transaction of a reset is changed by before the value goes back to its start.
    private var resetter: (inout Transaction) -> Void = { _ in }
    public init(initialValue: Value) { self.init(wrappedValue: initialValue) }
    /// `reset` is given the value and the transaction the reset goes by, which it may change.
    public init(wrappedValue: Value, reset: @escaping (Value, inout Transaction) -> Void) {
        state = State(wrappedValue: wrappedValue)
        initial = wrappedValue
        resetter = { reset(wrappedValue, &$0) }
    }
    public init(initialValue: Value, reset: @escaping (Value, inout Transaction) -> Void) {
        self.init(wrappedValue: initialValue, reset: reset)
    }
    public init(wrappedValue: Value, resetTransaction: Transaction) {
        state = State(wrappedValue: wrappedValue)
        initial = wrappedValue
        resetter = { $0 = resetTransaction }
    }
    public init(initialValue: Value, resetTransaction: Transaction) {
        self.init(wrappedValue: initialValue, resetTransaction: resetTransaction)
    }
    public init(reset: @escaping (Value, inout Transaction) -> Void) where Value: ExpressibleByNilLiteral {
        self.init(wrappedValue: nil, reset: reset)
    }
    public init(resetTransaction: Transaction = Transaction()) where Value: ExpressibleByNilLiteral {
        self.init(wrappedValue: nil, resetTransaction: resetTransaction)
    }
    public var wrappedValue: Value { state.wrappedValue }
    public var projectedValue: GestureState<Value> { self }
    func link(_ context: Context, name: String) { state.link(context, name: name) }
    /// A gesture writes it while it goes on (`updating`), and it returns to its start when it ends.
    func _set(_ value: Value) { state.wrappedValue = value }
    func _reset() {
        var transaction = Transaction()
        resetter(&transaction)
        withTransaction(transaction) { state.wrappedValue = initial }
    }
}

/// Names a namespace views are matched within (`matchedGeometryEffect`).
@propertyWrapper @MainActor public struct Namespace: _LinkedDynamicProperty {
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
@propertyWrapper @MainActor public struct FocusState<Value: Hashable>: _LinkedDynamicProperty {
    @MainActor public struct Binding {
        let get: () -> Value
        let set: (Value) -> Void
        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }
        public var projectedValue: Binding { self }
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

private protocol _OptionalFocusValue {
    static var _focusNone: Self { get }
}
extension Optional: _OptionalFocusValue {
    static var _focusNone: Self { nil }
}

extension View {
    /// The part this is on has the focus when the binding is true (and sets it to true when the person gives it the focus).
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View {
        focusSynced(wants: { condition.wrappedValue }, take: { condition.wrappedValue = $0 })
    }

    /// The part has the focus when the binding holds `value` (and sets it so when the person gives it the focus).
    public func focused<V: Hashable>(_ binding: FocusState<V>.Binding, equals value: V) -> some View {
        focusSynced(
            wants: { binding.wrappedValue == value },
            take: { focused in
                if focused {
                    binding.wrappedValue = value
                } else if binding.wrappedValue == value {
                    if let type = V.self as? any _OptionalFocusValue.Type,
                        let none = type._focusNone as? V
                    {
                        binding.wrappedValue = none
                    }
                }
            })
    }

    func focusSynced(wants: @escaping @MainActor () -> Bool, take: @escaping @MainActor (Bool) -> Void)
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

public struct FocusedValues: Equatable {
    public static func == (a: FocusedValues, b: FocusedValues) -> Bool { true }
    var values: [ObjectIdentifier: Any] = [:]
    public subscript<K: FocusedValueKey>(key: K.Type) -> K.Value? {
        get { values[ObjectIdentifier(key)] as? K.Value }
        set { values[ObjectIdentifier(key)] = newValue }
    }
}

/// A value the focused window publishes, read by its menus.
@propertyWrapper @MainActor public struct FocusedValue<Value>: _LinkedDynamicProperty {
    private let read: @MainActor (FocusedValues) -> Value?
    public init(_ keyPath: KeyPath<FocusedValues, Value?>) { read = { $0[keyPath: keyPath] } }
    public init(_ objectType: Value.Type) where Value: AnyObject, Value: Observable { read = { _ in nil } }
    public var wrappedValue: Value? { read(FocusedNow.values) }
    func link(_ context: Context, name: String) {}
}

extension View {
    public func focusedValue<V>(_ keyPath: WritableKeyPath<FocusedValues, V?>, _ value: V) -> some View {
        focusedSceneValue(keyPath, value)
    }
    public func focusedValue<V>(_ keyPath: WritableKeyPath<FocusedValues, V?>, _ value: V?) -> some View {
        wrapped { node, context in
            context.pass.focused[keyPath: keyPath] = value
            return node
        }
    }
    public func focusedSceneValue<V>(_ keyPath: WritableKeyPath<FocusedValues, V?>, _ value: V) -> some View {
        wrapped { node, context in
            context.pass.focused[keyPath: keyPath] = value
            return node
        }
    }
    public func focusedSceneValue<V>(_ keyPath: WritableKeyPath<FocusedValues, V?>, _ value: V?) -> some View {
        wrapped { node, context in
            context.pass.focused[keyPath: keyPath] = value
            return node
        }
    }
}

/// A value views pass up the tree, combined as each view contributes its own.
public protocol PreferenceKey {
    associatedtype Value
    static var defaultValue: Value { get }
    static func reduce(value: inout Value, nextValue: () -> Value)
}
