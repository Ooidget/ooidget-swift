/// A row or a column. Space goes to the least flexible children first, each offered an equal share of what is left.
final class StackNode: Node {
    let axis: Axis
    let spacing: Double
    let alignment: Alignment
    let children: [Node]
    private var arranged: [(proposal: [Double?], sizes: [CGSize])] = []

    init(axis: Axis, spacing: Double, alignment: Alignment, children: [Node]) {
        self.axis = axis
        self.spacing = spacing
        self.alignment = alignment
        self.children = children
    }

    private var gaps: Double { spacing * Double(max(children.count - 1, 0)) }

    private func sizes(_ proposal: Proposal, _ measure: TextMeasuring) -> [CGSize] {
        let key = [proposal.width, proposal.height]
        if let known = arranged.first(where: { $0.proposal == key }) { return known.sizes }
        let sizes: [CGSize]
        if let length = proposal.along(axis), length.isFinite {
            sizes = share(length - gaps, proposal.across(axis), measure)
        } else {
            let each = Proposal(axis, along: proposal.along(axis), across: proposal.across(axis))
            sizes = children.map { $0.size(each, measure) }
        }
        arranged.append((key, sizes))
        return sizes
    }

    private func share(_ length: Double, _ across: Double?, _ measure: TextMeasuring) -> [CGSize] {
        let flexibility = children.map { child in
            let most = child.size(Proposal(axis, along: .infinity, across: across), measure).along(axis)
            let least = child.size(Proposal(axis, along: 0, across: across), measure).along(axis)
            return (least: least, spread: most - least)
        }
        let order = children.indices.sorted {
            children[$0].priority != children[$1].priority
                ? children[$0].priority > children[$1].priority : flexibility[$0].spread < flexibility[$1].spread
        }
        var sizes = [CGSize](repeating: .zero, count: children.count)
        var left = length
        // (those not yet placed keep at least their least)
        var reserved = flexibility.reduce(0) { $0 + $1.least }
        for (done, index) in order.enumerated() {
            reserved -= flexibility[index].least
            let waiting = order[done...].filter { children[$0].priority == children[index].priority }.count
            let offer = max(0, min(left / Double(waiting), left - reserved))
            sizes[index] = children[index].size(
                Proposal(axis, along: max(offer, flexibility[index].least), across: across), measure)
            left -= sizes[index].along(axis)
        }
        return sizes
    }

    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let sizes = sizes(proposal, measure)
        let along = sizes.reduce(gaps) { $0 + $1.along(axis) }
        let across = sizes.reduce(0) { max($0, $1.across(axis)) }
        return axis == .horizontal ? CGSize(width: along, height: across) : CGSize(width: across, height: along)
    }

    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        let sizes = sizes(Proposal(width: Double(rect.width), height: Double(rect.height)), scene.measure)
        let baselines = zip(children, sizes).map { $0.baseline($1, scene.measure) }
        let deepest = baselines.max() ?? 0
        var at = Double(axis == .horizontal ? rect.minX : rect.minY)
        for (index, child) in children.enumerated() {
            let size = sizes[index]
            let free = rect.size.across(axis) - size.across(axis)
            let shift: Double
            if axis == .horizontal, alignment.vertical == .firstTextBaseline {
                shift = deepest - baselines[index]
            } else {
                shift = free * fraction
            }
            let origin =
                axis == .horizontal
                ? CGPoint(x: at, y: Double(rect.minY) + shift) : CGPoint(x: Double(rect.minX) + shift, y: at)
            child.place(CGRect(origin: origin, size: size), &scene)
            at += size.along(axis) + spacing
        }
    }

    private var fraction: Double {
        if axis == .horizontal {
            return alignment.vertical == .top ? 0 : alignment.vertical == .bottom ? 1 : 0.5
        }
        return alignment.horizontal == .leading ? 0 : alignment.horizontal == .trailing ? 1 : 0.5
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let sizes = sizes(Proposal(width: Double(size.width), height: Double(size.height)), measure)
        guard let first = children.first else { return Double(size.height) }
        return first.baseline(sizes[0], measure)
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
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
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
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = Proposal(
            width: proposal.width.map { max(0, $0 - leading - trailing) },
            height: proposal.height.map { max(0, $0 - top - bottom) })
        let size = content.size(inner, measure)
        return CGSize(width: Double(size.width) + leading + trailing, height: Double(size.height) + top + bottom)
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        content.place(
            CGRect(
                x: Double(rect.minX) + leading, y: Double(rect.minY) + top,
                width: max(0, Double(rect.width) - leading - trailing),
                height: max(0, Double(rect.height) - top - bottom)), &scene)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = CGSize(
            width: Double(size.width) - leading - trailing, height: Double(size.height) - top - bottom)
        return top + content.baseline(inner, measure)
    }
}

/// SwiftUI's `frame`: a fixed length in a dimension, or limits the proposal is held within.
final class FrameNode: Wrapper {
    struct Limit {
        var fixed: Double?
        var most: Double?

        func offer(_ proposed: Double?) -> Double? {
            if let fixed { return fixed }
            guard let most else { return proposed }
            return proposed.map { min($0, most) }
        }
        func result(_ proposed: Double?, _ content: Double) -> Double {
            if let fixed { return fixed }
            guard let most, let proposed else { return content }
            // (a maximum makes the frame as large as it is offered, up to that)
            return max(content, min(proposed, most))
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
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = content.size(
            Proposal(width: width.offer(proposal.width), height: height.offer(proposal.height)), measure)
        return CGSize(
            width: width.result(proposal.width, Double(inner.width)),
            height: height.result(proposal.height, Double(inner.height)))
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        let inner = content.size(Proposal(width: Double(rect.width), height: Double(rect.height)), scene.measure)
        let x = alignment.horizontal == .leading ? 0 : alignment.horizontal == .trailing ? 1 : 0.5
        let y = alignment.vertical == .top ? 0 : alignment.vertical == .bottom ? 1 : 0.5
        content.place(
            CGRect(
                x: Double(rect.minX) + Double(rect.width - inner.width) * x,
                y: Double(rect.minY) + Double(rect.height - inner.height) * y, width: Double(inner.width),
                height: Double(inner.height)), &scene)
    }
}

/// The ideal size, whatever is offered.
final class FixedNode: Wrapper {
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        content.size(Proposal(width: nil, height: nil), measure)
    }
}

/// A shape painted behind the content, at its size.
final class BackgroundNode: Wrapper {
    let color: Color
    let radius: Double
    init(_ content: Node, color: Color, radius: Double) {
        self.color = color
        self.radius = radius
        super.init(content)
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        scene.fill(rect, color, radius: radius)
        content.place(rect, &scene)
    }
}
