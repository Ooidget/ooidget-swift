import Foundation

/// Content that may be longer than its place: clipped to it and moved by the wheel.
final class ScrollNode: Wrapper {
    let id: String
    let axis: Axis
    init(id: String, axis: Axis, _ content: Node) {
        self.id = id
        self.axis = axis
        super.init(content)
    }

    private func inner(_ size: Proposal, _ measure: TextMeasuring) -> CGSize {
        content.size(Proposal(axis, along: nil, across: size.across(axis)), measure)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = inner(proposal, measure)
        let along = proposal.along(axis).map { $0.isFinite ? $0 : .infinity } ?? inner.along(axis)
        let across = inner.across(axis)
        return axis == .vertical
            ? CGSize(width: proposal.width.map { $0.isFinite ? $0 : across } ?? across, height: along)
            : CGSize(width: along, height: across)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let inner = inner(Proposal(rect.size), canvas.measure)
        let length = inner.along(axis)
        let furthest = max(0, length - rect.size.along(axis))
        let interaction = canvas.interaction
        let stored = interaction.scrolls[id] ?? .zero
        let offset = min(max(Double(axis == .vertical ? stored.y : stored.x), 0), furthest)
        let origin =
            axis == .vertical
            ? CGPoint(x: rect.minX, y: rect.minY - offset) : CGPoint(x: rect.minX - offset, y: rect.minY)
        let size =
            axis == .vertical
            ? CGSize(width: Double(rect.width), height: length) : CGSize(width: length, height: Double(rect.height))
        let id = id
        let axis = axis
        // (before the content's regions: they lie over it)
        canvas.region(id, rect) {
            $0.scroll = { dx, dy in
                // (a wheel's notch moves forty points; + is up, so toward the start)
                let moved = min(max(offset - 40 * (axis == .vertical ? dy : -dx), 0), furthest)
                guard moved != offset else { return false }
                interaction.scrolls[id] = axis == .vertical ? CGPoint(x: 0, y: moved) : CGPoint(x: moved, y: 0)
                interaction.changed()
                return true
            }
        }
        canvas.clipped(rect) { canvas in content.place(CGRect(origin: origin, size: size), &canvas) }
    }
}

public struct ScrollIndicatorVisibility: Sendable {
    public static let never = ScrollIndicatorVisibility()
    public static let hidden = ScrollIndicatorVisibility()
}

public struct ScrollView<Content: View>: Primitive {
    let axis: Axis
    let content: Content
    public init(_ axes: Axis.Set = .vertical, @ViewBuilder content: () -> Content) {
        axis = axes.contains(.vertical) ? .vertical : .horizontal
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("scroll")
        inner.environment.stackAxis = axis
        let parts = inner.resolve(content)
        return [
            ScrollNode(
                id: context.path, axis: axis, StackNode(axis: axis, spacing: 8, alignment: .center, children: parts))
        ]
    }
}
