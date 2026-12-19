import Foundation

/// A row or a column. Space goes to the least flexible children first, each offered an equal share of what is left.
final class StackNode: Node {
    let axis: Axis
    /// What lies between the children; nil where the stack names none, so each pair is as far apart as they ask.
    let spacing: Double?
    let alignment: Alignment
    let parts: [Node]
    /// What moves it, with all that is in it.
    private let mover: Mover?
    override var children: [Node] { parts }

    init(axis: Axis, spacing: Double?, alignment: Alignment, children: [Node], mover: Mover? = nil) {
        self.mover = mover
        self.axis = axis
        self.spacing = spacing
        self.alignment = alignment
        parts = children
    }

    /// The room between each child and the next.
    private lazy var gaps: [Double] = parts.indices.dropLast().map { index in
        if let spacing { return spacing }
        return EdgeSpacing.distance(
            parts[index].spacing(.along(axis, after: true)), parts[index + 1].spacing(.along(axis, after: false)))
    }
    private var gapsTotal: Double { gaps.reduce(0, +) }

    /// Where a child begins in a stack of children at their ideal sizes.
    func start(of index: Int, _ measure: TextMeasuring) -> Double {
        parts[..<index].enumerated().reduce(0) {
            $0 + $1.element.size(Proposal(width: nil, height: nil), measure).along(axis) + gaps[$1.offset]
        }
    }

    private func sizes(_ proposal: Proposal, _ measure: TextMeasuring) -> [CGSize] {
        if let length = proposal.along(axis), length.isFinite {
            return share(length - gapsTotal, proposal.across(axis), measure)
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
        let along = sizes.reduce(gapsTotal) { $0 + $1.along(axis) }
        let across = sizes.reduce(0) { max($0, $1.across(axis)) }
        return axis == .horizontal ? CGSize(width: along, height: across) : CGSize(width: across, height: along)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let mover else { return arrange(rect, &canvas) }
        mover.container(rect, &canvas) { arrange($0, &$1) }
    }

    private func arrange(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let sizes = sizes(offer(giving: rect.size, canvas.measure), canvas.measure)
        let shifts = acrossShifts(sizes, room: rect.size.across(axis), canvas.measure)
        var at = Double(axis == .horizontal ? rect.minX : rect.minY)
        for (index, child) in parts.enumerated() {
            let size = sizes[index]
            let origin =
                axis == .horizontal
                ? CGPoint(x: at, y: Double(rect.minY) + shifts[index])
                : CGPoint(x: Double(rect.minX) + shifts[index], y: at)
            child.place(CGRect(origin: origin, size: size), &canvas)
            at += size.along(axis) + (index < gaps.count ? gaps[index] : 0)
        }
    }

    /// How far each child stands from the start of the stack's other dimension, in `room` of it: by the alignment,
    /// or in a row aligned on first baselines, by those.
    private func acrossShifts(_ sizes: [CGSize], room: Double, _ measure: TextMeasuring) -> [Double] {
        if axis == .horizontal, alignment.vertical == .firstTextBaseline {
            let baselines = zip(parts, sizes).map { $0.firstBaseline($1, measure) }
            let deepest = baselines.max() ?? 0
            return baselines.map { deepest - $0 }
        }
        let unit = axis == .horizontal ? alignment.unit.y : alignment.unit.x
        return sizes.map { (room - $0.across(axis)) * unit }
    }

    /// That of the first child that has one, as it stands; the stack's bottom where none has.
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let sizes = sizes(offer(giving: size, measure), measure)
        guard let first = parts.firstIndex(where: \.hasBaseline) else { return Double(size.height) }
        let own = parts[first].baseline(sizes[first], measure)
        if axis == .horizontal {
            return acrossShifts(sizes, room: size.across(axis), measure)[first] + own
        }
        return sizes[..<first].enumerated().reduce(0) { $0 + $1.element.along(axis) + gaps[$1.offset] } + own
    }

    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        guard !parts.isEmpty else { return [.standard] }
        // (the ends of a stack are those of its first and last child; its sides, all of theirs)
        if edge == .along(axis, after: false) { return parts[0].spacing(edge) }
        if edge == .along(axis, after: true) { return parts[parts.count - 1].spacing(edge) }
        return parts.flatMap { $0.spacing(edge) }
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
    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        parts.isEmpty ? [.standard] : parts.flatMap { $0.spacing(edge) }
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
    override func spacing(_ edge: Edge) -> [EdgeSpacing] { [.zero] }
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
    /// A padded edge has the standard distance: the room is the padding's, not the content's.
    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        let padding = edge == .top ? top : edge == .bottom ? bottom : edge == .leading ? leading : trailing
        return padding > 0 ? [.standard] : content.spacing(edge)
    }
}

/// SwiftUI's `frame`: a fixed length in a dimension, or limits the proposal is held within.
final class FrameNode: Wrapper {
    struct Limit {
        var fixed: Double?
        var least: Double?
        /// What the length is where it is not proposed one.
        var ideal: Double?
        var most: Double?

        func offer(_ proposed: Double?) -> Double? {
            if let fixed { return fixed }
            var offered = proposed ?? ideal
            if let most { offered = offered.map { min($0, most) } }
            if let least { offered = offered.map { max($0, least) } }
            return offered
        }
        var isSet: Bool { fixed != nil || least != nil || ideal != nil || most != nil }
        func result(_ proposed: Double?, _ content: Double) -> Double {
            if let fixed { return fixed }
            var result = proposed == nil ? ideal ?? content : content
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
    /// A frame that sets a dimension, in any way, has the standard distance at the edges across it.
    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        let limit = edge == .top || edge == .bottom ? height : width
        return limit.isSet ? [.standard] : content.spacing(edge)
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

/// SwiftUI's `layoutPriority`: a stack sets room aside for those of lower priority and offers the rest to the highest.
final class PriorityNode: Wrapper {
    let value: Double
    init(_ content: Node, value: Double) {
        self.value = value
        super.init(content)
    }
    override var priority: Double { value }
}

/// SwiftUI's `position`: as large as it is offered, and the content's centre at a point of it.
final class PositionNode: Wrapper {
    let x, y: Double
    init(_ content: Node, x: Double, y: Double) {
        self.x = x
        self.y = y
        super.init(content)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        // (a dimension that is not offered, or offered without end, is the content's own)
        let own = content.size(proposal, measure)
        func taken(_ offered: Double?, _ own: Double) -> Double {
            offered.flatMap { $0.isFinite ? $0 : nil } ?? own
        }
        return CGSize(width: taken(proposal.width, own.width), height: taken(proposal.height, own.height))
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let size = content.size(Proposal(rect.size), canvas.measure)
        content.place(
            CGRect(
                x: Double(rect.minX) + x - Double(size.width) / 2, y: Double(rect.minY) + y - Double(size.height) / 2,
                width: Double(size.width), height: Double(size.height)), &canvas)
    }
}

/// SwiftUI's `aspectRatio` of a view that is not a picture: the largest size of the shape that fits in the offer
/// (`fit`), or the smallest that covers it (`fill`). A ratio of its own is the content's ideal size's.
final class AspectNode: Wrapper {
    let ratio: Double?
    let mode: ContentMode
    init(_ content: Node, ratio: Double?, mode: ContentMode) {
        self.ratio = ratio
        self.mode = mode
        super.init(content)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let ideal = content.size(Proposal(width: nil, height: nil), measure)
        let shape = ratio ?? (ideal.height > 0 && ideal.width > 0 ? Double(ideal.width / ideal.height) : 1)
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        let fitted: CGSize
        switch (width, height) {
        case (nil, nil): fitted = ideal
        case (let width?, nil): fitted = CGSize(width: width, height: width / shape)
        case (nil, let height?): fitted = CGSize(width: height * shape, height: height)
        case (let width?, let height?):
            let across = mode == .fit ? min(width, height * shape) : max(width, height * shape)
            fitted = CGSize(width: across, height: across / shape)
        }
        return content.size(Proposal(fitted), measure)
    }
}
