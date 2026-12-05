/// A property wrapper of a view that is tied to the host's storage before the view's body is read.
@MainActor protocol DynamicProperty {
    func link(_ context: Context, name: String)
}

/// State that outlives the view values: one per `@State` property per view identity.
@MainActor final class Storage<Value> {
    var value: Value { didSet { changed() } }
    private let changed: () -> Void
    init(_ value: Value, changed: @escaping () -> Void) {
        self.value = value
        self.changed = changed
    }
}

@propertyWrapper @MainActor public struct State<Value>: DynamicProperty {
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

@propertyWrapper @dynamicMemberLookup @MainActor public struct Binding<Value> {
    private let read: () -> Value
    private let write: (Value) -> Void

    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        read = get
        write = set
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

public struct DismissAction {
    let action: @MainActor () -> Void
    @MainActor public func callAsFunction() { action() }
}

/// What views hand down to the views inside them.
public struct EnvironmentValues {
    public internal(set) var dismiss = DismissAction(action: {})
    public var font: Font?
    public var lineLimit: Int?
    public var truncationMode = Text.TruncationMode.tail
    public var controlSize = ControlSize.regular
    var foreground: AnyShapeStyle?
    var buttonStyle = ButtonKind.bordered
    var toggleStyle = ToggleKind.checkbox
    var iconOnlyLabels = false
    var plainTextFields = false
    var labelsHidden = false
    var alternatingRows = false
    var stackAxis: Axis?
}

@propertyWrapper @MainActor public struct Environment<Value>: DynamicProperty {
    @MainActor final class Slot {
        var values = EnvironmentValues()
    }
    private let path: KeyPath<EnvironmentValues, Value>
    private let slot = Slot()

    public init(_ path: KeyPath<EnvironmentValues, Value>) { self.path = path }
    public var wrappedValue: Value { slot.values[keyPath: path] }
    func link(_ context: Context, name: String) { slot.values = context.environment }
}
