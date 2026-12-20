import Foundation

/// A proposed size; nil in a dimension asks for the ideal one.
struct Proposal: Equatable {
    var width: Double?
    var height: Double?

    func along(_ axis: Axis) -> Double? { axis == .horizontal ? width : height }
    func across(_ axis: Axis) -> Double? { axis == .horizontal ? height : width }
    init(width: Double?, height: Double?) {
        self.width = width
        self.height = height
    }
    init(_ size: CGSize) { self.init(width: Double(size.width), height: Double(size.height)) }
    init(_ axis: Axis, along: Double?, across: Double?) {
        self.init(width: axis == .horizontal ? along : across, height: axis == .horizontal ? across : along)
    }
}

extension CGSize {
    func along(_ axis: Axis) -> Double { Double(axis == .horizontal ? width : height) }
    func across(_ axis: Axis) -> Double { Double(axis == .horizontal ? height : width) }
}

/// A node of the laid-out tree: it answers a proposal with a size, then draws itself where it is put.
@MainActor class Node {
    private var sizes: [(Proposal, CGSize)] = []
    /// What `said` and `line` found.
    final var knownGuides: [(key: GuideKey, size: CGSize, at: Double?)] = []
    final var knownLines: [(key: GuideKey, size: CGSize, at: Double)] = []
    /// Nil for nearly every node. A wrapper has what it wraps says.
    var traits: Traits?

    /// `measured`, once for each proposal: containers ask the same again and again.
    /// Only a wrapper that sizes as its content may override this: an override goes round the memory of sizes.
    func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        if let known = sizes.first(where: { $0.0 == proposal }) { return known.1 }
        let size = measured(proposal, measure)
        sizes.append((proposal, size))
        return size
    }
    func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { .zero }
    /// The sizes found hold no more, here or in what the node holds: what they went by beside the offer changed.
    final func forgetSizes() {
        (sizes, knownGuides, knownLines) = ([], [], [])
        forget()
        for child in children { child.forgetSizes() }
    }
    /// For what else a kind of node keeps that goes by the sizes in it.
    func forget() {}
    /// What to share a node's `size` from as it is placed: the size itself, or, where offered that it would be
    /// another (something in it takes what it is offered though it needs less, as a lazy grid), the offer it was
    /// that size for. SwiftUI places with the offer.
    final func offer(giving size: CGSize, _ measure: TextMeasuring) -> Proposal {
        let own = Proposal(size)
        if self.size(own, measure) == size { return own }
        return sizes.last { $0.1 == size }?.0 ?? own
    }
    func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {}
    /// From the node's top to its first text's baseline, at a size. Ask it of a node that `hasBaseline`; see
    /// `firstBaseline`.
    func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { Double(size.height) }
    /// The same to its last text's last: that of the first where there is no more to it than one line.
    func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { baseline(size, measure) }
    /// Where a line of the node is at a size, if an `alignmentGuide` in it says. Ask `line` or `said`,
    /// which remember it (and first `hasGuides`).
    func guide(_ key: GuideKey, _ size: CGSize, _ measure: TextMeasuring) -> Double? { nil }
    /// Whether anything in the node may say where a line of it is.
    var hasGuides: Bool {
        if let seen = seenGuides { return seen }
        let found = children.contains { $0.hasGuides }
        seenGuides = found
        return found
    }
    private var seenGuides: Bool?
    /// Whether text, or something drawn like it, is in the node: a view with none has its bottom for a baseline.
    var hasBaseline: Bool {
        if let seen = seenBaseline { return seen }
        let found = children.contains { $0.hasBaseline }
        seenBaseline = found
        return found
    }
    /// `hasBaseline`, once asked of a node that holds others (stacks in stacks would be asked again and again).
    private var seenBaseline: Bool?
    /// What a stack aligns on: the baseline of the first text in the node, else the node's bottom.
    final func firstBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        hasBaseline ? baseline(size, measure) : Double(size.height)
    }
    /// What the node's `edge` asks for beside a neighbour: none of its own unless it is a text, or a container or
    /// modifier that passes on those of what it holds.
    func spacing(_ edge: Edge) -> [EdgeSpacing] { [.standard] }
    /// Higher takes space first in a stack.
    var priority: Double { 0 }
    var children: [Node] { [] }
    /// The text in it, for names.
    var words: String { children.map(\.words).filter { !$0.isEmpty }.joined(separator: " ") }
    /// This node, or the first of its kind within it.
    final func find<T: Node>(_ type: T.Type) -> T? {
        if let found = self as? T { return found }
        for child in children { if let found = child.find(type) { return found } }
        return nil
    }
}

extension Node {
    /// This node or the nearest of the wrappers it is made of that is of a kind: not what lies beside others in it.
    final func around<T: Node>(_ type: T.Type) -> T? { self as? T ?? (self as? Wrapper)?.content.around(type) }

    /// Every node of a kind within this one (and itself), not looking inside one found.
    final func findAll<T: Node>(_ type: T.Type) -> [T] {
        if let found = self as? T { return [found] }
        return children.flatMap { $0.findAll(type) }
    }
}

/// A node around one other, which it sizes and places as itself unless a subclass says otherwise.
class Wrapper: Node {
    let content: Node
    init(_ content: Node) {
        self.content = content
        super.init()
        traits = content.traits
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { content.size(proposal, measure) }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) { content.place(rect, &canvas) }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { content.baseline(size, measure) }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        content.lastBaseline(size, measure)
    }
    override func guide(_ key: GuideKey, _ size: CGSize, _ measure: TextMeasuring) -> Double? {
        content.said(key, size, measure)
    }
    override func spacing(_ edge: Edge) -> [EdgeSpacing] { content.spacing(edge) }
    override var priority: Double { content.priority }
    override var children: [Node] { [content] }
}

/// A node that draws itself by closures: for the small controls.
final class DrawnNode: Node {
    let sizing: @MainActor (Proposal, TextMeasuring) -> CGSize
    let drawing: @MainActor (CGRect, inout PaintCanvas) -> Void
    /// What it draws is one thing; false for one that places other views.
    let isOne: Bool
    init(
        isOne: Bool = true, _ sizing: @escaping @MainActor (Proposal, TextMeasuring) -> CGSize,
        _ drawing: @escaping @MainActor (CGRect, inout PaintCanvas) -> Void
    ) {
        self.isOne = isOne
        self.sizing = sizing
        self.drawing = drawing
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { sizing(proposal, measure) }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        if isOne { canvas.asOne { drawing(rect, &$0) } } else { drawing(rect, &canvas) }
    }
}

/// A button's like among a menu's contents, or the line between two.
final class ItemNode: Node {
    var item: MenuItem
    init(_ item: MenuItem) { self.item = item }
}

/// A node with something done around its drawing.
final class AroundNode: Wrapper {
    let around: @MainActor (Node, CGRect, inout PaintCanvas) -> Void
    init(_ content: Node, _ around: @escaping @MainActor (Node, CGRect, inout PaintCanvas) -> Void) {
        self.around = around
        super.init(content)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) { around(content, rect, &canvas) }
}
