public import Foundation
import OoidgetAppKit

/// A tab or a group of tabs, as a tab view's content is written.
@MainActor @preconcurrency public protocol TabContent<TabValue>: View {
    associatedtype TabValue: Hashable
}

extension Optional: TabContent where Wrapped: TabContent {
    public typealias TabValue = Wrapped.TabValue
    public typealias Body = Wrapped?
    public var body: Wrapped? { self }
}
extension _ConditionalContent: TabContent
where First: TabContent, Second: TabContent, First.TabValue == Second.TabValue {
    public typealias TabValue = First.TabValue
}

/// Any tab content, as the tab view keeps it.
public struct AnyTabContent<TabValue: Hashable>: Primitive, TabContent {
    let views: [AnyView]
    public init<C: TabContent>(_ content: C) where C.TabValue == TabValue { views = [AnyView(content)] }
    init(views: [AnyView]) { self.views = views }
    init(erasing view: AnyView) { views = [view] }
    func nodes(_ context: Context) -> [Node] {
        views.enumerated().flatMap { context.child("\($0.offset)").resolve($0.element) }
    }
}

/// Builds the tabs and groups of tabs of a tab view from the views written in it.
@MainActor @resultBuilder public struct TabContentBuilder<TabValue: Hashable> {
    public struct Content<C: TabContent>: View {
        let content: C
        public init(_ content: C) { self.content = content }
        public var body: some View { content }
    }
    public static func buildExpression(_ content: some TabContent<TabValue>) -> some TabContent<TabValue> {
        content
    }
    public static func buildBlock(_ content: some TabContent<TabValue>) -> some TabContent<TabValue> {
        content
    }
    public static func buildIf(_ content: (some TabContent<TabValue>)?) -> (some TabContent<TabValue>)? {
        content
    }
    public static func buildEither<T: TabContent, F: TabContent>(first: T) -> _ConditionalContent<T, F>
    where TabValue == T.TabValue, T.TabValue == F.TabValue {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<T: TabContent, F: TabContent>(second: F) -> _ConditionalContent<T, F>
    where TabValue == T.TabValue, T.TabValue == F.TabValue {
        _ConditionalContent(branch: .second(second))
    }
    public static func buildLimitedAvailability<T: TabContent>(_ content: T) -> AnyTabContent<T.TabValue> {
        AnyTabContent(content)
    }
    public static func buildOptional<T: TabContent>(_ component: T?) -> AnyTabContent<TabValue>
    where T.TabValue == TabValue {
        guard let component else { return AnyTabContent(views: []) }
        return AnyTabContent(views: erase(component))
    }
    public static func buildArray<T: TabContent>(_ components: [T]) -> AnyTabContent<TabValue>
    where T.TabValue == TabValue {
        AnyTabContent(views: components.flatMap(erase))
    }
    private static func erase<T: TabContent>(_ content: T) -> [AnyView] where T.TabValue == TabValue {
        if let any = content as? AnyTabContent<TabValue> { return any.views }
        return [AnyView(content)]
    }
    public static func buildBlock<C0: TabContent, C1: TabContent>(_ c0: C0, _ c1: C1) -> some TabContent<TabValue>
    where TabValue == C0.TabValue, C0.TabValue == C1.TabValue {
        AnyTabContent(views: erase(c0) + erase(c1))
    }
    public static func buildBlock<C0: TabContent, C1: TabContent, C2: TabContent>(_ c0: C0, _ c1: C1, _ c2: C2)
        -> some TabContent<TabValue>
    where TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue {
        AnyTabContent(views: erase(c0) + erase(c1) + erase(c2))
    }
    public static func buildBlock<C0: TabContent, C1: TabContent, C2: TabContent, C3: TabContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3
    ) -> some TabContent<TabValue>
    where
        TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue,
        C2.TabValue == C3.TabValue
    {
        AnyTabContent(views: erase(c0) + erase(c1) + erase(c2) + erase(c3))
    }
    public static func buildBlock<C0: TabContent, C1: TabContent, C2: TabContent, C3: TabContent, C4: TabContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4
    ) -> some TabContent<TabValue>
    where
        TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue,
        C2.TabValue == C3.TabValue, C3.TabValue == C4.TabValue
    {
        AnyTabContent(views: erase(c0) + erase(c1) + erase(c2) + erase(c3) + erase(c4))
    }
    public static func buildBlock<
        C0: TabContent, C1: TabContent, C2: TabContent, C3: TabContent, C4: TabContent, C5: TabContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5) -> some TabContent<TabValue>
    where
        TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue,
        C2.TabValue == C3.TabValue, C3.TabValue == C4.TabValue, C4.TabValue == C5.TabValue
    {
        AnyTabContent(views: erase(c0) + erase(c1) + erase(c2) + erase(c3) + erase(c4) + erase(c5))
    }
    public static func buildBlock<
        C0: TabContent, C1: TabContent, C2: TabContent, C3: TabContent, C4: TabContent, C5: TabContent,
        C6: TabContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6) -> some TabContent<TabValue>
    where
        TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue,
        C2.TabValue == C3.TabValue, C3.TabValue == C4.TabValue, C4.TabValue == C5.TabValue,
        C5.TabValue == C6.TabValue
    {
        AnyTabContent(views: erase(c0) + erase(c1) + erase(c2) + erase(c3) + erase(c4) + erase(c5) + erase(c6))
    }
    public static func buildBlock<
        C0: TabContent, C1: TabContent, C2: TabContent, C3: TabContent, C4: TabContent, C5: TabContent,
        C6: TabContent, C7: TabContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7)
        -> some TabContent<TabValue>
    where
        TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue,
        C2.TabValue == C3.TabValue, C3.TabValue == C4.TabValue, C4.TabValue == C5.TabValue,
        C5.TabValue == C6.TabValue, C6.TabValue == C7.TabValue
    {
        AnyTabContent(
            views: erase(c0) + erase(c1) + erase(c2) + erase(c3) + erase(c4) + erase(c5) + erase(c6) + erase(c7))
    }
    public static func buildBlock<
        C0: TabContent, C1: TabContent, C2: TabContent, C3: TabContent, C4: TabContent, C5: TabContent,
        C6: TabContent, C7: TabContent, C8: TabContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8)
        -> some TabContent<TabValue>
    where
        TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue,
        C2.TabValue == C3.TabValue, C3.TabValue == C4.TabValue, C4.TabValue == C5.TabValue,
        C5.TabValue == C6.TabValue, C6.TabValue == C7.TabValue, C7.TabValue == C8.TabValue
    {
        AnyTabContent(
            views: erase(c0) + erase(c1) + erase(c2) + erase(c3) + erase(c4) + erase(c5) + erase(c6) + erase(c7)
                + erase(c8))
    }
    public static func buildBlock<
        C0: TabContent, C1: TabContent, C2: TabContent, C3: TabContent, C4: TabContent, C5: TabContent,
        C6: TabContent, C7: TabContent, C8: TabContent, C9: TabContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9)
        -> some TabContent<TabValue>
    where
        TabValue == C0.TabValue, C0.TabValue == C1.TabValue, C1.TabValue == C2.TabValue,
        C2.TabValue == C3.TabValue, C3.TabValue == C4.TabValue, C4.TabValue == C5.TabValue,
        C5.TabValue == C6.TabValue, C6.TabValue == C7.TabValue, C7.TabValue == C8.TabValue,
        C8.TabValue == C9.TabValue
    {
        AnyTabContent(
            views: erase(c0) + erase(c1) + erase(c2) + erase(c3) + erase(c4) + erase(c5) + erase(c6) + erase(c7)
                + erase(c8) + erase(c9))
    }
}

/// A tab's place in its tab view, where the system treats it in a way of its own.
public struct TabRole: Hashable, Sendable {
    let value: Int
    public static var search: TabRole { TabRole(value: 0) }
    public static var prominent: TabRole { TabRole(value: 1) }
}

/// The label a tab has when it is given only a title (and perhaps a symbol): the tab bar draws both from the tab.
public struct DefaultTabLabel: View {
    public init() {}
    public var body: some View { EmptyView() }
}

/// One tab of a tab view: the view it shows, by the value it is chosen with, and what the tab bar says of it.
public struct Tab<Value, Content, Label> {
    let title: String
    let icon: String?
    let role: TabRole?
    let identity: AnyHashable?
    let content: Content
    let label: Label

    init(
        title: String = "", icon: String? = nil, role: TabRole? = nil, identity: AnyHashable? = nil,
        content: Content, label: Label
    ) {
        self.title = title
        self.icon = icon
        self.role = role
        self.identity = identity
        self.content = content
        self.label = label
    }
}

extension Tab: View where Value: Hashable, Content: View, Label: View {
    public var body: Never { fatalError("Tab is drawn by the adapter and has no body") }
}
extension Tab: Primitive where Value: Hashable, Content: View, Label: View {
    func nodes(_ context: Context) -> [Node] {
        let own = context.child("tab").with { $0.elementsTagViews = false }
        var words = title
        if words.isEmpty {
            words = context.child("label").with { $0.collectsItems = false }.resolve(label).map(\.words)
                .filter { !$0.isEmpty }.joined(separator: " ")
        }
        let late = LateNode(path: own.path) { own.single(content) }
        return [TabNode(late, title: words, value: identity)]
    }
}

extension Tab: TabContent where Value: Hashable, Content: View, Label: View {
    public typealias TabValue = Value

    public init(value: Value, @ViewBuilder content: () -> Content) where Label == EmptyView {
        self.init(identity: AnyHashable(value), content: content(), label: EmptyView())
    }
    public init<W: Hashable>(value: W, @ViewBuilder content: () -> Content) where Value == W?, Label == EmptyView {
        self.init(identity: AnyHashable(value as W?), content: content(), label: EmptyView())
    }
    public init(value: Value, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(identity: AnyHashable(value), content: content(), label: label())
    }
    public init<W: Hashable>(value: W, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label)
    where Value == W? {
        self.init(identity: AnyHashable(value as W?), content: content(), label: label())
    }
    public init(value: Value, role: TabRole?, @ViewBuilder content: () -> Content) where Label == DefaultTabLabel {
        self.init(role: role, identity: AnyHashable(value), content: content(), label: DefaultTabLabel())
    }
    public init<W: Hashable>(value: W, role: TabRole?, @ViewBuilder content: () -> Content)
    where Value == W?, Label == DefaultTabLabel {
        self.init(role: role, identity: AnyHashable(value as W?), content: content(), label: DefaultTabLabel())
    }
    public init(value: Value, role: TabRole?, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(role: role, identity: AnyHashable(value), content: content(), label: label())
    }
    public init<W: Hashable>(
        value: W, role: TabRole?, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label
    ) where Value == W? {
        self.init(role: role, identity: AnyHashable(value as W?), content: content(), label: label())
    }

    public init<S: StringProtocol>(_ title: S, image: String, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init(_ titleKey: LocalizedStringKey, image: String, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, identity: AnyHashable(value), content: content(), label: DefaultTabLabel()
        )
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: String, value: Value, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: image, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, image: String, value: W, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, image: String, value: W, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel()
        )
    }
    @_disfavoredOverload public init<W: Hashable>(
        _ titleResource: LocalizedStringResource, image: String, value: W, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: image, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    public init<S: StringProtocol>(
        _ title: S, image: String, value: Value, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init(
        _ titleKey: LocalizedStringKey, image: String, value: Value, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: String, value: Value, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: image, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, image: String, value: W, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, image: String, value: W, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    @_disfavoredOverload public init<W: Hashable>(
        _ titleResource: LocalizedStringResource, image: String, value: W, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: image, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }

    public init<S: StringProtocol>(_ title: S, systemImage: String, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init(_ titleKey: LocalizedStringKey, systemImage: String, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, value: Value,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: systemImage, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, systemImage: String, value: W, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, systemImage: String, value: W, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    @_disfavoredOverload public init<W: Hashable>(
        _ titleResource: LocalizedStringResource, systemImage: String, value: W,
        @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: systemImage, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, value: Value, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, value: Value, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, value: Value, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: systemImage, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, systemImage: String, value: W, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, systemImage: String, value: W, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
    @_disfavoredOverload public init<W: Hashable>(
        _ titleResource: LocalizedStringResource, systemImage: String, value: W, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: systemImage, role: role, identity: AnyHashable(value as W?),
            content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View, Label: View {
    public init(@ViewBuilder content: () -> Content) where Label == EmptyView {
        self.init(content: content(), label: EmptyView())
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(content: content(), label: label())
    }
    public init(role: TabRole?, @ViewBuilder content: () -> Content) where Label == DefaultTabLabel {
        self.init(role: role, content: content(), label: DefaultTabLabel())
    }
    public init(role: TabRole?, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(role: role, content: content(), label: label())
    }
}
extension Tab where Value == Never, Content: View, Label: View {
    public init<S: StringProtocol>(_ title: S, image: String, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: String(title), icon: image, content: content(), label: DefaultTabLabel())
    }
    public init(_ titleKey: LocalizedStringKey, image: String, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: image, content: content(), label: DefaultTabLabel())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: String, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(title: titleResource.key, icon: image, content: content(), label: DefaultTabLabel())
    }
    public init<S: StringProtocol>(_ title: S, image: String, role: TabRole?, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: String(title), icon: image, role: role, content: content(), label: DefaultTabLabel())
    }
    public init(_ titleKey: LocalizedStringKey, image: String, role: TabRole?, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: image, role: role, content: content(), label: DefaultTabLabel())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: String, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(title: titleResource.key, icon: image, role: role, content: content(), label: DefaultTabLabel())
    }
    public init<S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: String(title), icon: systemImage, content: content(), label: DefaultTabLabel())
    }
    public init(_ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: systemImage, content: content(), label: DefaultTabLabel())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(title: titleResource.key, icon: systemImage, content: content(), label: DefaultTabLabel())
    }
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(title: String(title), icon: systemImage, role: role, content: content(), label: DefaultTabLabel())
    }
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: systemImage, role: role, content: content(), label: DefaultTabLabel())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleResource.key, icon: systemImage, role: role, content: content(), label: DefaultTabLabel())
    }
}
// (a tab titled without a symbol: not one of Apple's initialisers, kept for tabs written before they were added)
extension Tab where Value: Hashable, Content: View, Label: View {
    public init<S: StringProtocol>(_ title: S, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: String(title), identity: AnyHashable(value), content: content(), label: DefaultTabLabel())
    }
    public init(_ titleKey: LocalizedStringKey, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: titleKey.key, identity: AnyHashable(value), content: content(), label: DefaultTabLabel())
    }
    public init<S: StringProtocol, W: Hashable>(_ title: S, value: W, @ViewBuilder content: () -> Content)
    where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), identity: AnyHashable(value as W?), content: content(), label: DefaultTabLabel())
    }
    public init<W: Hashable>(_ titleKey: LocalizedStringKey, value: W, @ViewBuilder content: () -> Content)
    where Value == W?, Label == DefaultTabLabel {
        self.init(title: titleKey.key, identity: AnyHashable(value as W?), content: content(), label: DefaultTabLabel())
    }
}

/// A view that is made only if it is shown.
final class LateNode: Node {
    let path: String
    private let make: @MainActor () -> Node
    private var made: Node?
    init(path: String, _ make: @escaping @MainActor () -> Node) {
        self.path = path
        self.make = make
    }
    func show() { made = make() }
    override var children: [Node] { made.map { [$0] } ?? [] }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        made?.size(proposal, measure) ?? .zero
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) { made?.place(rect, &canvas) }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { made?.baseline(size, measure) ?? 0 }
}

final class TabNode: Wrapper {
    let title: String
    let value: AnyHashable?
    init(_ content: Node, title: String, value: AnyHashable?) {
        self.title = title
        self.value = value
        super.init(content)
    }
}

extension View {
    /// The words of the tab that shows this view; the tab is chosen by the view's `tag`, else by its place.
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> some View {
        let label = label()
        return wrapped { node, context in
            let words = context.child("tabItem").resolve(label).map(\.words).filter { !$0.isEmpty }
            return TabNode(node, title: words.joined(separator: " "), value: nil)
        }
    }
}

extension Node {
    /// What this view is as a tab: the words and the value that the modifiers around it say.
    fileprivate var asTab: (title: String, value: AnyHashable?) {
        var found: (title: String, value: AnyHashable?) = ("", nil)
        var node: Node = self
        // (the id of the element a `ForEach` made it for, where it says no value itself)
        var element: AnyHashable?
        while true {
            if let tab = node as? TabNode {
                found.title = tab.title
                found.value = found.value ?? tab.value
            }
            found.value = found.value ?? (node as? TagNode)?.tag
            element = element ?? (node as? ElementTagNode)?.tag
            guard let inner = (node as? Wrapper)?.content else { return (found.title, found.value ?? element) }
            node = inner
        }
    }
}

/// A tab's value with an optional's wrapping taken off, so that a picker chosen by an optional and a tab whose value
/// was written without one still meet.
private func tabKey(_ value: AnyHashable) -> AnyHashable {
    let mirror = Mirror(reflecting: value.base)
    if mirror.displayStyle == .optional, let inner = mirror.children.first {
        if let hashable = inner.value as? any Hashable { return AnyHashable(hashable) }
    }
    return value
}

/// Views of which one is shown, chosen by the tabs on the edge of the box it lies in.
public struct TabView<SelectionValue: Hashable, Content: View>: Primitive {
    let selection: Binding<SelectionValue>?
    let content: Content
    public init(selection: Binding<SelectionValue>?, @ViewBuilder content: () -> Content) {
        self.selection = selection
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let tabs = context.child("tabs").with {
            $0.elementsTagViews = true
            $0.formColumns = false
        }.resolve(content).enumerated().map { index, node in
            let said = node.asTab
            return (node: node, title: said.title, value: said.value ?? AnyHashable(index))
        }
        // (with no selection of the app's the tab view keeps its own)
        let own = context.graph.storage(context.path + "/~tab", initial: AnyHashable?.none)
        let current = selection.map { AnyHashable($0.wrappedValue) } ?? own.value
        // (a value no tab has shows the first)
        let key = current.map(tabKey)
        let shown = tabs.firstIndex { tabKey($0.value) == key } ?? 0
        // (the others keep their state, but are not there)
        for (index, tab) in tabs.enumerated() {
            guard let late = tab.node.around(LateNode.self) else { continue }
            if index == shown { late.show() } else { context.graph.keep(under: late.path, alive: false) }
        }
        var bar = context.child("bar")
        bar.environment.place = .plain
        let segments = tabs.enumerated().map { index, tab in
            return Segment(
                label: TextNode(spans: [Span(text: tab.title)], environment: bar.environment), selected: index == shown,
                enabled: context.environment.isEnabled
            ) { [selection] in
                if let selection {
                    if let value = tab.value.base as? SelectionValue { selection.wrappedValue = value }
                } else {
                    own.value = tab.value
                }
            }
        }
        let strip = SegmentedNode(id: bar.path, title: "", segments: segments, environment: bar.environment)
        strip.isTabs = true
        return [
            TabsNode(
                strip: MovedNode(strip, context.placing), shown: tabs.isEmpty ? nil : tabs[shown].node, context.placing)
        ]
    }
}

extension TabView {
    /// Tabs and groups of tabs, each with the selection's own value.
    public init<C: TabContent>(
        selection: Binding<SelectionValue>, @TabContentBuilder<SelectionValue> content: () -> C
    ) where Content == TabContentBuilder<SelectionValue>.Content<C> {
        self.init(selection: selection) { TabContentBuilder<SelectionValue>.Content(content()) }
    }
}
extension TabView where SelectionValue == Never {
    /// Tabs that keep the tab view's own choice of which one is shown.
    public init<C: TabContent>(@TabContentBuilder<Never> content: () -> C)
    where Content == TabContentBuilder<Never>.Content<C> {
        self.init(selection: nil) { TabContentBuilder<Never>.Content(content()) }
    }
}

extension TabView where SelectionValue == Int {
    public init(@ViewBuilder content: () -> Content) { self.init(selection: nil, content: content) }
}

/// The tabs half over the top edge of a box with the view in it (tango tasks/linux/oracle, `h6_tabs_*`).
final class TabsNode: Node {
    private let strip: Node
    private let shown: Node?
    private let mover: Mover
    init(strip: Node, shown: Node?, _ mover: Mover) {
        self.strip = strip
        self.shown = shown
        self.mover = mover
    }
    override var children: [Node] { [strip] + (shown.map { [$0] } ?? []) }
    /// The box's top, and how far in the view lies.
    private static let top = 10.0, above = 27.0, side = 3.0

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let (width, height) = (
            proposal.width.map { max(0, $0 - 2 * Self.side) },
            proposal.height.map { max(0, $0 - Self.above - Self.side) }
        )
        let inner = shown?.size(Proposal(width: width, height: height), measure) ?? .zero
        let tabs = strip.size(Proposal(width: nil, height: nil), measure)
        func fill(_ offered: Double?, _ own: Double) -> Double { offered.flatMap { $0.isFinite ? $0 : nil } ?? own }
        return CGSize(
            width: fill(proposal.width, max(Double(inner.width) + 2 * Self.side, Double(tabs.width))),
            height: fill(proposal.height, Double(inner.height) + Self.above + Self.side))
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let box = mover.frame(
            CGRect(x: rect.minX, y: rect.minY + Self.top, width: rect.width, height: max(0, rect.height - Self.top)))
        canvas.fill(box, canvas.pick((0x000000, 0.031), (0xffffff, 0.031)), radius: 6)
        canvas.border(box, canvas.pick((0x000000, 0.045), (0xffffff, 0.06)), radius: 6, width: 0.5)
        shown?.placeAligned(
            in: CGRect(
                x: rect.minX + Self.side, y: rect.minY + Self.above, width: max(0, rect.width - 2 * Self.side),
                height: max(0, rect.height - Self.above - Self.side)), .center, &canvas)
        let size = strip.size(Proposal(width: nil, height: nil), canvas.measure)
        strip.place(CGRect(origin: CGPoint(x: rect.midX - size.width / 2, y: rect.minY - 1), size: size), &canvas)
    }
}
