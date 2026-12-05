/// A proposed size; nil in a dimension asks for the ideal one.
struct Proposal {
    var width: Double?
    var height: Double?

    func along(_ axis: Axis) -> Double? { axis == .horizontal ? width : height }
    func across(_ axis: Axis) -> Double? { axis == .horizontal ? height : width }
    init(width: Double?, height: Double?) {
        self.width = width
        self.height = height
    }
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
    func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { .zero }
    func place(_ rect: CGRect, _ scene: inout RenderedScene) {}
    /// From the node's top to its first text's baseline, at a size; its bottom when it has no text.
    func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { Double(size.height) }
    /// Higher takes space first in a stack.
    var priority: Double { 0 }
}

/// A node around one other, which it sizes and places as itself unless a subclass says otherwise.
class Wrapper: Node {
    let content: Node
    init(_ content: Node) { self.content = content }
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { content.size(proposal, measure) }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) { content.place(rect, &scene) }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { content.baseline(size, measure) }
    override var priority: Double { content.priority }
}
