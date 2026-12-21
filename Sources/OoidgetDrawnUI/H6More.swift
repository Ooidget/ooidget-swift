import CoreTransferable
import Foundation
import OoidgetAppKit

// MARK: Navigation links

extension NavigationLink where Label == Text {
    public init(_ titleKey: LocalizedStringKey, destination: Destination, isActive: Binding<Bool>) {
        self.init(label: Text(titleKey), destination: destination, value: nil)
    }
    public init<S: StringProtocol>(_ title: S, destination: Destination, isActive: Binding<Bool>) {
        self.init(label: Text(title), destination: destination, value: nil)
    }
    public init(_ titleKey: LocalizedStringKey, isActive: Binding<Bool>, @ViewBuilder destination: () -> Destination) {
        self.init(label: Text(titleKey), destination: destination(), value: nil)
    }
    public init<S: StringProtocol>(
        _ title: S, isActive: Binding<Bool>, @ViewBuilder destination: () -> Destination
    ) {
        self.init(label: Text(title), destination: destination(), value: nil)
    }
    public init<V: Hashable>(_ titleKey: LocalizedStringKey, destination: Destination, tag: V, selection: Binding<V?>) {
        self.init(label: Text(titleKey), destination: destination, value: nil)
    }
    public init<S: StringProtocol, V: Hashable>(
        _ title: S, destination: Destination, tag: V, selection: Binding<V?>
    ) {
        self.init(label: Text(title), destination: destination, value: nil)
    }
    public init<V: Hashable>(
        _ titleKey: LocalizedStringKey, tag: V, selection: Binding<V?>, @ViewBuilder destination: () -> Destination
    ) {
        self.init(label: Text(titleKey), destination: destination(), value: nil)
    }
    public init<S: StringProtocol, V: Hashable>(
        _ title: S, tag: V, selection: Binding<V?>, @ViewBuilder destination: () -> Destination
    ) {
        self.init(label: Text(title), destination: destination(), value: nil)
    }
}
extension NavigationLink {
    public init(destination: Destination, isActive: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self.init(label: label(), destination: destination, value: nil)
    }
    public init(isActive: Binding<Bool>, @ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) {
        self.init(label: label(), destination: destination(), value: nil)
    }
    public init<V: Hashable>(
        destination: Destination, tag: V, selection: Binding<V?>, @ViewBuilder label: () -> Label
    ) {
        self.init(label: label(), destination: destination, value: nil)
    }
    public init<V: Hashable>(
        tag: V, selection: Binding<V?>, @ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label
    ) {
        self.init(label: label(), destination: destination(), value: nil)
    }
}

// MARK: Toolbar

public struct TupleCustomizableToolbarContent: CustomizableToolbarContent, ToolbarPrimitive {
    let parts: [any ToolbarContent]
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        var entries: [ToolbarEntry] = []
        for (index, part) in parts.enumerated() {
            entries += context.child("\(index)").toolbarEntries(part, ofSidebar: ofSidebar)
        }
        return entries
    }
}
extension ToolbarContentBuilder {
    public static func buildBlock<C0: ToolbarContent, C1: ToolbarContent>(_ c0: C0, _ c1: C1)
        -> some ToolbarContent
    {
        TupleToolbarContent(parts: [c0, c1])
    }
    public static func buildBlock<C0: CustomizableToolbarContent, C1: CustomizableToolbarContent>(
        _ c0: C0, _ c1: C1
    ) -> some CustomizableToolbarContent {
        TupleCustomizableToolbarContent(parts: [c0, c1])
    }
    public static func buildBlock<C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent>(
        _ c0: C0, _ c1: C1, _ c2: C2
    ) -> some ToolbarContent {
        TupleToolbarContent(parts: [c0, c1, c2])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2) -> some CustomizableToolbarContent {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2])
    }
    public static func buildBlock<C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent, C3: ToolbarContent>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3
    ) -> some ToolbarContent {
        TupleToolbarContent(parts: [c0, c1, c2, c3])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent,
        C3: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3) -> some CustomizableToolbarContent {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2, c3])
    }
    public static func buildBlock<
        C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent, C3: ToolbarContent, C4: ToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4) -> some ToolbarContent {
        TupleToolbarContent(parts: [c0, c1, c2, c3, c4])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent,
        C3: CustomizableToolbarContent, C4: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4) -> some CustomizableToolbarContent {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2, c3, c4])
    }
    public static func buildBlock<
        C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent, C3: ToolbarContent, C4: ToolbarContent,
        C5: ToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5) -> some ToolbarContent {
        TupleToolbarContent(parts: [c0, c1, c2, c3, c4, c5])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent,
        C3: CustomizableToolbarContent, C4: CustomizableToolbarContent, C5: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5) -> some CustomizableToolbarContent {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2, c3, c4, c5])
    }
    public static func buildBlock<
        C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent, C3: ToolbarContent, C4: ToolbarContent,
        C5: ToolbarContent, C6: ToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6) -> some ToolbarContent {
        TupleToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent,
        C3: CustomizableToolbarContent, C4: CustomizableToolbarContent, C5: CustomizableToolbarContent,
        C6: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6) -> some CustomizableToolbarContent {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6])
    }
    public static func buildBlock<
        C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent, C3: ToolbarContent, C4: ToolbarContent,
        C5: ToolbarContent, C6: ToolbarContent, C7: ToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7)
        -> some ToolbarContent
    {
        TupleToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6, c7])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent,
        C3: CustomizableToolbarContent, C4: CustomizableToolbarContent, C5: CustomizableToolbarContent,
        C6: CustomizableToolbarContent, C7: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7)
        -> some CustomizableToolbarContent
    {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6, c7])
    }
    public static func buildBlock<
        C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent, C3: ToolbarContent, C4: ToolbarContent,
        C5: ToolbarContent, C6: ToolbarContent, C7: ToolbarContent, C8: ToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8)
        -> some ToolbarContent
    {
        TupleToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6, c7, c8])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent,
        C3: CustomizableToolbarContent, C4: CustomizableToolbarContent, C5: CustomizableToolbarContent,
        C6: CustomizableToolbarContent, C7: CustomizableToolbarContent, C8: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8)
        -> some CustomizableToolbarContent
    {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6, c7, c8])
    }
    public static func buildBlock<
        C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent, C3: ToolbarContent, C4: ToolbarContent,
        C5: ToolbarContent, C6: ToolbarContent, C7: ToolbarContent, C8: ToolbarContent, C9: ToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9)
        -> some ToolbarContent
    {
        TupleToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6, c7, c8, c9])
    }
    public static func buildBlock<
        C0: CustomizableToolbarContent, C1: CustomizableToolbarContent, C2: CustomizableToolbarContent,
        C3: CustomizableToolbarContent, C4: CustomizableToolbarContent, C5: CustomizableToolbarContent,
        C6: CustomizableToolbarContent, C7: CustomizableToolbarContent, C8: CustomizableToolbarContent,
        C9: CustomizableToolbarContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9)
        -> some CustomizableToolbarContent
    {
        TupleCustomizableToolbarContent(parts: [c0, c1, c2, c3, c4, c5, c6, c7, c8, c9])
    }
}
extension ToolbarItemGroup {
    public init<C: View, L: View>(
        placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> C, @ViewBuilder label: () -> L
    ) where Content == LabeledToolbarItemGroupContent<C, L> {
        self.init(placement: placement) { LabeledToolbarItemGroupContent<C, L>() }
    }
}
extension ToolbarItemPlacement {
    public init<T: Hashable>(id: T) {
        self = .automatic
    }
}
extension ToolbarTitleMenu where Content == EmptyView {
    public init() {}
}
extension UnifiedWindowToolbarStyle {
    public init(showsTitle: Bool) {}
}
extension UnifiedCompactWindowToolbarStyle {
    public init(showsTitle: Bool) {}
}
extension DefaultToolbarItem {
    public init(kind: ToolbarDefaultItemKind, placement: ToolbarItemPlacement = .automatic) {}
}
extension SearchFieldPlacement {
    public static let toolbar = SearchFieldPlacement()
    public static let toolbarPrincipal = SearchFieldPlacement()
}
extension TabViewCustomization.TabCustomization {
    public var sidebarVisibility: Visibility {
        get { .automatic }
        set {}
    }
}
extension TabViewCustomization.SectionCustomization {
    public var tabOrder: [String]? {
        get { nil }
        set {}
    }
    public mutating func resetTabOrder() { tabOrder = nil }
}

// MARK: Tabs

extension ForEach: TabContent where Content: TabContent {
    public typealias TabValue = Content.TabValue
    public typealias Body = ForEach<Data, ID, Content>
    public var body: ForEach<Data, ID, Content> { self }
    @_disfavoredOverload public init<V>(
        _ data: Data, id: KeyPath<Data.Element, ID>, @TabContentBuilder<V> content: @escaping (Data.Element) -> Content
    ) where V == Content.TabValue {
        self.init(data: data, id: { $0[keyPath: id] }, content: content)
    }
    @_disfavoredOverload public init<V>(
        _ data: Data, id: KeyPath<Data.Element, ID>, @TabContentBuilder<V?> content: @escaping (Data.Element) -> Content
    ) where V: Hashable, Content.TabValue == V? {
        self.init(data: data, id: { $0[keyPath: id] }, content: content)
    }
}
extension ForEach where ID == Data.Element.ID, Content: TabContent, Data.Element: Identifiable {
    @_disfavoredOverload public init<V>(
        _ data: Data, @TabContentBuilder<V> content: @escaping (Data.Element) -> Content
    ) where V == Content.TabValue {
        self.init(data: data, id: { $0.id }, content: content)
    }
    @_disfavoredOverload public init<V>(
        _ data: Data, @TabContentBuilder<V?> content: @escaping (Data.Element) -> Content
    ) where V: Hashable, Content.TabValue == V? {
        self.init(data: data, id: { $0.id }, content: content)
    }
}
extension ForEach where Data == Range<Int>, ID == Int, Content: TabContent {
    @_disfavoredOverload public init<V>(
        _ data: Range<Int>, @TabContentBuilder<V> content: @escaping (Int) -> Content
    ) where V == Content.TabValue {
        self.init(data: data, id: { $0 }, content: content)
    }
    @_disfavoredOverload public init<V>(
        _ data: Range<Int>, @TabContentBuilder<V?> content: @escaping (Int) -> Content
    ) where V: Hashable, Content.TabValue == V? {
        self.init(data: data, id: { $0 }, content: content)
    }
}
extension Group: TabContent where Content: TabContent {
    public typealias TabValue = Content.TabValue
    public typealias Body = Group<Content>
    public var body: Group<Content> { self }
    @_disfavoredOverload public init<V>(@TabContentBuilder<V> content: () -> Content) where V == Content.TabValue {
        self = Group._make(content())
    }
    @_disfavoredOverload public init<V>(@TabContentBuilder<V?> content: () -> Content)
    where V: Hashable, Content.TabValue == V? {
        self = Group._make(content())
    }
}
extension TabContent {
    public func draggable<T: Transferable>(_ payload: @escaping () -> T) -> some TabContent<TabValue> { self }
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping ([T]) -> Void
    ) -> some TabContent<TabValue> { self }
}
public struct TabSection<Header, Content, Footer, SelectionValue> {
    let content: Content
    let header: Header
    let footer: Footer
}
public struct _TabSectionBody<Header, Content, Footer, SelectionValue> {
    let content: Content
}
extension _TabSectionBody: View where Content: View {
    public var body: Content { content }
}
extension TabSection: View
where Header: View, Content: TabContent, Footer: View, SelectionValue == Content.TabValue {
    public typealias Body = _TabSectionBody<Header, Content, Footer, SelectionValue>
    public var body: Body { _TabSectionBody<Header, Content, Footer, SelectionValue>(content: content) }
}
extension TabSection: TabContent
where Header: View, Content: TabContent, Footer: View, SelectionValue == Content.TabValue {
    public typealias TabValue = Content.TabValue
}
extension TabSection where Content: TabContent, SelectionValue: Hashable {
    public init(
        @TabContentBuilder<SelectionValue> content: () -> Content, @ViewBuilder header: () -> Header
    ) where Header: View, Footer == EmptyView {
        self.init(content: content(), header: header(), footer: EmptyView())
    }
    @_disfavoredOverload public init<V: Hashable>(
        @TabContentBuilder<V?> content: () -> Content, @ViewBuilder header: () -> Header
    ) where Header: View, Footer == EmptyView, SelectionValue == V? {
        self.init(content: content(), header: header(), footer: EmptyView())
    }
}
extension TabSection where Header == EmptyView, Footer == EmptyView, SelectionValue: Hashable {
    public init(@TabContentBuilder<SelectionValue> content: () -> Content) where Content: TabContent {
        self.init(content: content(), header: EmptyView(), footer: EmptyView())
    }
    @_disfavoredOverload public init<V: Hashable>(@TabContentBuilder<V?> content: () -> Content)
    where Content: TabContent, SelectionValue == V? {
        self.init(content: content(), header: EmptyView(), footer: EmptyView())
    }
}
extension TabSection where Header == Text, Footer == EmptyView, SelectionValue: Hashable {
    public init(_ titleKey: LocalizedStringKey, @TabContentBuilder<SelectionValue> content: () -> Content)
    where Content: TabContent {
        self.init(content: content(), header: Text(titleKey), footer: EmptyView())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @TabContentBuilder<SelectionValue> content: () -> Content
    ) where Content: TabContent {
        self.init(content: content(), header: Text(titleResource), footer: EmptyView())
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, @TabContentBuilder<SelectionValue> content: () -> Content
    ) where Content: TabContent {
        let text = Text(String(title))
        self.init(content: content(), header: text, footer: EmptyView())
    }
    @_disfavoredOverload public init<V: Hashable>(
        _ titleKey: LocalizedStringKey, @TabContentBuilder<V?> content: () -> Content
    ) where Content: TabContent, SelectionValue == V? {
        self.init(content: content(), header: Text(titleKey), footer: EmptyView())
    }
    @_disfavoredOverload public init<V: Hashable>(
        _ titleResource: LocalizedStringResource, @TabContentBuilder<V?> content: () -> Content
    ) where Content: TabContent, SelectionValue == V? {
        self.init(content: content(), header: Text(titleResource), footer: EmptyView())
    }
    @_disfavoredOverload public init<V: Hashable, S: StringProtocol>(
        _ title: S, @TabContentBuilder<V?> content: () -> Content
    ) where Content: TabContent, SelectionValue == V? {
        let text = Text(String(title))
        self.init(content: content(), header: text, footer: EmptyView())
    }
}
