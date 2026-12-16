import Foundation

/// A row or a column. Space goes to the least flexible children first, each offered an equal share of what is left.
final class StackNode: Node {
    let axis: Axis
    let spacing: Double
    let alignment: Alignment
    let parts: [Node]
    /// What moves it, with all that is in it.
    private let mover: Mover?
    override var children: [Node] { parts }

    init(axis: Axis, spacing: Double, alignment: Alignment, children: [Node], mover: Mover? = nil) {
        self.mover = mover
        self.axis = axis
        self.spacing = spacing
        self.alignment = alignment
        parts = children
    }

    private var gaps: Double { spacing * Double(max(parts.count - 1, 0)) }

    private func sizes(_ proposal: Proposal, _ measure: TextMeasuring) -> [CGSize] {
        if let length = proposal.along(axis), length.isFinite {
            return share(length - gaps, proposal.across(axis), measure)
        }
        let each = Proposal(axis, along: proposal.along(axis), across: proposal.across(axis))
        return parts.map { $0.size(each, measure) }
    }

    private func share(_ length: Double, _ across: Double?, _ measure: TextMeasuring) -> [CGSize] {
        let widest = parts.map { $0.size(Proposal(axis, along: .infinity, across: across), measure) }
        // (where all fit at their widest each has that: an even share would wrap the wider of two for nothing. One that
        // takes more when offered the whole length fills, so its answer to an infinite offer is not its widest)
        let whole = Proposal(axis, along: length, across: across)
        if widest.reduce(0, { $0 + $1.along(axis) }) <= length + 0.5,
            zip(parts, widest).allSatisfy({ $0.size(whole, measure).along(axis) <= $1.along(axis) })
        {
            return widest
        }
        let flexibility = zip(parts, widest).map { child, size in
            let most = size.along(axis)
            let least = child.size(Proposal(axis, along: 0, across: across), measure).along(axis)
            return (least: least, spread: most - least)
        }
        let order = parts.indices.sorted {
            parts[$0].priority != parts[$1].priority
                ? parts[$0].priority > parts[$1].priority : flexibility[$0].spread < flexibility[$1].spread
        }
        var sizes = [CGSize](repeating: .zero, count: parts.count)
        var left = length
        // (those not yet placed keep at least their least)
        var reserved = flexibility.reduce(0) { $0 + $1.least }
        for (done, index) in order.enumerated() {
            reserved -= flexibility[index].least
            let waiting = order[done...].filter { parts[$0].priority == parts[index].priority }.count
            let offer = max(0, min(left / Double(waiting), left - reserved))
            sizes[index] = parts[index].size(
                Proposal(axis, along: max(offer, flexibility[index].least), across: across), measure)
            left -= sizes[index].along(axis)
        }
        return sizes
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let sizes = sizes(proposal, measure)
        let along = sizes.reduce(gaps) { $0 + $1.along(axis) }
        let across = sizes.reduce(0) { max($0, $1.across(axis)) }
        return axis == .horizontal ? CGSize(width: along, height: across) : CGSize(width: across, height: along)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let mover else { return arrange(rect, &canvas) }
        mover.container(rect, &canvas) { arrange($0, &$1) }
    }

    private func arrange(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let sizes = sizes(offer(giving: rect.size, canvas.measure), canvas.measure)
        let baselines = zip(parts, sizes).map { $0.baseline($1, canvas.measure) }
        let deepest = baselines.max() ?? 0
        var at = Double(axis == .horizontal ? rect.minX : rect.minY)
        for (index, child) in parts.enumerated() {
            let size = sizes[index]
            let free = rect.size.across(axis) - size.across(axis)
            var shift = free * (axis == .horizontal ? alignment.unit.y : alignment.unit.x)
            if axis == .horizontal, alignment.vertical == .firstTextBaseline { shift = deepest - baselines[index] }
            let origin =
                axis == .horizontal
                ? CGPoint(x: at, y: Double(rect.minY) + shift) : CGPoint(x: Double(rect.minX) + shift, y: at)
            child.place(CGRect(origin: origin, size: size), &canvas)
            at += size.along(axis) + spacing
        }
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        guard let first = parts.first else { return Double(size.height) }
        return first.baseline(sizes(offer(giving: size, measure), measure)[0], measure)
    }
}

/// Views over one another: the largest's size, each aligned in it.
final class ZStackNode: Node {
    let parts: [Node]
    let alignment: Alignment
    private let mover: Mover?
    override var children: [Node] { parts }
    init(_ parts: [Node], alignment: Alignment, mover: Mover? = nil) {
        self.mover = mover
        self.parts = parts
        self.alignment = alignment
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let sizes = parts.map { $0.size(proposal, measure) }
        return CGSize(width: sizes.map(\.width).max() ?? 0, height: sizes.map(\.height).max() ?? 0)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let mover else { return arrange(rect, &canvas) }
        mover.container(rect, &canvas) { arrange($0, &$1) }
    }
    private func arrange(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        // (each is offered what the stack was, not the size that came of it)
        let offered = offer(giving: rect.size, canvas.measure)
        for part in parts { part.placeAligned(in: rect, alignment, offering: offered, &canvas) }
    }
}

extension Node {
    /// Sized for the rectangle and put in it by an alignment.
    final func placeAligned(
        in rect: CGRect, _ alignment: Alignment, offering offered: Proposal? = nil, _ canvas: inout PaintCanvas
    ) {
        let anchor = UnitPoint(x: alignment.unit.x, y: alignment.unit.y)
        placeAnchored(in: rect, anchor, offering: offered, &canvas)
    }

    /// Sized for an offer (nil: the rectangle's size) and put in the rectangle with `anchor` of the one on `anchor`
    /// of the other.
    final func placeAnchored(
        in rect: CGRect, _ anchor: UnitPoint, offering offered: Proposal? = nil, _ canvas: inout PaintCanvas
    ) {
        let size = size(offered ?? Proposal(rect.size), canvas.measure)
        place(
            CGRect(
                x: Double(rect.minX) + Double(rect.width - size.width) * anchor.x,
                y: Double(rect.minY) + Double(rect.height - size.height) * anchor.y,
                width: Double(size.width), height: Double(size.height)), &canvas)
    }
}

final class SpacerNode: Node {
    let axis: Axis?
    let minLength: Double
    init(axis: Axis?, minLength: Double) {
        self.axis = axis
        self.minLength = minLength
    }
    // (SwiftUI offers a spacer only what its siblings leave)
    override var priority: Double { -1 }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        func length(_ offered: Double?) -> Double {
            guard let offered, offered.isFinite else { return offered == nil ? minLength : .infinity }
            return max(offered, minLength)
        }
        switch axis {
        case .horizontal: return CGSize(width: length(proposal.width), height: 0)
        case .vertical: return CGSize(width: 0, height: length(proposal.height))
        case nil: return CGSize(width: length(proposal.width), height: length(proposal.height))
        }
    }
}

final class PaddingNode: Wrapper {
    let top, leading, bottom, trailing: Double
    init(_ content: Node, edges: Edge.Set, length: Double) {
        top = edges.contains(.top) ? length : 0
        leading = edges.contains(.leading) ? length : 0
        bottom = edges.contains(.bottom) ? length : 0
        trailing = edges.contains(.trailing) ? length : 0
        super.init(content)
    }
    private func inner(_ size: CGSize) -> CGSize {
        CGSize(
            width: max(0, Double(size.width) - leading - trailing),
            height: max(0, Double(size.height) - top - bottom))
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = Proposal(
            width: proposal.width.map { max(0, $0 - leading - trailing) },
            height: proposal.height.map { max(0, $0 - top - bottom) })
        let size = content.size(inner, measure)
        return CGSize(width: Double(size.width) + leading + trailing, height: Double(size.height) + top + bottom)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        content.place(
            CGRect(origin: CGPoint(x: Double(rect.minX) + leading, y: Double(rect.minY) + top), size: inner(rect.size)),
            &canvas)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        top + content.baseline(inner(size), measure)
    }
}

/// SwiftUI's `frame`: a fixed length in a dimension, or limits the proposal is held within.
final class FrameNode: Wrapper {
    struct Limit {
        var fixed: Double?
        var least: Double?
        var most: Double?

        func offer(_ proposed: Double?) -> Double? {
            if let fixed { return fixed }
            var offered = proposed
            if let most { offered = offered.map { min($0, most) } }
            if let least { offered = offered.map { max($0, least) } }
            return offered
        }
        func result(_ proposed: Double?, _ content: Double) -> Double {
            if let fixed { return fixed }
            var result = content
            // (a maximum makes the frame as large as it is offered, up to that)
            if let most, let proposed { result = max(content, min(proposed, most)) }
            if let least { result = max(result, least) }
            return result
        }
    }
    let width, height: Limit
    let alignment: Alignment
    init(_ content: Node, width: Limit, height: Limit, alignment: Alignment) {
        self.width = width
        self.height = height
        self.alignment = alignment
        super.init(content)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = content.size(
            Proposal(width: width.offer(proposal.width), height: height.offer(proposal.height)), measure)
        return CGSize(
            width: width.result(proposal.width, Double(inner.width)),
            height: height.result(proposal.height, Double(inner.height)))
    }
    /// What the content is offered in a frame that came to `size`: its size, or where the frame's offer was another,
    /// what it was offered when the frame was measured.
    private func inner(_ size: CGSize, _ measure: TextMeasuring) -> Proposal {
        let offered = offer(giving: size, measure)
        if offered == Proposal(size) { return offered }
        return Proposal(width: width.offer(offered.width), height: height.offer(offered.height))
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        content.placeAligned(in: rect, alignment, offering: inner(rect.size, canvas.measure), &canvas)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = content.size(inner(size, measure), measure)
        return Double(size.height - inner.height) * alignment.unit.y + content.baseline(inner, measure)
    }
}

/// The ideal size in the dimensions asked for, whatever is offered.
final class FixedNode: Wrapper {
    let horizontal, vertical: Bool
    init(_ content: Node, horizontal: Bool, vertical: Bool) {
        self.horizontal = horizontal
        self.vertical = vertical
        super.init(content)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        content.size(
            Proposal(width: horizontal ? nil : proposal.width, height: vertical ? nil : proposal.height), measure)
    }
}

/// Another node behind the content or over it, at the content's size.
final class LayeredNode: Wrapper {
    let layer: Node
    let above: Bool
    let alignment: Alignment
    init(_ content: Node, _ layer: Node, above: Bool, alignment: Alignment) {
        self.layer = layer
        self.above = above
        self.alignment = alignment
        super.init(content)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        if !above { layer.placeAligned(in: rect, alignment, &canvas) }
        content.place(rect, &canvas)
        if above { layer.placeAligned(in: rect, alignment, &canvas) }
    }
}
