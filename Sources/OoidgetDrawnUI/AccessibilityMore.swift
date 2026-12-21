import Foundation
import OoidgetCoreGraphics

/// Namespace for accessibility descriptors.
public enum Accessibility {
    public struct AXChartDescriptor { public init() {} }
    public struct AXCustomContent {
        public enum Importance: Equatable, Hashable, Sendable { case `default`, high }
    }
}

/// A value a view can represent as an accessibility chart.
public protocol AXChartDescriptorRepresentable {
    func makeChartDescriptor() -> Accessibility.AXChartDescriptor
    func updateChartDescriptor(_ descriptor: Accessibility.AXChartDescriptor)
}

/// The technologies accessibility reads a view through.
public struct AccessibilityTechnologies: Equatable, SetAlgebra, ExpressibleByArrayLiteral, Sendable {
    var rawValue: Int
    public typealias Element = AccessibilityTechnologies
    public typealias ArrayLiteralElement = AccessibilityTechnologies
    public static var voiceOver: AccessibilityTechnologies { .init(rawValue: 1 << 0) }
    public static var switchControl: AccessibilityTechnologies { .init(rawValue: 1 << 1) }
    public init() { rawValue = 0 }
    init(rawValue: Int) { self.rawValue = rawValue }
    public init(arrayLiteral elements: AccessibilityTechnologies...) {
        rawValue = elements.reduce(0) { $0 | $1.rawValue }
    }
    public init<S: Sequence>(_ sequence: S) where S.Element == AccessibilityTechnologies {
        rawValue = sequence.reduce(0) { $0 | $1.rawValue }
    }
    public func contains(_ member: AccessibilityTechnologies) -> Bool {
        (rawValue & member.rawValue) == member.rawValue
    }
    public func union(_ other: AccessibilityTechnologies) -> AccessibilityTechnologies {
        .init(rawValue: rawValue | other.rawValue)
    }
    public func intersection(_ other: AccessibilityTechnologies) -> AccessibilityTechnologies {
        .init(rawValue: rawValue & other.rawValue)
    }
    public func symmetricDifference(_ other: AccessibilityTechnologies) -> AccessibilityTechnologies {
        .init(rawValue: rawValue ^ other.rawValue)
    }
    public mutating func formUnion(_ other: AccessibilityTechnologies) { rawValue |= other.rawValue }
    public mutating func formIntersection(_ other: AccessibilityTechnologies) { rawValue &= other.rawValue }
    public mutating func formSymmetricDifference(_ other: AccessibilityTechnologies) { rawValue ^= other.rawValue }
    public mutating func insert(_ newMember: AccessibilityTechnologies)
        -> (inserted: Bool, memberAfterInsert: AccessibilityTechnologies)
    {
        let inserted = !contains(newMember)
        rawValue |= newMember.rawValue
        return (inserted, newMember)
    }
    public mutating func remove(_ member: AccessibilityTechnologies) -> AccessibilityTechnologies? {
        guard contains(member) else { return nil }
        rawValue &= ~member.rawValue
        return member
    }
    public mutating func update(with newMember: AccessibilityTechnologies) -> AccessibilityTechnologies? {
        let old = contains(newMember) ? newMember : nil
        rawValue |= newMember.rawValue
        return old
    }
}

/// A named accessibility action.
public struct AccessibilityActionKind: Equatable, Sendable {
    let name: String
    public static var `default`: AccessibilityActionKind { .init(name: "default") }
    public static var delete: AccessibilityActionKind { .init(name: "delete") }
    public static var escape: AccessibilityActionKind { .init(name: "escape") }
    public static var showMenu: AccessibilityActionKind { .init(name: "showMenu") }
    public init(named name: Text) { self.name = name.string }
    init(name: String) { self.name = name }
}

/// A category of accessibility actions.
public struct AccessibilityActionCategory: Equatable, Sendable {
    let name: String
    public static var `default`: AccessibilityActionCategory { .init(name: "default") }
    public static var edit: AccessibilityActionCategory { .init(name: "edit") }
    init(name: String) { self.name = name }
    public init(_ titleKey: LocalizedStringKey) { name = titleKey.key }
    public init(_ title: Text) { name = title.string }
    @_disfavoredOverload public init(_ nameResource: LocalizedStringResource) { name = nameResource.key }
    public init<S: StringProtocol>(_ title: S) { name = String(title) }
}

public enum AccessibilityAdjustmentDirection: Equatable, Hashable, Sendable { case increment, decrement }

public struct AccessibilityDirectTouchOptions: OptionSet, Sendable {
    public typealias RawValue = UInt
    public var rawValue: RawValue
    public init(rawValue: RawValue) { self.rawValue = rawValue }
    public static var requiresActivation: AccessibilityDirectTouchOptions { .init(rawValue: 1 << 0) }
    public static var silentOnTouch: AccessibilityDirectTouchOptions { .init(rawValue: 1 << 1) }
}

public struct AccessibilityCustomContentKey: Equatable, Sendable {
    let name: String
    let id: String?
    public init(_ titleKey: LocalizedStringKey) {
        name = titleKey.key
        id = nil
    }
    public init(_ title: Text) {
        name = title.string
        id = nil
    }
    @_disfavoredOverload public init(_ label: LocalizedStringResource, id: String) {
        name = label.key
        self.id = id
    }
    @_disfavoredOverload public init(_ label: LocalizedStringResource) {
        name = label.key
        id = nil
    }
    public init(_ titleKey: LocalizedStringKey, id: String) {
        name = titleKey.key
        self.id = id
    }
    public init(_ title: Text, id: String) {
        name = title.string
        self.id = id
    }
}

public enum AccessibilityLabeledPairRole: Equatable, Hashable, Sendable { case label, content }

public struct AccessibilityZoomGestureAction: Sendable {
    public enum Direction: Equatable, Hashable, Sendable { case zoomIn, zoomOut }
    public var direction = Direction.zoomIn
    public var location = UnitPoint.center
    public var point = CGPoint.zero
    public init() {}
}

public struct AccessibilitySystemRotor: Sendable {
    let name: String
    public static var headings: AccessibilitySystemRotor { .init(name: "headings") }
    public static func headings(level: AccessibilityHeadingLevel) -> AccessibilitySystemRotor { .headings }
    public static var landmarks: AccessibilitySystemRotor { .init(name: "landmarks") }
    public static var lists: AccessibilitySystemRotor { .init(name: "lists") }
    public static var tables: AccessibilitySystemRotor { .init(name: "tables") }
    public static var links: AccessibilitySystemRotor { .init(name: "links") }
    public static func links(visited: Bool) -> AccessibilitySystemRotor { .links }
    public static var boldText: AccessibilitySystemRotor { .init(name: "boldText") }
    public static var italicText: AccessibilitySystemRotor { .init(name: "italicText") }
    public static var underlineText: AccessibilitySystemRotor { .init(name: "underlineText") }
    public static var misspelledWords: AccessibilitySystemRotor { .init(name: "misspelledWords") }
    public static var images: AccessibilitySystemRotor { .init(name: "images") }
    public static var textFields: AccessibilitySystemRotor { .init(name: "textFields") }
}

/// Content of an accessibility rotor.
@MainActor public protocol AccessibilityRotorContent {
    associatedtype Body: AccessibilityRotorContent
    var body: Body { get }
}
extension Never: AccessibilityRotorContent {}
extension ForEach: AccessibilityRotorContent where Content: AccessibilityRotorContent {
    public typealias Body = Never
    public var body: Never { fatalError("ForEach rotor content is drawn by the adapter") }
}
extension Optional: AccessibilityRotorContent where Wrapped: AccessibilityRotorContent {
    public typealias Body = Never
    public var body: Never { _noBody() }
}
struct _AccessibilityTupleRotorContent<each Content>: AccessibilityRotorContent
where repeat each Content: AccessibilityRotorContent {
    typealias Body = Never
    var body: Never { _noBody() }
    nonisolated init() {}
}
@resultBuilder public struct AccessibilityRotorContentBuilder {
    public static func buildExpression<T: AccessibilityRotorContent>(_ content: T) -> T { content }
    public static func buildBlock<T: AccessibilityRotorContent>(_ content: T) -> some AccessibilityRotorContent {
        content
    }
    @_disfavoredOverload public static func buildBlock<each T>(_ content: repeat each T)
        -> some AccessibilityRotorContent where repeat each T: AccessibilityRotorContent
    {
        _AccessibilityTupleRotorContent<repeat each T>()
    }
    public static func buildIf<T: AccessibilityRotorContent>(_ content: T?) -> some AccessibilityRotorContent {
        content
    }
}
public struct AccessibilityRotorEntry<T: Hashable>: AccessibilityRotorContent {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    @_disfavoredOverload public init(
        _ label: LocalizedStringResource, id: T, in namespace: Namespace.ID,
        textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}
    ) {}
    @_disfavoredOverload public init(
        _ label: LocalizedStringResource, id: T, textRange: Range<String.Index>? = nil,
        prepare: @escaping () -> Void = {}
    ) {}
    public init(
        _ titleKey: LocalizedStringKey, id: T, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil,
        prepare: @escaping () -> Void = {}
    ) {}
    public init(
        _ title: Text, id: T, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil,
        prepare: @escaping () -> Void = {}
    ) {}
    public init<S: StringProtocol>(
        _ title: S, _ id: T, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil,
        prepare: @escaping () -> Void = {}
    ) {}
    public init(
        _ titleKey: LocalizedStringKey, id: T, textRange: Range<String.Index>? = nil,
        prepare: @escaping () -> Void = {}
    ) {}
    public init(_ title: Text, id: T, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {}
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, id: T, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}
    ) {}
    public init(
        _ titleKey: LocalizedStringKey, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}
    ) {}
    @_disfavoredOverload public init(
        _ label: LocalizedStringResource, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}
    ) where T == Never {}
    public init(_ title: Text? = nil, textRange: Range<String.Index>, prepare: @escaping () -> Void = {})
    where T == Never {}
    public init<S: StringProtocol>(
        _ title: S, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}
    ) where T == Never {}
}

/// State that follows which accessibility element has focus.
@propertyWrapper @MainActor public struct AccessibilityFocusState<Value: Hashable>: _LinkedDynamicProperty {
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
    public init(for technologies: AccessibilityTechnologies) where Value == Bool {
        state = State(wrappedValue: false)
    }
    public init<T: Hashable>(for technologies: AccessibilityTechnologies) where Value == T? {
        state = State(wrappedValue: nil)
    }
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

/// Marks a view as carrying accessibility attributes.
public struct AccessibilityAttachmentModifier: ViewModifier, Sendable {
    public typealias Body = Never
    let wrap: (@Sendable @MainActor (Node, Context) -> Node)?
    public init() { wrap = nil }
    init(wrap: @escaping @Sendable @MainActor (Node, Context) -> Node) { self.wrap = wrap }
    @ViewBuilder public func body(content: Content) -> Never { return _noBody() }
}

/// A view with a modifier applied to its content.
public struct ModifiedContent<Content, Modifier> {
    public typealias Body = Never
    public var content: Content
    public var modifier: Modifier
    public init(content: Content, modifier: Modifier) {
        self.content = content
        self.modifier = modifier
    }
}
extension ModifiedContent: Sendable where Content: Sendable, Modifier: Sendable {}
extension ModifiedContent: View where Content: View, Modifier: ViewModifier {
    public var body: ModifiedContent<Content, Modifier>.Body { fatalError("ModifiedContent has no body") }
}
extension ModifiedContent: Primitive where Content: View, Modifier: ViewModifier {
    func nodes(_ context: Context) -> [Node] {
        if let attachment = modifier as? AccessibilityAttachmentModifier {
            let own = context.child("body")
            if let wrap = attachment.wrap {
                return own.resolve(AnyView(content.wrapped(wrap)))
            }
            return own.resolve(AnyView(content))
        }
        return context.resolve(ModifiedView(base: content, modifier: modifier))
    }
}
protocol _ComposedModifier: ViewModifier {
    func _nodes(base: AnyView, in context: Context) -> [Node]
}
extension ModifiedContent: ViewModifier where Content: ViewModifier, Modifier: ViewModifier {}
extension ModifiedContent: _ComposedModifier where Content: ViewModifier, Modifier: ViewModifier {
    func _nodes(base: AnyView, in context: Context) -> [Node] {
        let inner = ModifiedContent<AnyView, Content>(content: base, modifier: self.content)
        let view = ModifiedContent<ModifiedContent<AnyView, Content>, Modifier>(
            content: inner, modifier: self.modifier)
        return context.resolve(view)
    }
}
extension ViewModifier {
    public func concat<T>(_ modifier: T) -> ModifiedContent<Self, T> {
        ModifiedContent(content: self, modifier: modifier)
    }
}

/// A scene for assistive access.
public struct AssistiveAccess<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(@ViewBuilder content: () -> Content) {}
}

extension View {
    private func accessible() -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    public func accessibilityAction(
        _ actionKind: AccessibilityActionKind = .default, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityAction<L: View>(
        action: @escaping () -> Void, @ViewBuilder label: () -> L
    ) -> some View { self }
    public func accessibilityAction(
        named nameKey: LocalizedStringKey, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityAction(
        named name: Text, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityAction(
        named nameResource: LocalizedStringResource, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityAction<S: StringProtocol>(
        named name: S, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityActions<C: View>(
        category: AccessibilityActionCategory, @ViewBuilder _ content: () -> C
    ) -> some View { self }
    public func accessibilityActions<C: View>(@ViewBuilder _ content: () -> C) -> some View { self }
    public func accessibility(activationPoint: CGPoint) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessible()
    }
    public func accessibility(activationPoint: UnitPoint) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessible()
    }
    public func accessibilityActivationPoint(_ point: CGPoint) -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        accessible()
    }
    public func accessibilityActivationPoint(_ point: UnitPoint) -> ModifiedContent<
        Self, AccessibilityAttachmentModifier
    > {
        accessible()
    }
    public func accessibilityActivationPoint(
        _ point: CGPoint, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityActivationPoint(
        _ point: UnitPoint, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibility(addTraits traits: AccessibilityTraits)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityAdjustableAction(
        _ handler: @escaping (AccessibilityAdjustmentDirection) -> Void
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityChartDescriptor<T: AXChartDescriptorRepresentable>(_ descriptor: T) -> some View {
        self
    }
    public func accessibilityChildren<C: View>(@ViewBuilder children: () -> C) -> some View { self }
    public func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey, _ valueKey: LocalizedStringKey,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey, _ valueResource: LocalizedStringResource,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey, _ value: Text?,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityCustomContent<S: StringProtocol>(
        _ key: AccessibilityCustomContentKey, _ value: S,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityCustomContent(
        _ key: LocalizedStringKey, _ valueKey: LocalizedStringKey,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityCustomContent(
        _ label: LocalizedStringResource, _ value: Text,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityCustomContent(
        _ key: LocalizedStringKey, _ value: Text,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityCustomContent(
        _ label: LocalizedStringResource, _ valueResource: LocalizedStringResource,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityCustomContent<S: StringProtocol>(
        _ key: LocalizedStringKey, _ value: S,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityCustomContent<S: StringProtocol>(
        _ label: LocalizedStringResource, _ value: S,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityCustomContent(
        _ key: Text, _ value: Text, importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDefaultFocus<T: Hashable>(
        _ binding: AccessibilityFocusState<T>.Binding, _ value: T
    ) -> some View { self }
    public func accessibilityDirectTouch(
        _ isEnabled: Bool = true, options: AccessibilityDirectTouchOptions = []
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDragPoint(
        _ point: UnitPoint, description descriptionKey: LocalizedStringKey
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDragPoint(
        _ point: UnitPoint, description descriptionResource: LocalizedStringResource
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDragPoint(
        _ point: UnitPoint, description: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDragPoint<S: StringProtocol>(
        _ point: UnitPoint, description: S
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDragPoint(
        _ point: UnitPoint, description descriptionKey: LocalizedStringKey, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDragPoint(
        _ point: UnitPoint, description descriptionResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDragPoint(
        _ point: UnitPoint, description: Text, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDragPoint<S: StringProtocol>(
        _ point: UnitPoint, description: S, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDropPoint(
        _ point: UnitPoint, description descriptionKey: LocalizedStringKey
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDropPoint(
        _ point: UnitPoint, description descriptionResource: LocalizedStringResource
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDropPoint(
        _ point: UnitPoint, description: Text
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDropPoint<S: StringProtocol>(
        _ point: UnitPoint, description: S
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDropPoint(
        _ point: UnitPoint, description descriptionKey: LocalizedStringKey, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDropPoint(
        _ point: UnitPoint, description descriptionResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityDropPoint(
        _ point: UnitPoint, description: Text, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityDropPoint<S: StringProtocol>(
        _ point: UnitPoint, description: S, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityFocused(_ binding: AccessibilityFocusState<Bool>.Binding) -> some View { self }
    public func accessibilityFocused<T: Hashable>(
        _ binding: AccessibilityFocusState<T>.Binding, equals value: T
    ) -> some View { self }
    public func accessibilityHeading(_ level: AccessibilityHeadingLevel)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibility(hidden: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityHidden(_ hidden: Bool, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityHint(
        _ hintKey: LocalizedStringKey, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityHint(
        _ hintResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityHint(_ hint: Text, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    @_disfavoredOverload public func accessibilityHint<S: StringProtocol>(_ hint: S, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityHint(_ hintKey: LocalizedStringKey)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    @_disfavoredOverload public func accessibilityHint(_ hintResource: LocalizedStringResource)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityHint(_ hint: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessible()
    }
    public func accessibility(hint: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityHint<S: StringProtocol>(_ hint: S)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityIdentifier(_ identifier: String, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibility(identifier: String) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessible()
    }
    public func accessibilityIdentifier(_ identifier: String)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityIgnoresInvertColors(_ ignores: Bool = true) -> some View { self }
    public func accessibilityInputLabels(_ labels: [LocalizedStringKey], isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityInputLabels(_ labels: [Text], isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    @_disfavoredOverload public func accessibilityInputLabels<S: StringProtocol>(_ labels: [S], isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityInputLabels(_ labels: [LocalizedStringKey])
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibility(inputLabels labels: [Text]) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessible()
    }
    public func accessibilityInputLabels(_ labels: [Text])
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    @_disfavoredOverload public func accessibilityInputLabels<S: StringProtocol>(_ labels: [S])
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityLabel(_ label: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessible()
    }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    @_disfavoredOverload public func accessibilityLabel(_ labelResource: LocalizedStringResource)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityLabel<L: View>(@ViewBuilder content: (PlaceholderContentView<Self>) -> L) -> some View {
        self
    }
    public func accessibilityLabeledPair<T: Hashable>(
        role: AccessibilityLabeledPairRole, id: T, in namespace: Namespace.ID
    ) -> some View { self }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityLabel(_ label: Text, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    @_disfavoredOverload public func accessibilityLabel(
        _ labelResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibility(label: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityLinkedGroup<T: Hashable>(id: T, in namespace: Namespace.ID) -> some View { self }
    public func accessibility(removeTraits traits: AccessibilityTraits)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityRespondsToUserInteraction(_ responds: Bool = true)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityRespondsToUserInteraction(_ responds: Bool, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityRotor<T: AccessibilityRotorContent>(
        _ rotor: AccessibilitySystemRotor, @AccessibilityRotorContentBuilder entries: () -> T
    ) -> some View { self }
    public func accessibilityRotor<T: AccessibilityRotorContent>(
        _ titleKey: LocalizedStringKey, @AccessibilityRotorContentBuilder entries: () -> T
    ) -> some View { self }
    public func accessibilityRotor<T: AccessibilityRotorContent>(
        _ title: Text, @AccessibilityRotorContentBuilder entries: () -> T
    ) -> some View { self }
    @_disfavoredOverload public func accessibilityRotor<T: AccessibilityRotorContent>(
        _ titleResource: LocalizedStringResource, @AccessibilityRotorContentBuilder entries: () -> T
    ) -> some View { self }
    @_disfavoredOverload public func accessibilityRotor<T: AccessibilityRotorContent, S: StringProtocol>(
        _ title: S, @AccessibilityRotorContentBuilder entries: () -> T
    ) -> some View { self }
    public func accessibilityRotor<T: Identifiable>(
        _ rotor: AccessibilitySystemRotor, entries: [T], entryLabel: KeyPath<T, String>
    ) -> some View { self }
    public func accessibilityRotor<T: Identifiable>(
        _ titleKey: LocalizedStringKey, entries: [T], entryLabel: KeyPath<T, String>
    ) -> some View { self }
    @_disfavoredOverload public func accessibilityRotor<T: Identifiable>(
        _ titleResource: LocalizedStringResource, entries: [T], entryLabel: KeyPath<T, String>
    ) -> some View { self }
    public func accessibilityRotor<T: Identifiable>(_ title: Text, entries: [T], entryLabel: KeyPath<T, String>)
        -> some View
    { self }
    @_disfavoredOverload public func accessibilityRotor<T: Identifiable, S: StringProtocol>(
        _ title: S, entries: [T], entryLabel: KeyPath<T, String>
    ) -> some View { self }
    public func accessibilityRotor<T, U: Hashable>(
        _ rotor: AccessibilitySystemRotor, entries: [T], entryID: KeyPath<T, U>, entryLabel: KeyPath<T, String>
    ) -> some View { self }
    public func accessibilityRotor<T, U: Hashable>(
        _ titleKey: LocalizedStringKey, entries: [T], entryID: KeyPath<T, U>, entryLabel: KeyPath<T, String>
    ) -> some View { self }
    @_disfavoredOverload public func accessibilityRotor<T, U: Hashable>(
        _ titleResource: LocalizedStringResource, entries: [T], entryID: KeyPath<T, U>,
        entryLabel: KeyPath<T, String>
    ) -> some View { self }
    public func accessibilityRotor<T, U: Hashable>(
        _ title: Text, entries: [T], entryID: KeyPath<T, U>, entryLabel: KeyPath<T, String>
    ) -> some View { self }
    @_disfavoredOverload public func accessibilityRotor<T, U: Hashable, S: StringProtocol>(
        _ title: S, entries: [T], entryID: KeyPath<T, U>, entryLabel: KeyPath<T, String>
    ) -> some View { self }
    public func accessibilityRotor<T: Hashable>(id: T, in namespace: Namespace.ID) -> some View { self }
    public func accessibilityRotorEntry<ID: Hashable>(id: ID, in namespace: Namespace.ID) -> some View { self }
    public func accessibilityRotor(_ rotor: AccessibilitySystemRotor, textRanges: [Range<String.Index>]) -> some View {
        self
    }
    public func accessibilityRotor(_ titleKey: LocalizedStringKey, textRanges: [Range<String.Index>]) -> some View {
        self
    }
    public func accessibilityRotor(_ title: Text, textRanges: [Range<String.Index>]) -> some View { self }
    @_disfavoredOverload public func accessibilityRotor(
        _ titleResource: LocalizedStringResource, textRanges: [Range<String.Index>]
    ) -> some View { self }
    @_disfavoredOverload public func accessibilityRotor<S: StringProtocol>(
        _ title: S, textRanges: [Range<String.Index>]
    ) -> some View {
        self
    }
    public func accessibilityScrollAction(_ handler: @escaping (Edge) -> Void)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityScrollStatus(
        _ statusKey: LocalizedStringKey, isEnabled: Bool = true
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityScrollStatus(_ status: Text, isEnabled: Bool = true)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    @_disfavoredOverload public func accessibilityScrollStatus(
        _ statusResource: LocalizedStringResource, isEnabled: Bool = true
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    @_disfavoredOverload public func accessibilityScrollStatus<S: StringProtocol>(_ status: S, isEnabled: Bool = true)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibility(selectionIdentifier: AnyHashable)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibilityShowsLargeContentViewer() -> some View { self }
    public func accessibilityShowsLargeContentViewer<L: View>(_ label: () -> L) -> some View { self }
    public func accessibility(sortPriority: Double) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessible()
    }
    public func accessibilitySortPriority(_ priority: Double) -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        accessible()
    }
    public func accessibilityTextContentType(_ type: AccessibilityTextContentType)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func accessibility(value: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> { accessible() }
    public func accessibilityZoomAction(_ handler: @escaping (AccessibilityZoomGestureAction) -> Void)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { accessible() }
    public func assistiveAccessNavigationIcon(_ image: Image) -> some View { self }
    public func assistiveAccessNavigationIcon(systemImage: String) -> some View { self }
    public func dynamicTypeSize(_ size: DynamicTypeSize) -> some View {
        environment(changing: { $0.dynamicTypeSize = size })
    }
    public func dynamicTypeSize<T: RangeExpression>(_ range: T) -> some View where T.Bound == DynamicTypeSize {
        self
    }
    public func speechAdjustedPitch(_ value: Double) -> some View { self }
    public func speechAlwaysIncludesPunctuation(_ value: Bool = true) -> some View { self }
    public func speechAnnouncementsQueued(_ value: Bool = true) -> some View { self }
    public func speechSpellsOutCharacters(_ value: Bool = true) -> some View { self }
}

extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    public func accessibilityZoomAction(_ handler: @escaping (AccessibilityZoomGestureAction) -> Void)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityAction(
        _ actionKind: AccessibilityActionKind = .default, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityAction(named name: Text, _ handler: @escaping () -> Void)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityAction(named nameKey: LocalizedStringKey, _ handler: @escaping () -> Void)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityAction(
        named nameResource: LocalizedStringResource, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityAction<S>(
        named name: S, _ handler: @escaping () -> Void
    ) -> ModifiedContent<Content, Modifier> where S: StringProtocol { self }
    public func accessibilityTextContentType(_ textContentType: AccessibilityTextContentType)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> ModifiedContent<Content, Modifier> {
        self
    }
    public func accessibilityDirectTouch(
        _ isDirectTouchArea: Bool = true, options: AccessibilityDirectTouchOptions = []
    ) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityAdjustableAction(_ handler: @escaping (AccessibilityAdjustmentDirection) -> Void)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityValue(_ valueDescription: Text, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityValue(_ valueKey: LocalizedStringKey, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityValue(
        _ valueResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityValue<S>(_ value: S, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibilityValue(_ valueDescription: Text) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityValue(_ valueKey: LocalizedStringKey) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityValue(_ valueResource: LocalizedStringResource)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityValue<S>(_ value: S)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibility(value: Text) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityLabel(_ label: Text, isEnabled: Bool) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityLabel(
        _ labelResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityLabel<S>(_ label: S, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibilityLabel(_ label: Text) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityLabel(_ labelResource: LocalizedStringResource)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityLabel<S>(_ label: S)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibilityHint(_ hint: Text, isEnabled: Bool) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityHint(_ hintKey: LocalizedStringKey, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityHint(
        _ hintResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityHint<S>(_ hint: S, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibilityHint(_ hint: Text) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityHint(_ hintKey: LocalizedStringKey) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityHint(_ hintResource: LocalizedStringResource)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityHint<S>(_ hint: S) -> ModifiedContent<Content, Modifier>
    where S: StringProtocol { self }
    public func accessibility(hidden: Bool) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(label: Text) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(hint: Text) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(inputLabels: [Text]) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(identifier: String) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(selectionIdentifier: AnyHashable) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(sortPriority: Double) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(activationPoint: CGPoint) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(activationPoint: UnitPoint) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilitySortPriority(_ sortPriority: Double) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityScrollAction(_ handler: @escaping (Edge) -> Void)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityRespondsToUserInteraction(_ respondsToUserInteraction: Bool, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityRespondsToUserInteraction(_ respondsToUserInteraction: Bool = true)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityHidden(_ hidden: Bool, isEnabled: Bool) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityHidden(_ hidden: Bool) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityScrollStatus(_ status: Text, isEnabled: Bool = true)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityScrollStatus(_ statusKey: LocalizedStringKey, isEnabled: Bool = true)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityScrollStatus<S: StringProtocol>(
        _ status: S, isEnabled: Bool = true
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityScrollStatus(
        _ status: LocalizedStringResource, isEnabled: Bool = true
    ) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityInputLabels(_ inputLabels: [Text], isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityInputLabels(_ inputLabelKeys: [LocalizedStringKey], isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityInputLabels<S>(_ inputLabels: [S], isEnabled: Bool)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibilityInputLabels(_ inputLabels: [Text]) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityInputLabels(_ inputLabelKeys: [LocalizedStringKey]) -> ModifiedContent<Content, Modifier> {
        self
    }
    @_disfavoredOverload public func accessibilityInputLabels<S>(_ inputLabels: [S])
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibilityIdentifier(_ identifier: String, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityIdentifier(_ identifier: String) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey, _ value: Text?,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey, _ valueKey: LocalizedStringKey,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityCustomContent(
        _ key: AccessibilityCustomContentKey, _ valueResource: LocalizedStringResource,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityCustomContent<V>(
        _ key: AccessibilityCustomContentKey, _ value: V,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> where V: StringProtocol { self }
    public func accessibilityCustomContent(
        _ label: Text, _ value: Text, importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityCustomContent(
        _ labelKey: LocalizedStringKey, _ value: Text,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityCustomContent(
        _ label: LocalizedStringResource, _ value: Text,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityCustomContent(
        _ labelKey: LocalizedStringKey, _ valueKey: LocalizedStringKey,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityCustomContent(
        _ label: LocalizedStringResource, _ valueResource: LocalizedStringResource,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityCustomContent<V>(
        _ labelKey: LocalizedStringKey, _ value: V,
        importance: Accessibility.AXCustomContent.Importance = .default
    ) -> ModifiedContent<Content, Modifier> where V: StringProtocol { self }
    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(addTraits traits: AccessibilityTraits) -> ModifiedContent<Content, Modifier> { self }
    public func accessibility(removeTraits traits: AccessibilityTraits) -> ModifiedContent<Content, Modifier> { self }
    public func accessibilityActivationPoint(_ activationPoint: CGPoint, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityActivationPoint(_ activationPoint: UnitPoint, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityDragPoint(_ point: UnitPoint, description: Text, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityDragPoint(_ point: UnitPoint, description: LocalizedStringKey, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityDragPoint(
        _ point: UnitPoint, description: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityDragPoint<S>(
        _ point: UnitPoint, description: S, isEnabled: Bool
    ) -> ModifiedContent<Content, Modifier> where S: StringProtocol { self }
    public func accessibilityDropPoint(_ point: UnitPoint, description: Text, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    public func accessibilityDropPoint(_ point: UnitPoint, description: LocalizedStringKey, isEnabled: Bool)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityDropPoint(
        _ point: UnitPoint, description: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityDropPoint<S>(
        _ point: UnitPoint, description: S, isEnabled: Bool
    ) -> ModifiedContent<Content, Modifier> where S: StringProtocol { self }
    public func accessibilityActivationPoint(_ activationPoint: CGPoint) -> ModifiedContent<Content, Modifier> {
        self
    }
    public func accessibilityActivationPoint(_ activationPoint: UnitPoint) -> ModifiedContent<Content, Modifier> {
        self
    }
    public func accessibilityDragPoint(_ point: UnitPoint, description: Text) -> ModifiedContent<Content, Modifier> {
        self
    }
    public func accessibilityDragPoint(_ point: UnitPoint, description: LocalizedStringKey)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityDragPoint(
        _ point: UnitPoint, description: LocalizedStringResource
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityDragPoint<S>(_ point: UnitPoint, description: S)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
    public func accessibilityDropPoint(_ point: UnitPoint, description: Text) -> ModifiedContent<Content, Modifier> {
        self
    }
    public func accessibilityDropPoint(_ point: UnitPoint, description: LocalizedStringKey)
        -> ModifiedContent<Content, Modifier>
    { self }
    @_disfavoredOverload public func accessibilityDropPoint(
        _ point: UnitPoint, description: LocalizedStringResource
    ) -> ModifiedContent<Content, Modifier> { self }
    @_disfavoredOverload public func accessibilityDropPoint<S>(_ point: UnitPoint, description: S)
        -> ModifiedContent<Content, Modifier> where S: StringProtocol
    { self }
}

extension Text {
    public func accessibilityLabel(_ label: Text) -> Text { self }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> Text { self }
    @_disfavoredOverload public func accessibilityLabel(_ label: LocalizedStringResource) -> Text { self }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> Text { self }
}

extension AccessibilityTraits {
    public static var playsSound: AccessibilityTraits { .init(rawValue: 1 << 7) }
    public static var startsMediaSession: AccessibilityTraits { .init(rawValue: 1 << 8) }
    public static var allowsDirectInteraction: AccessibilityTraits { .init(rawValue: 1 << 9) }
    public static var causesPageTurn: AccessibilityTraits { .init(rawValue: 1 << 10) }
    public static var isKeyboardKey: AccessibilityTraits { .init(rawValue: 1 << 11) }
    public static var isModal: AccessibilityTraits { .init(rawValue: 1 << 12) }
    public static var isSearchField: AccessibilityTraits { .init(rawValue: 1 << 13) }
    public static var isSummaryElement: AccessibilityTraits { .init(rawValue: 1 << 14) }
    public static var isTabBar: AccessibilityTraits { .init(rawValue: 1 << 15) }
    public static var isToggle: AccessibilityTraits { .init(rawValue: 1 << 16) }
    public init() { self.init(rawValue: 0) }
    public func contains(_ member: AccessibilityTraits) -> Bool { (rawValue & member.rawValue) == member.rawValue }
    public func union(_ other: AccessibilityTraits) -> AccessibilityTraits {
        .init(rawValue: rawValue | other.rawValue)
    }
    public func intersection(_ other: AccessibilityTraits) -> AccessibilityTraits {
        .init(rawValue: rawValue & other.rawValue)
    }
    public func symmetricDifference(_ other: AccessibilityTraits) -> AccessibilityTraits {
        .init(rawValue: rawValue ^ other.rawValue)
    }
    public mutating func formUnion(_ other: AccessibilityTraits) { self = union(other) }
    public mutating func formIntersection(_ other: AccessibilityTraits) { self = intersection(other) }
    public mutating func formSymmetricDifference(_ other: AccessibilityTraits) { self = symmetricDifference(other) }
    public mutating func insert(_ newMember: AccessibilityTraits)
        -> (inserted: Bool, memberAfterInsert: AccessibilityTraits)
    {
        let inserted = !contains(newMember)
        formUnion(newMember)
        return (inserted, newMember)
    }
    public mutating func remove(_ member: AccessibilityTraits) -> AccessibilityTraits? {
        guard contains(member) else { return nil }
        self = .init(rawValue: rawValue & ~member.rawValue)
        return member
    }
    public mutating func update(with newMember: AccessibilityTraits) -> AccessibilityTraits? {
        let old = contains(newMember) ? newMember : nil
        formUnion(newMember)
        return old
    }
}
