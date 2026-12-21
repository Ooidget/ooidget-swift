@_exported public import Foundation

/// A piece of interface, as SwiftUI's: its body says what it is made of.
@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder var body: Body { get }
}

extension Never: View {
    public var body: Never { fatalError("Never has no body") }
}

/// A view this module makes nodes of itself, rather than through a body.
protocol Primitive: View where Body == Never {
    func nodes(_ context: Context) -> [Node]
}

extension Primitive {
    public var body: Never { fatalError("\(Self.self) is drawn by the adapter and has no body") }
}

@resultBuilder @MainActor public struct ViewBuilder {
    public static func buildExpression<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock() -> EmptyContent { EmptyContent() }
    public static func buildBlock<Content>(_ content: Content) -> Content { content }
    // (Apple's own shape: one overload for each count to ten. A pack of any length is far slower to solve in a long body)
    public static func buildBlock<C0: View, C1: View>(_ c0: C0, _ c1: C1) -> TupleView<(C0, C1)> {
        TupleView((c0, c1), parts: [c0, c1])
    }
    public static func buildBlock<C0: View, C1: View, C2: View>(_ c0: C0, _ c1: C1, _ c2: C2) -> TupleView<(C0, C1, C2)>
    { TupleView((c0, c1, c2), parts: [c0, c1, c2]) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3)
        -> TupleView<(C0, C1, C2, C3)>
    { TupleView((c0, c1, c2, c3), parts: [c0, c1, c2, c3]) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4
    ) -> TupleView<(C0, C1, C2, C3, C4)> { TupleView((c0, c1, c2, c3, c4), parts: [c0, c1, c2, c3, c4]) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5
    ) -> TupleView<(C0, C1, C2, C3, C4, C5)> { TupleView((c0, c1, c2, c3, c4, c5), parts: [c0, c1, c2, c3, c4, c5]) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6
    ) -> TupleView<(C0, C1, C2, C3, C4, C5, C6)> {
        TupleView((c0, c1, c2, c3, c4, c5, c6), parts: [c0, c1, c2, c3, c4, c5, c6])
    }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View, C7: View>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7
    ) -> TupleView<(C0, C1, C2, C3, C4, C5, C6, C7)> {
        TupleView((c0, c1, c2, c3, c4, c5, c6, c7), parts: [c0, c1, c2, c3, c4, c5, c6, c7])
    }
    public static func buildBlock<
        C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View, C7: View, C8: View
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8) -> TupleView<
        (C0, C1, C2, C3, C4, C5, C6, C7, C8)
    > { TupleView((c0, c1, c2, c3, c4, c5, c6, c7, c8), parts: [c0, c1, c2, c3, c4, c5, c6, c7, c8]) }
    public static func buildBlock<
        C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View, C7: View, C8: View, C9: View
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9) -> TupleView<
        (C0, C1, C2, C3, C4, C5, C6, C7, C8, C9)
    > {
        TupleView(
            (c0, c1, c2, c3, c4, c5, c6, c7, c8, c9), parts: [c0, c1, c2, c3, c4, c5, c6, c7, c8, c9])
    }
    @_disfavoredOverload public static func buildBlock<each Content: View>(_ content: repeat each Content)
        -> TupleView<(repeat each Content)>
    {
        var parts: [any View] = []
        for part in repeat each content { parts.append(part) }
        return TupleView((repeat each content), parts: parts)
    }
    @_disfavoredOverload public static func buildBlock<each Content>(_ content: repeat each Content)
        -> TupleContent<repeat each Content>
    {
        TupleContent((repeat each content))
    }
    public static func buildIf<Content>(_ content: Content?) -> Content? { content }
    public static func buildEither<First, Second>(first: First) -> _ConditionalContent<First, Second> {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<First, Second>(second: Second) -> _ConditionalContent<First, Second> {
        _ConditionalContent(branch: .second(second))
    }
}

/// Several views in a row of a builder; its container lays them out.
public struct TupleView<T>: Primitive {
    public var value: T {
        didSet { parts = nil }
    }
    /// The views of a builder's block, in order where it made them; nil for a value made directly.
    var parts: [any View]?

    public init(_ value: T) {
        self.value = value
        parts = nil
    }
    init(_ value: T, parts: [any View]) {
        self.value = value
        self.parts = parts
    }
    func nodes(_ context: Context) -> [Node] {
        let views = parts ?? Mirror(reflecting: value).children.compactMap { $0.value as? any View }
        return views.enumerated().flatMap { context.child("\($0.offset)").resolve($0.element) }
    }
}

public struct _ConditionalContent<First, Second> {
    enum Branch {
        case first(First)
        case second(Second)
    }
    let branch: Branch
}
extension _ConditionalContent: View where First: View, Second: View {
    public var body: Never { fatalError("_ConditionalContent is drawn by the adapter and has no body") }
}
extension _ConditionalContent: Primitive where First: View, Second: View {
    func nodes(_ context: Context) -> [Node] {
        // (each branch has an identity of its own, so its state does not pass to the other)
        switch branch {
        case .first(let view): context.holding(view, as: "first")
        case .second(let view): context.holding(view, as: "second")
        }
    }
}

extension Optional: View where Wrapped: View {
    public var body: Never { fatalError("Optional is drawn by the adapter and has no body") }
}

extension Optional: Primitive where Wrapped: View {
    func nodes(_ context: Context) -> [Node] { context.holding(map { $0 }, as: "some") }
}

public struct EmptyView: Primitive {
    public init() {}
    func nodes(_ context: Context) -> [Node] { [] }
}

public struct AnyView: Primitive {
    let view: any View
    public init<V: View>(_ view: V) { self.view = view }
    func nodes(_ context: Context) -> [Node] { context.child("any").resolve(view) }
}

/// One view for each element, each keeping its state by the element's id.
@MainActor public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content> {
    public var data: Data
    let id: (Data.Element) -> ID
    public var content: (Data.Element) -> Content
    init(data: Data, id: @escaping (Data.Element) -> ID, content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.id = id
        self.content = content
    }

    /// An element's step in a view's path: its id as it would be written in code (distinct for distinct values of the
    /// usual id types), with no "/" of its own.
    private static func name(_ id: ID) -> String { Context.step(String(reflecting: id)) }

    /// (a Mac's selected sidebar row sets its words semibold, as `tag` has it)
    private func own(_ context: Context, _ id: ID) -> Context {
        guard context.environment.elementsTagViews, context.environment.place == .sidebar,
            let isSelected = context.environment.isSelectedTag
        else { return context }
        return context.with { $0.leastWeight = isSelected(AnyHashable(id)) ? 600 : nil }
    }
}

extension ForEach: View where Content: View {
    public var body: Never { fatalError("ForEach is drawn by the adapter and has no body") }
}
extension ForEach {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content)
    {
        self.data = data
        self.id = { $0[keyPath: id] }
        self.content = content
    }
    init(_ data: Data, id: @escaping (Data.Element) -> ID, content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.id = id
        self.content = content
    }
}
extension ForEach: Primitive where Content: View {
    func nodes(_ context: Context) -> [Node] {
        let inMenu = context.environment.collectsItems
        let graph = context.graph
        var names: [String] = []
        var all: [Node] = []
        /// Where each element's nodes end.
        var ends: [Int] = []
        names.reserveCapacity(data.count)
        ends.reserveCapacity(data.count)
        all.reserveCapacity(data.count)
        for element in data {
            let id = id(element)
            let name = Self.name(id)
            var nodes = context.scrollTargets(own(context.child(name), id).resolve(content(element)), named: name)
            if !inMenu {
                let member = Member(site: context.path, name: name)
                // (in place: no second array for every element)
                for index in nodes.indices { nodes[index] = nodes[index].fading(as: member, graph) }
            }
            if context.environment.elementsTagViews {
                // (a `ForEach` inside this one has given its own; a section is no view to choose)
                nodes = nodes.map {
                    $0 is SectionNode || $0.around(ElementTagNode.self) != nil ? $0 : ElementTagNode($0, tag: id)
                }
            }
            all += nodes
            names.append(name)
            ends.append(all.count)
        }
        if !inMenu {
            let new = graph.holds(context.path, names, by: context.animation)
            if !new.isEmpty {
                var start = 0
                for (name, end) in zip(names, ends) {
                    if new.contains(name) {
                        let nodes = all[start..<end].map { $0 is ElementTagNode ? $0.children[0] : $0 }
                        context.comes(nodes[...], as: Member(site: context.path, name: name))
                    }
                    start = end
                }
            }
        }
        return all
    }
}

extension ForEach where Data == Range<Int>, ID == Int {
    /// A view for each number of a range that does not change.
    public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) {
        self.init(data, id: \.self, content: content)
    }
}

extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID {
    @_disfavoredOverload public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.init(data, id: \.id, content: content)
    }
}

extension ForEach: TableRowContent where Content: TableRowContent {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableRowBody = Never
    @_disfavoredOverload public init<V>(
        _ data: Data, @TableRowBuilder<V> content: @escaping (Data.Element) -> Content
    ) where ID == Data.Element.ID, V == Content.TableRowValue, Data.Element: Identifiable {
        self.init(data: data, id: { $0.id }, content: content)
    }
    @_disfavoredOverload public init<V>(
        _ data: Data, id: KeyPath<Data.Element, ID>, @TableRowBuilder<V> content: @escaping (Data.Element) -> Content
    ) where V == Content.TableRowValue {
        self.init(data: data, id: { $0[keyPath: id] }, content: content)
    }
    @_disfavoredOverload public init<V>(
        _ data: Range<Int>, @TableRowBuilder<V> content: @escaping (Int) -> Content
    ) where Data == Range<Int>, ID == Int, V == Content.TableRowValue {
        self.init(data: data, id: { $0 }, content: content)
    }
    public var _rowValue: Content.TableRowValue? { _allRowValues.first }
    public var _allRowValues: [Content.TableRowValue] { data.flatMap { content($0)._allRowValues } }
}
extension ForEach: DynamicTableRowContent where Content: TableRowContent {}
extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID, Content == TableRow<Data.Element> {
    public init(_ data: Data) {
        self.data = data
        self.id = { $0.id }
        self.content = { TableRow($0) }
    }
}
extension ForEach {
    public init<C, R>(
        _ data: Binding<C>, editActions: EditActions<C>,
        @ViewBuilder content: @escaping (Binding<C.Element>) -> R
    )
    where
        Data == IndexedIdentifierCollection<C, ID>, ID == C.Element.ID, Content == EditableCollectionContent<R, C>,
        C: MutableCollection, C: RandomAccessCollection, C.Element: Identifiable, C.Index: Hashable, R: View
    {
        self.data = IndexedIdentifierCollection(data.wrappedValue, id: { $0.id })
        self.id = { $0.id }
        self.content = { element in
            let index = element.index
            let binding = Binding<C.Element>(
                get: { data.wrappedValue[index] },
                set: { newValue in
                    var whole = data.wrappedValue
                    whole[index] = newValue
                    data.wrappedValue = whole
                })
            return EditableCollectionContent(content: content(binding))
        }
    }
    public init<C, R>(
        _ data: Binding<C>, id: KeyPath<C.Element, ID>, editActions: EditActions<C>,
        @ViewBuilder content: @escaping (Binding<C.Element>) -> R
    )
    where
        Data == IndexedIdentifierCollection<C, ID>, Content == EditableCollectionContent<R, C>,
        C: MutableCollection, C: RandomAccessCollection, C.Index: Hashable, R: View
    {
        self.data = IndexedIdentifierCollection(data.wrappedValue, id: { $0[keyPath: id] })
        self.id = { $0.id }
        self.content = { element in
            let index = element.index
            let binding = Binding<C.Element>(
                get: { data.wrappedValue[index] },
                set: { newValue in
                    var whole = data.wrappedValue
                    whole[index] = newValue
                    data.wrappedValue = whole
                })
            return EditableCollectionContent(content: content(binding))
        }
    }
    public init<C>(
        _ data: Binding<C>, @ViewBuilder content: @escaping (Binding<C.Element>) -> Content
    )
    where
        Data == LazyMapSequence<C.Indices, (C.Index, ID)>, ID == C.Element.ID,
        C: MutableCollection, C: RandomAccessCollection, C.Element: Identifiable, C.Index: Hashable
    {
        self.init(data, id: \.id, content: content)
    }
    public init<C>(
        _ data: Binding<C>, id: KeyPath<C.Element, ID>, @ViewBuilder content: @escaping (Binding<C.Element>) -> Content
    )
    where
        Data == LazyMapSequence<C.Indices, (C.Index, ID)>,
        C: MutableCollection, C: RandomAccessCollection, C.Index: Hashable
    {
        let elementIDs = data.wrappedValue.indices.lazy.map { index in
            (index, data.wrappedValue[index][keyPath: id])
        }
        self.init(
            data: elementIDs, id: { $0.1 },
            content: { element in
                let index = element.0
                let elementBinding = Binding<C.Element>(
                    get: { data.wrappedValue[index] },
                    set: { newValue in
                        var whole = data.wrappedValue
                        whole[index] = newValue
                        data.wrappedValue = whole
                    })
                return content(elementBinding)
            })
    }
}
