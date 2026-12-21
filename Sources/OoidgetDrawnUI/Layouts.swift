public import Foundation
import OoidgetAppKit

// `Layout`: an app's own arrangement of views, the stacks and the grid as layouts, and `AnyLayout` over any of them.
// The rules are macOS 27.2's: tango's oracle, the `h1_layout_*` and `h1_passed_layout_*` cases.

/// The size a parent offers a view: a side that is nil is not said.
public struct ProposedViewSize: Equatable, Sendable {
    public var width: CGFloat?
    public var height: CGFloat?
    public init(width: CGFloat?, height: CGFloat?) {
        self.width = width
        self.height = height
    }
    public init(_ size: CGSize) { self.init(width: size.width, height: size.height) }
    init(_ proposal: Proposal) {
        self.init(width: proposal.width.map { CGFloat($0) }, height: proposal.height.map { CGFloat($0) })
    }
    public static let zero = ProposedViewSize(width: 0, height: 0)
    public static let unspecified = ProposedViewSize(width: nil, height: nil)
    public static let infinity = ProposedViewSize(width: .infinity, height: .infinity)
    public func replacingUnspecifiedDimensions(by size: CGSize = CGSize(width: 10, height: 10)) -> CGSize {
        CGSize(width: width ?? size.width, height: height ?? size.height)
    }
    var proposal: Proposal { Proposal(width: width.map { Double($0) }, height: height.map { Double($0) }) }
}

/// How far a view's edges ask to be from a neighbour's.
public struct ViewSpacing: Sendable {
    private var top, leading, bottom, trailing: [EdgeSpacing]

    private init(all edge: EdgeSpacing) { (top, leading, bottom, trailing) = ([edge], [edge], [edge], [edge]) }
    public init() { self.init(all: .standard) }
    public static let zero = ViewSpacing(all: .zero)
    @MainActor init(of node: Node) {
        (top, leading) = (node.spacing(.top), node.spacing(.leading))
        (bottom, trailing) = (node.spacing(.bottom), node.spacing(.trailing))
    }

    subscript(edge: Edge) -> [EdgeSpacing] {
        edge == .top ? top : edge == .leading ? leading : edge == .bottom ? bottom : trailing
    }

    /// What a stack leaves between this view and the one after it.
    public func distance(to next: ViewSpacing, along axis: Axis) -> CGFloat {
        CGFloat(EdgeSpacing.distance(self[.along(axis, after: true)], next[.along(axis, after: false)]))
    }
    /// At these edges, what either asks for.
    public mutating func formUnion(_ other: ViewSpacing, edges: Edge.Set = .all) {
        if edges.contains(.top) { top += other.top }
        if edges.contains(.leading) { leading += other.leading }
        if edges.contains(.bottom) { bottom += other.bottom }
        if edges.contains(.trailing) { trailing += other.trailing }
    }
    public func union(_ other: ViewSpacing, edges: Edge.Set = .all) -> ViewSpacing {
        var both = self
        both.formUnion(other, edges: edges)
        return both
    }
}

/// A value of an app's own that a view carries to the layout it is in (`layoutValue`).
public protocol LayoutValueKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

final class LayoutValueNode: Wrapper {
    let key: ObjectIdentifier
    let value: Any
    init(_ content: Node, key: ObjectIdentifier, value: Any) {
        self.key = key
        self.value = value
        super.init(content)
    }
}

extension View {
    public func layoutValue<K: LayoutValueKey>(key: K.Type, value: K.Value) -> some View {
        wrapped { node, _ in LayoutValueNode(node, key: ObjectIdentifier(key), value: value) }
    }
}

@MainActor final class PlacementBox {
    var frames: [Int: CGRect] = [:]
}

/// One view a layout places.
@MainActor public struct LayoutSubview: @MainActor Equatable {
    let node: Node
    let measure: any TextMeasuring
    let box: PlacementBox
    let index: Int

    public static func == (a: LayoutSubview, b: LayoutSubview) -> Bool { a.node === b.node }

    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { node.size(proposal.proposal, measure) }
    public func dimensions(in proposal: ProposedViewSize) -> ViewDimensions {
        ViewDimensions(sizeThatFits(proposal), of: node, measure)
    }
    public var spacing: ViewSpacing { ViewSpacing(of: node) }
    public var priority: Double { node.priority }
    public subscript<K: LayoutValueKey>(key: K.Type) -> K.Value {
        var node = node
        while let wrapper = node as? Wrapper {
            if let held = wrapper as? LayoutValueNode, held.key == ObjectIdentifier(key) {
                return held.value as? K.Value ?? K.defaultValue
            }
            node = wrapper.content
        }
        return K.defaultValue
    }
    public func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) {
        let size = sizeThatFits(proposal)
        box.frames[index] = CGRect(
            x: position.x - CGFloat(anchor.x) * size.width, y: position.y - CGFloat(anchor.y) * size.height,
            width: size.width, height: size.height)
    }
}

/// The way a language is written.
public enum LayoutDirection: Hashable, CaseIterable, Sendable { case leftToRight, rightToLeft }

/// The views a layout places.
public struct LayoutSubviews: @MainActor Equatable, RandomAccessCollection {
    public typealias Element = LayoutSubview
    public typealias Index = Int
    public typealias Indices = Range<LayoutSubviews.Index>
    public typealias SubSequence = LayoutSubviews
    public typealias Iterator = IndexingIterator<LayoutSubviews>
    /// (nothing here is laid out from the right)
    public var layoutDirection = LayoutDirection.leftToRight
    let items: ArraySlice<LayoutSubview>
    init(_ items: ArraySlice<LayoutSubview>) { self.items = items }
    public var startIndex: Int { items.startIndex }
    public var endIndex: Int { items.endIndex }
    public subscript(position: Int) -> LayoutSubviews.Element { items[position] }
    public subscript(bounds: Range<Int>) -> LayoutSubviews { LayoutSubviews(items[bounds]) }
    public subscript<S: Sequence>(indices: S) -> LayoutSubviews where S.Element == Int {
        LayoutSubviews(indices.map { items[$0] }[...])
    }
    @MainActor public static func == (a: LayoutSubviews, b: LayoutSubviews) -> Bool { a.elementsEqual(b) }
}

/// What a layout is to the views in it.
public struct LayoutProperties: Sendable {
    /// The way a stack goes, which is the one a `Spacer` in it takes and a `Divider` crosses.
    public var stackOrientation: Axis?
    public init() {}
}

@MainActor public protocol Layout: Animatable {
    associatedtype Cache = Void
    typealias Subviews = LayoutSubviews
    static var layoutProperties: LayoutProperties { get }
    func makeCache(subviews: Subviews) -> Cache
    func updateCache(_ cache: inout Cache, subviews: Subviews)
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache)
    func spacing(subviews: Subviews, cache: inout Cache) -> ViewSpacing
    func explicitAlignment(
        of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat?
    func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat?
}

extension Layout where Cache == Void {
    public func makeCache(subviews: Subviews) -> Cache { () }
}

extension Layout {
    public static var layoutProperties: LayoutProperties { LayoutProperties() }
    public func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = makeCache(subviews: subviews) }

    /// All that the views ask for, at each edge.
    public func spacing(subviews: Subviews, cache: inout Cache) -> ViewSpacing {
        guard let first = subviews.first else { return ViewSpacing() }
        return subviews.dropFirst().reduce(first.spacing) { $0.union($1.spacing) }
    }

    /// What the views say of the line, where the layout puts them.
    public func explicitAlignment(
        of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat? {
        passedOn(guide.guideKey, bounds, proposal, subviews, &cache)
    }
    public func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat? {
        passedOn(guide.guideKey, bounds, proposal, subviews, &cache)
    }

    func passedOn(
        _ key: GuideKey, _ bounds: CGRect, _ proposal: ProposedViewSize, _ subviews: Subviews, _ cache: inout Cache
    ) -> CGFloat? {
        guard key.fraction == nil, let first = subviews.first else { return nil }
        placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
        let placed = subviews.filter { $0.box.frames[$0.index] != nil }
        return Node.combined(
            key, placed.map(\.node), in: placed.map { $0.box.frames[$0.index] ?? .zero }, first.measure
        ).map { CGFloat($0) }
    }

    /// The layout as a container of the views it is given.
    public func callAsFunction<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        _LayoutView(layout: self, content: content())
    }
}

private struct _LayoutView<L: Layout, Content: View>: Primitive {
    let layout: L
    let content: Content
    func nodes(_ context: Context) -> [Node] { layout.container(content, context) }
}

/// A layout that is one of the containers here: as a container of views it is that one.
@MainActor private protocol NativeLayout {
    func native(_ content: any View, _ context: Context) -> [Node]
}

extension Layout {
    fileprivate func container(_ content: any View, _ context: Context) -> [Node] {
        if let native = self as? any NativeLayout { return native.native(content, context) }
        let parts = context.with {
            $0.stackAxis = Self.layoutProperties.stackOrientation
            $0.elementsTagViews = false
        }.resolve(content)
        return [LayoutNode(self, parts, context.pass.measure, mover: context.placing)]
    }
}

final class LayoutNode<L: Layout>: Node {
    let layout: L
    let parts: [Node]
    private let measure: any TextMeasuring
    private let mover: Mover?
    /// What the layout keeps, from its first question to its last.
    private var cache: L.Cache?
    override var children: [Node] { parts }
    override func forget() { cache = nil }
    /// `measure`: for what is asked of the layout before it is measured, its spacing.
    init(_ layout: L, _ parts: [Node], _ measure: any TextMeasuring, mover: Mover? = nil) {
        self.layout = layout
        self.parts = parts
        self.measure = measure
        self.mover = mover
    }

    private func asking<T>(
        _ measure: any TextMeasuring, _ box: PlacementBox = PlacementBox(),
        _ ask: (LayoutSubviews, inout L.Cache) -> T
    ) -> T {
        let all = LayoutSubviews(
            parts.enumerated().map { LayoutSubview(node: $1, measure: measure, box: box, index: $0) }[...])
        var own = cache ?? layout.makeCache(subviews: all)
        // (held once, so that a change to it copies nothing)
        cache = nil
        defer { cache = own }
        return ask(all, &own)
    }
    override func measured(_ proposal: Proposal, _ measure: any TextMeasuring) -> CGSize {
        asking(measure) { layout.sizeThatFits(proposal: ProposedViewSize(proposal), subviews: $0, cache: &$1) }
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let mover else { return arrange(rect, &canvas) }
        mover.container(rect, &canvas) { arrange($0, &$1) }
    }
    private func arrange(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let box = PlacementBox()
        let offered = ProposedViewSize(offer(giving: rect.size, canvas.measure))
        asking(canvas.measure, box) {
            // (a layout may keep in its cache what it found for the size it is now placed at)
            _ = layout.sizeThatFits(proposal: offered, subviews: $0, cache: &$1)
            layout.placeSubviews(in: rect, proposal: offered, subviews: $0, cache: &$1)
        }
        for (index, part) in parts.enumerated() {
            if let frame = box.frames[index] { part.place(frame, &canvas) }
        }
    }
    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        guard !parts.isEmpty else { return [.standard] }
        return asking(measure) { layout.spacing(subviews: $0, cache: &$1)[edge] }
    }

    /// (whatever is in it: the layout may say one of its own)
    override var hasGuides: Bool { true }
    override func guide(_ key: GuideKey, _ size: CGSize, _ measure: any TextMeasuring) -> Double? {
        let offered = ProposedViewSize(offer(giving: size, measure))
        let bounds = CGRect(origin: .zero, size: size)
        let said = asking(measure) { all, cache in
            _ = layout.sizeThatFits(proposal: offered, subviews: all, cache: &cache)
            return key.axis == .horizontal
                ? layout.explicitAlignment(
                    of: HorizontalAlignment(key: key), in: bounds, proposal: offered, subviews: all, cache: &cache)
                : layout.explicitAlignment(
                    of: VerticalAlignment(key: key), in: bounds, proposal: offered, subviews: all, cache: &cache)
        }
        return said.map { Double($0) }
    }
    override func baseline(_ size: CGSize, _ measure: any TextMeasuring) -> Double {
        said(VerticalAlignment.firstTextBaseline.guideKey, size, measure) ?? Double(size.height)
    }
    override func lastBaseline(_ size: CGSize, _ measure: any TextMeasuring) -> Double {
        said(VerticalAlignment.lastTextBaseline.guideKey, size, measure) ?? Double(size.height)
    }
}

// MARK: The containers as layouts

/// What a container makes of a layout's views: their sizes and places, for a layout of an app's own that asks one.
@MainActor private protocol PlacingNode: Node {
    func frames(in rect: CGRect, _ measure: any TextMeasuring) -> [CGRect]
}
extension StackNode: PlacingNode {}
extension ZStackNode: PlacingNode {}

extension LayoutSubviews {
    @MainActor fileprivate func size(
        _ proposal: ProposedViewSize, in container: ([Node]) -> any PlacingNode
    ) -> CGSize {
        guard let first else { return .zero }
        return container(map(\.node)).size(proposal.proposal, first.measure)
    }
    @MainActor fileprivate func place(
        in bounds: CGRect, _ proposal: ProposedViewSize, in container: ([Node]) -> any PlacingNode
    ) {
        guard let first else { return }
        let node = container(map(\.node))
        // (it shares out what it was offered, which it remembers the size of)
        _ = node.size(proposal.proposal, first.measure)
        for (view, frame) in zip(self, node.frames(in: bounds, first.measure)) { view.box.frames[view.index] = frame }
    }
}

public struct _HStackLayout {
    public struct Cache {
        public init() {}
    }
}
public struct _VStackLayout {
    public struct Cache {
        public init() {}
    }
}

public struct HStackLayout: Layout, NativeLayout {
    public typealias Cache = _HStackLayout.Cache
    public var alignment: VerticalAlignment
    public var spacing: CGFloat?
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }
    public static var layoutProperties: LayoutProperties {
        var properties = LayoutProperties()
        properties.stackOrientation = .horizontal
        return properties
    }
    private var across: Alignment { Alignment(horizontal: .center, vertical: alignment) }
    private func node(_ parts: [Node]) -> any PlacingNode {
        StackNode(axis: .horizontal, spacing: spacing.map { Double($0) }, alignment: across, children: parts)
    }
    public func makeCache(subviews: Subviews) -> Cache { Cache() }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        subviews.size(proposal, in: node)
    }
    public func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache
    ) {
        subviews.place(in: bounds, proposal, in: node)
    }
    fileprivate func native(_ content: any View, _ context: Context) -> [Node] {
        stack(.horizontal, spacing, across, content, context)
    }
}

public struct VStackLayout: Layout, NativeLayout {
    public typealias Cache = _VStackLayout.Cache
    public var alignment: HorizontalAlignment
    public var spacing: CGFloat?
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }
    public static var layoutProperties: LayoutProperties {
        var properties = LayoutProperties()
        properties.stackOrientation = .vertical
        return properties
    }
    private var across: Alignment { Alignment(horizontal: alignment, vertical: .center) }
    private func node(_ parts: [Node]) -> any PlacingNode {
        StackNode(axis: .vertical, spacing: spacing.map { Double($0) }, alignment: across, children: parts)
    }
    public func makeCache(subviews: Subviews) -> Cache { Cache() }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        subviews.size(proposal, in: node)
    }
    public func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache
    ) {
        subviews.place(in: bounds, proposal, in: node)
    }
    fileprivate func native(_ content: any View, _ context: Context) -> [Node] {
        stack(.vertical, spacing, across, content, context)
    }
}

public struct ZStackLayout: Layout, NativeLayout {
    public typealias Cache = Void
    public var alignment: Alignment
    public init(alignment: Alignment = .center) { self.alignment = alignment }
    private func node(_ parts: [Node]) -> any PlacingNode { ZStackNode(parts, alignment: alignment) }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.size(proposal, in: node)
    }
    public func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        subviews.place(in: bounds, proposal, in: node)
    }
    fileprivate func native(_ content: any View, _ context: Context) -> [Node] {
        overlaid(alignment, content, context)
    }
}

public struct GridLayout: Layout, NativeLayout {
    public struct Cache {
        public init() {}
    }
    public var alignment: Alignment
    public var horizontalSpacing, verticalSpacing: CGFloat?
    public init(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
    }
    public func makeCache(subviews: GridLayout.Subviews) -> GridLayout.Cache { GridLayout.Cache() }
    public func updateCache(_ cache: inout GridLayout.Cache, subviews: GridLayout.Subviews) {
        cache = makeCache(subviews: subviews)
    }
    public func spacing(subviews: GridLayout.Subviews, cache: inout GridLayout.Cache) -> ViewSpacing {
        guard let first = subviews.first else { return ViewSpacing() }
        return subviews.dropFirst().reduce(first.spacing) { $0.union($1.spacing) }
    }
    public func sizeThatFits(
        proposal: ProposedViewSize, subviews: GridLayout.Subviews, cache: inout GridLayout.Cache
    ) -> CGSize {
        guard let first = subviews.first else { return .zero }
        return gridNode(subviews.map(\.node), alignment, horizontalSpacing, verticalSpacing, nil)
            .size(proposal.proposal, first.measure)
    }
    /// (a layout of an app's own that asks the grid has rows, not cells, for views: the rows cannot be placed apart)
    public func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: GridLayout.Subviews,
        cache: inout GridLayout.Cache
    ) {
        _Desktop._report("GridLayout asked by another layout: its views are not placed")
    }
    public func explicitAlignment(
        of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
        subviews: GridLayout.Subviews, cache: inout GridLayout.Cache
    ) -> CGFloat? {
        passedOn(guide.guideKey, bounds, proposal, subviews, &cache)
    }
    public func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
        subviews: GridLayout.Subviews, cache: inout GridLayout.Cache
    ) -> CGFloat? {
        passedOn(guide.guideKey, bounds, proposal, subviews, &cache)
    }
    fileprivate func native(_ content: any View, _ context: Context) -> [Node] {
        grid(alignment, horizontalSpacing, verticalSpacing, content, context)
    }
}

/// Any layout, so that one can be changed for another with the views in it kept.
public struct AnyLayout: Layout, NativeLayout {
    /// That of the layout it stands for.
    public struct Cache { fileprivate var held: Any }
    private let layout: any Layout

    public init<L: Layout>(_ layout: L) { self.layout = (layout as? AnyLayout)?.layout ?? layout }

    private func asking<L: Layout, T>(
        _ layout: L, _ subviews: Subviews, _ cache: inout Cache, _ ask: (L, inout L.Cache) -> T
    ) -> T {
        var own = cache.held as? L.Cache ?? layout.makeCache(subviews: subviews)
        cache.held = ()
        defer { cache.held = own }
        return ask(layout, &own)
    }
    public func makeCache(subviews: Subviews) -> Cache {
        func made<L: Layout>(_ layout: L) -> Cache { Cache(held: layout.makeCache(subviews: subviews)) }
        return made(layout)
    }
    public func updateCache(_ cache: inout Cache, subviews: Subviews) {
        func update<L: Layout>(_ layout: L) {
            asking(layout, subviews, &cache) { $0.updateCache(&$1, subviews: subviews) }
        }
        update(layout)
    }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        func size<L: Layout>(_ layout: L) -> CGSize {
            asking(layout, subviews, &cache) {
                $0.sizeThatFits(proposal: proposal, subviews: subviews, cache: &$1)
            }
        }
        return size(layout)
    }
    public func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache
    ) {
        func place<L: Layout>(_ layout: L) {
            asking(layout, subviews, &cache) {
                $0.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &$1)
            }
        }
        place(layout)
    }
    public func spacing(subviews: Subviews, cache: inout Cache) -> ViewSpacing {
        func spacing<L: Layout>(_ layout: L) -> ViewSpacing {
            asking(layout, subviews, &cache) { $0.spacing(subviews: subviews, cache: &$1) }
        }
        return spacing(layout)
    }
    public func explicitAlignment(
        of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat? {
        func said<L: Layout>(_ layout: L) -> CGFloat? {
            asking(layout, subviews, &cache) {
                $0.explicitAlignment(
                    of: guide, in: bounds, proposal: proposal, subviews: subviews, cache: &$1)
            }
        }
        return said(layout)
    }
    public func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout Cache
    ) -> CGFloat? {
        func said<L: Layout>(_ layout: L) -> CGFloat? {
            asking(layout, subviews, &cache) {
                $0.explicitAlignment(
                    of: guide, in: bounds, proposal: proposal, subviews: subviews, cache: &$1)
            }
        }
        return said(layout)
    }
    fileprivate func native(_ content: any View, _ context: Context) -> [Node] { layout.container(content, context) }
}
