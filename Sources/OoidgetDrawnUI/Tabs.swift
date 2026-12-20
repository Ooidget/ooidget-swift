public import Foundation
import OoidgetAppKit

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
public struct Tab<Value: Hashable, Content: View, Label: View>: Primitive {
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

extension Tab where Value == Never, Content: View, Label == EmptyView {
    public init(@ViewBuilder content: () -> Content) {
        self.init(content: content(), label: EmptyView())
    }
}
extension Tab where Value == Never, Content: View, Label: View {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(content: content(), label: label())
    }
}
extension Tab where Value == Never, Content: View, Label == DefaultTabLabel {
    public init(role: TabRole?, @ViewBuilder content: () -> Content) {
        self.init(role: role, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View, Label: View {
    public init(role: TabRole?, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(role: role, content: content(), label: label())
    }
}
extension Tab where Content: View, Label == EmptyView {
    public init(value: Value, @ViewBuilder content: () -> Content) {
        self.init(identity: AnyHashable(value), content: content(), label: EmptyView())
    }
}
extension Tab where Content: View, Label == EmptyView {
    public init<W: Hashable>(value: W, @ViewBuilder content: () -> Content) where Value == W? {
        self.init(identity: AnyHashable(value as W?), content: content(), label: EmptyView())
    }
}
extension Tab where Content: View, Label: View {
    public init(value: Value, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(identity: AnyHashable(value), content: content(), label: label())
    }
}
extension Tab where Content: View, Label: View {
    public init<W: Hashable>(value: W, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label)
    where Value == W? {
        self.init(identity: AnyHashable(value as W?), content: content(), label: label())
    }
}
extension Tab where Content: View, Label == DefaultTabLabel {
    public init(value: Value, role: TabRole?, @ViewBuilder content: () -> Content) {
        self.init(role: role, identity: AnyHashable(value), content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Content: View, Label == DefaultTabLabel {
    public init<W: Hashable>(value: W, role: TabRole?, @ViewBuilder content: () -> Content) where Value == W? {
        self.init(role: role, identity: AnyHashable(value as W?), content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Content: View, Label: View {
    public init(value: Value, role: TabRole?, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(role: role, identity: AnyHashable(value), content: content(), label: label())
    }
}
extension Tab where Content: View, Label: View {
    public init<W: Hashable>(
        value: W, role: TabRole?, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label
    ) where Value == W? {
        self.init(role: role, identity: AnyHashable(value as W?), content: content(), label: label())
    }
}
extension Tab where Value == Never, Content: View {
    public init<S: StringProtocol>(_ title: S, image: String, @ViewBuilder content: () -> Content)
    where S: StringProtocol, Label == DefaultTabLabel {
        self.init(title: String(title), icon: image, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View {
    public init(_ titleKey: LocalizedStringKey, image: String, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: image, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol>(_ title: S, image: String, value: Value, @ViewBuilder content: () -> Content)
    where S: StringProtocol, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init(_ titleKey: LocalizedStringKey, image: String, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, identity: AnyHashable(value), content: content(), label: DefaultTabLabel()
        )
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, image: String, value: W, @ViewBuilder content: () -> Content
    ) where S: StringProtocol, Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, image: String, value: W, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel()
        )
    }
}
extension Tab where Value == Never, Content: View {
    public init<S: StringProtocol>(_ title: S, image: String, role: TabRole?, @ViewBuilder content: () -> Content)
    where S: StringProtocol, Label == DefaultTabLabel {
        self.init(title: String(title), icon: image, role: role, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View {
    public init(_ titleKey: LocalizedStringKey, image: String, role: TabRole?, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: image, role: role, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol>(
        _ title: S, image: String, value: Value, role: TabRole?, @ViewBuilder content: () -> Content
    ) where S: StringProtocol, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init(
        _ titleKey: LocalizedStringKey, image: String, value: Value, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, image: String, value: W, role: TabRole?, @ViewBuilder content: () -> Content
    ) where S: StringProtocol, Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: image, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, image: String, value: W, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: image, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View {
    public init<S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> Content)
    where S: StringProtocol, Label == DefaultTabLabel {
        self.init(title: String(title), icon: systemImage, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View {
    public init(_ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: systemImage, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol>(_ title: S, systemImage: String, value: Value, @ViewBuilder content: () -> Content)
    where S: StringProtocol, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init(_ titleKey: LocalizedStringKey, systemImage: String, value: Value, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, systemImage: String, value: W, @ViewBuilder content: () -> Content
    ) where S: StringProtocol, Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, systemImage: String, value: W, @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View {
    public init<S: StringProtocol>(_ title: S, systemImage: String, role: TabRole?, @ViewBuilder content: () -> Content)
    where S: StringProtocol, Label == DefaultTabLabel {
        self.init(title: String(title), icon: systemImage, role: role, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Value == Never, Content: View {
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(title: titleKey.key, icon: systemImage, role: role, content: content(), label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, value: Value, role: TabRole?, @ViewBuilder content: () -> Content
    ) where S: StringProtocol, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, value: Value, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, role: role, identity: AnyHashable(value), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<S: StringProtocol, W: Hashable>(
        _ title: S, systemImage: String, value: W, role: TabRole?, @ViewBuilder content: () -> Content
    ) where S: StringProtocol, Value == W?, Label == DefaultTabLabel {
        self.init(
            title: String(title), icon: systemImage, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
}
extension Tab where Content: View {
    public init<W: Hashable>(
        _ titleKey: LocalizedStringKey, systemImage: String, value: W, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Value == W?, Label == DefaultTabLabel {
        self.init(
            title: titleKey.key, icon: systemImage, role: role, identity: AnyHashable(value as W?), content: content(),
            label: DefaultTabLabel())
    }
}
// (a tab titled without a symbol: not one of Apple's initialisers, kept for tabs written before they were added)
extension Tab where Content: View, Label == DefaultTabLabel {
    public init<S: StringProtocol>(_ title: S, value: Value, @ViewBuilder content: () -> Content) {
        self.init(title: String(title), identity: AnyHashable(value), content: content(), label: DefaultTabLabel())
    }
    public init(_ titleKey: LocalizedStringKey, value: Value, @ViewBuilder content: () -> Content) {
        self.init(title: titleKey.key, identity: AnyHashable(value), content: content(), label: DefaultTabLabel())
    }
    public init<S: StringProtocol, W: Hashable>(_ title: S, value: W, @ViewBuilder content: () -> Content)
    where Value == W? {
        self.init(
            title: String(title), identity: AnyHashable(value as W?), content: content(), label: DefaultTabLabel())
    }
    public init<W: Hashable>(_ titleKey: LocalizedStringKey, value: W, @ViewBuilder content: () -> Content)
    where Value == W? {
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
