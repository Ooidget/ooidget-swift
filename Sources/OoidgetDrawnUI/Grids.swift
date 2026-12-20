public import Foundation

// The lazy grids (laid out whole, as the lazy stacks) and the grid of rows, as macOS 27.2 lays them out: tango's
// oracle, the `h1_grid*` and `h1_lazy*grid*` cases.

/// The space between two tracks, or two lines, of a grid that names none.
private let defaultSpacing = 8.0

extension Alignment {
    fileprivate var unitPoint: UnitPoint { UnitPoint(x: unit.x, y: unit.y) }
}

// MARK: Lazy grids

public struct GridItem: Sendable, Equatable {
    public enum Size: Sendable, Equatable {
        case fixed(CGFloat)
        case flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity)
        case adaptive(minimum: CGFloat, maximum: CGFloat = .infinity)
    }
    public var size: Size
    public var spacing: CGFloat?
    public var alignment: Alignment?
    public init(_ size: Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {
        self.size = size
        self.spacing = spacing
        self.alignment = alignment
    }
}

/// A column of a vertical grid, or a row of a horizontal one.
struct GridTrack {
    var length: Double
    /// Up to the next track.
    var spacing: Double
    var alignment: Alignment?

    /// The tracks the items make in a room. The fixed ones take theirs first; then each of the others, in order, is
    /// given an equal share of what is left, takes what its limits make of that, and leaves the rest to those after.
    /// An adaptive item makes of its share as many tracks as its minimum allows.
    static func tracks(_ items: [GridItem], in room: Double) -> [GridTrack] {
        var left = room
        var open = 0
        for (index, item) in items.enumerated() {
            if index < items.count - 1 { left -= spacing(item) }
            if case .fixed(let length) = item.size { left -= Double(length) } else { open += 1 }
        }
        var tracks: [GridTrack] = []
        for item in items {
            var track = GridTrack(length: 0, spacing: spacing(item), alignment: item.alignment)
            var count = 1
            switch item.size {
            case .fixed(let length): track.length = Double(length)
            case .flexible(let least, let most):
                track.length = max(Double(least), min(left / Double(open), Double(most)))
                left -= track.length
                open -= 1
            case .adaptive(let least, let most):
                let share = max(0, left / Double(open))
                let step = max(Double(least) + track.spacing, 1)
                count = max(1, Int(((share + track.spacing) / step).rounded(.down)))
                let each = (share - Double(count - 1) * track.spacing) / Double(count)
                track.length = max(0, min(each, Double(most)))
                left -= track.length * Double(count) + track.spacing * Double(count - 1)
                open -= 1
            }
            tracks += Array(repeating: track, count: count)
        }
        return tracks
    }

    private static func spacing(_ item: GridItem) -> Double { item.spacing.map { Double($0) } ?? defaultSpacing }

    static func total(_ tracks: [GridTrack]) -> Double {
        tracks.reduce(0) { $0 + $1.length + $1.spacing } - (tracks.last?.spacing ?? 0)
    }
}

/// Views in lines across tracks: rows across a vertical grid's columns, columns across a horizontal grid's rows.
/// Sections have a header and a footer the grid's whole width (or height), which a scroll view's edges may hold.
final class LazyGridNode: Node {
    /// The one it grows along.
    let axis: Axis
    let items: [GridItem]
    /// Between lines, headers and footers: nil for what their views ask of one another.
    let spacing: Double?
    /// Of the tracks in the grid, of a header or footer, and of a view in a track whose item says nothing.
    let alignment: Alignment
    let pinned: PinnedScrollableViews
    let parts: [Node]
    private let mover: Mover?
    override var children: [Node] { parts }

    init(
        axis: Axis, items: [GridItem], spacing: Double?, alignment: Alignment, pinned: PinnedScrollableViews = [],
        parts: [Node], mover: Mover? = nil
    ) {
        self.axis = axis
        self.items = items
        self.spacing = spacing
        self.alignment = alignment
        self.pinned = pinned
        self.parts = parts
        self.mover = mover
        sections = Self.split(parts)
    }

    /// A header, a line of views or a footer, from `start` along the grid.
    private struct Block {
        var nodes: [Node]
        var start = 0.0
        var length = 0.0
    }
    private struct Run {
        var header: Block?
        var lines: [Block] = []
        var footer: Block?
        var start = 0.0
        var end = 0.0
        var scrollRequests: [Int] = []
    }

    /// The room between its lines where none was said, by how many views a line has.
    private var lineGaps: [Int: [Double]] = [:]

    /// The content as sections: the views between two sections make one with neither header nor footer.
    private let sections: [SectionNode]
    private static func split(_ parts: [Node]) -> [SectionNode] {
        var sections: [SectionNode] = []
        var loose: [Node] = []
        func flush() {
            if !loose.isEmpty { sections.append(SectionNode(header: nil, rows: loose, footer: nil)) }
            loose = []
        }
        for part in parts {
            if let section = part as? SectionNode {
                flush()
                sections.append(section)
            } else {
                loose.append(part)
            }
        }
        flush()
        return sections
    }

    /// The grid's size across: what it is offered or, if larger, what its tracks take. With nothing offered, the
    /// tracks at their least or the first line's views side by side, whichever is wider.
    private func across(_ proposal: Proposal, _ measure: TextMeasuring) -> Double {
        let room = proposal.across(axis).flatMap { $0.isFinite ? $0 : nil }
        let tracks = GridTrack.tracks(items, in: room ?? 0)
        let total = GridTrack.total(tracks)
        if let room { return max(room, total) }
        let first = sections.flatMap(\.rows).prefix(tracks.count)
        let content = zip(first, tracks).reduce(0.0) {
            $0 + $1.0.size(Proposal(width: nil, height: nil), measure).across(axis) + $1.1.spacing
        }
        return max(total, content - (first.isEmpty ? 0 : tracks[first.count - 1].spacing))
    }

    private func runs(_ tracks: [GridTrack], across: Double, _ measure: TextMeasuring) -> (runs: [Run], length: Double)
    {
        var at = 0.0
        var last: [Node] = []
        let known = spacing == nil ? lineGaps[tracks.count] : nil
        var gaps: [Double] = []
        func block(_ nodes: [Node], offered: [Double]) -> Block {
            if !last.isEmpty {
                let gap =
                    spacing ?? known?[gaps.count]
                    ?? EdgeSpacing.distance(
                        last.flatMap { $0.spacing(.along(axis, after: true)) },
                        nodes.flatMap { $0.spacing(.along(axis, after: false)) })
                gaps.append(gap)
                at += gap
            }
            last = nodes
            let length = zip(nodes, offered).reduce(0.0) {
                max($0, $1.0.size(Proposal(axis, along: nil, across: $1.1), measure).along(axis))
            }
            defer { at += length }
            return Block(nodes: nodes, start: at, length: length)
        }
        let lengths = tracks.map(\.length)
        let runs = sections.map { section in
            var run = Run(scrollRequests: section.scrollRequests)
            run.header = section.header.map { block([$0], offered: [across]) }
            run.lines = stride(from: 0, to: section.rows.count, by: max(tracks.count, 1)).map {
                block(Array(section.rows[$0..<min($0 + tracks.count, section.rows.count)]), offered: lengths)
            }
            run.footer = section.footer.map { block([$0], offered: [across]) }
            run.start = (run.header ?? run.lines.first ?? run.footer)?.start ?? at
            run.end = at
            return run
        }
        if spacing == nil { lineGaps[tracks.count] = gaps }
        return (runs, at)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let across = across(proposal, measure)
        let length = runs(GridTrack.tracks(items, in: across), across: across, measure).length
        return axis == .vertical ? CGSize(width: across, height: length) : CGSize(width: length, height: across)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let mover else { return arrange(rect, &canvas) }
        mover.container(rect, &canvas) { arrange($0, &$1) }
    }

    /// The part of the grid that the scroll view around it shows, along the grid.
    private func visible(_ rect: CGRect, _ canvas: PaintCanvas) -> (start: Double, end: Double)? {
        guard !pinned.isEmpty, let scroll = canvas.scrollViews.last(where: { $0.axis == axis }) else { return nil }
        let laid = rect.offsetBy(dx: -canvas.shift.x, dy: -canvas.shift.y)
        let vertical = axis == .vertical
        let start = Double(vertical ? scroll.viewport.minY - laid.minY : scroll.viewport.minX - laid.minX)
        return (start, start + scroll.viewport.size.along(axis))
    }

    private func arrange(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let across = rect.size.across(axis)
        let tracks = GridTrack.tracks(items, in: across)
        let runs = runs(tracks, across: across, canvas.measure).runs
        let visible = visible(rect, canvas)
        let vertical = axis == .vertical
        /// A part of the grid: `start` and `length` along it, `side` and `breadth` across.
        func frame(_ start: Double, _ length: Double, _ side: Double, _ breadth: Double) -> CGRect {
            vertical
                ? CGRect(x: Double(rect.minX) + side, y: Double(rect.minY) + start, width: breadth, height: length)
                : CGRect(x: Double(rect.minX) + start, y: Double(rect.minY) + side, width: length, height: breadth)
        }
        let anchor = alignment.unitPoint
        // (tracks wider than the grid start at its start)
        let first = max(0, across - GridTrack.total(tracks)) * (vertical ? anchor.x : anchor.y)
        for run in runs {
            if !run.scrollRequests.isEmpty {
                canvas.foundScrollTarget(run.scrollRequests, frame(run.start, run.end - run.start, 0, across))
            }
            for line in run.lines {
                var side = first
                for (node, track) in zip(line.nodes, tracks) {
                    node.placeAligned(
                        in: frame(line.start, line.length, side, track.length), track.alignment ?? alignment, &canvas)
                    side += track.length + track.spacing
                }
            }
        }
        // (over the lines, which pass under the ones a scroll view's edge holds)
        for run in runs {
            // (an edge holds one only within its section's lines and the space at each end of them)
            let lines = (run.lines.first?.start ?? run.end, run.lines.last.map { $0.start + $0.length } ?? run.start)
            if let header = run.header {
                var start = header.start
                if let visible, pinned.contains(.sectionHeaders) {
                    start = max(start, min(visible.start, lines.1 - header.length))
                }
                header.nodes[0].placeAligned(in: frame(start, header.length, 0, across), alignment, &canvas)
            }
            if let footer = run.footer {
                var start = footer.start
                if let visible, pinned.contains(.sectionFooters) {
                    start = min(start, max(visible.end - footer.length, lines.0))
                }
                footer.nodes[0].placeAligned(in: frame(start, footer.length, 0, across), alignment, &canvas)
            }
        }
    }
}

public struct LazyVGrid<Content: View>: Primitive {
    let columns: [GridItem]
    let alignment: HorizontalAlignment
    let spacing: CGFloat?
    let pinned: PinnedScrollableViews
    let content: Content
    public init(
        columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = [], @ViewBuilder content: () -> Content
    ) {
        self.columns = columns
        self.alignment = alignment
        self.spacing = spacing
        pinned = pinnedViews
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        [
            LazyGridNode(
                axis: .vertical, items: columns, spacing: spacing.map { Double($0) },
                alignment: Alignment(horizontal: alignment, vertical: .center), pinned: pinned,
                parts: context.with {
                    $0.stackAxis = .vertical
                    $0.elementsTagViews = false
                }.resolve(content), mover: context.placing)
        ]
    }
}

public struct LazyHGrid<Content: View>: Primitive {
    let rows: [GridItem]
    let alignment: VerticalAlignment
    let spacing: CGFloat?
    let pinned: PinnedScrollableViews
    let content: Content
    public init(
        rows: [GridItem], alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews = [], @ViewBuilder content: () -> Content
    ) {
        self.rows = rows
        self.alignment = alignment
        self.spacing = spacing
        pinned = pinnedViews
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        [
            LazyGridNode(
                axis: .horizontal, items: rows, spacing: spacing.map { Double($0) },
                alignment: Alignment(horizontal: .center, vertical: alignment), pinned: pinned,
                parts: context.with {
                    $0.stackAxis = .horizontal
                    $0.elementsTagViews = false
                }.resolve(content), mover: context.placing)
        ]
    }
}

// MARK: The grid of rows

/// A row of a grid: its views are the cells.
public struct GridRow<Content: View>: Primitive {
    let alignment: VerticalAlignment?
    let content: Content
    public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        [GridRowNode(cells: context.resolve(content), alignment: alignment)]
    }
}

final class GridRowNode: Node {
    let cells: [Node]
    let alignment: VerticalAlignment?
    override var children: [Node] { cells }
    init(cells: [Node], alignment: VerticalAlignment?) {
        self.cells = cells
        self.alignment = alignment
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let sizes = cells.map { $0.size(Proposal(width: nil, height: nil), measure) }
        return CGSize(width: sizes.reduce(0) { $0 + $1.width }, height: sizes.map(\.height).max() ?? 0)
    }
}

/// What a view asks of the grid it is a cell of.
struct GridCellTraits {
    var columns: Int?
    var anchor: UnitPoint?
    var columnAlignment: HorizontalAlignment?
    var unsized: Axis.Set = []
}

final class GridCellNode: Wrapper {
    let cell: GridCellTraits
    init(_ content: Node, _ cell: GridCellTraits) {
        self.cell = cell
        super.init(content)
    }
}

extension Node {
    /// What this node and the ones it wraps ask of a grid; the outermost has the say.
    fileprivate var gridCell: GridCellTraits {
        var traits = GridCellTraits()
        var node = self
        while let wrapper = node as? Wrapper {
            if let cell = (wrapper as? GridCellNode)?.cell {
                traits.columns = traits.columns ?? cell.columns
                traits.anchor = traits.anchor ?? cell.anchor
                traits.columnAlignment = traits.columnAlignment ?? cell.columnAlignment
                traits.unsized.formUnion(cell.unsized)
            }
            node = wrapper.content
        }
        return traits
    }
}

extension View {
    private func gridCell(_ traits: GridCellTraits) -> some View {
        wrapped { node, _ in GridCellNode(node, traits) }
    }
    public func gridCellColumns(_ count: Int) -> some View { gridCell(GridCellTraits(columns: count)) }
    public func gridCellAnchor(_ anchor: UnitPoint) -> some View { gridCell(GridCellTraits(anchor: anchor)) }
    public func gridColumnAlignment(_ guide: HorizontalAlignment) -> some View {
        gridCell(GridCellTraits(columnAlignment: guide))
    }
    public func gridCellUnsizedAxes(_ axes: Axis.Set) -> some View { gridCell(GridCellTraits(unsized: axes)) }
}

/// One cell's say in the size of the tracks it is in: `span` of them from `start`.
private struct TrackDemand {
    var start: Int
    var span: Int
    /// The cell's length along the tracks when it is offered this: zero, all there is, or nothing said.
    var length: (Double?) -> Double
}

/// Lengths for `count` tracks in the room there is (nil: each at its ideal). A track is as long as the longest of its
/// cells asks; tracks that can grow share what the others leave. A cell over several tracks lengthens those no cell
/// of one track is in, or all of its own.
private func gridLengths(_ count: Int, room: Double?, gaps: [Double], _ demands: [TrackDemand]) -> [Double] {
    var least = [Double](repeating: 0, count: count)
    var most = [Double](repeating: 0, count: count)
    var held = Set<Int>()
    for demand in demands where demand.span == 1 {
        held.insert(demand.start)
        least[demand.start] = max(least[demand.start], demand.length(room == nil ? nil : 0))
        most[demand.start] = max(most[demand.start], demand.length(room == nil ? nil : .infinity))
    }
    var lengths = most
    if let room {
        var left = room - gaps.reduce(0, +)
        let bounded = (0..<count).filter { most[$0].isFinite }
            .sorted { most[$0] - least[$0] < most[$1] - least[$1] }
        for (done, index) in bounded.enumerated() {
            lengths[index] = max(least[index], min(left / Double(count - done), most[index]))
            left -= lengths[index]
        }
        // (those with no limit have one share each, though one of them must take more than it)
        let share = left / Double(max(count - bounded.count, 1))
        for index in 0..<count where !most[index].isFinite { lengths[index] = max(least[index], share) }
    }
    for demand in demands.sorted(by: { $0.span < $1.span }) where demand.span > 1 {
        let range = demand.start..<demand.start + demand.span
        let needed: Double
        if let room {
            needed = max(demand.length(0), min(demand.length(.infinity), room))
        } else {
            needed = demand.length(nil)
        }
        let have = range.reduce(0) { $0 + lengths[$1] } + gaps[range.dropLast()].reduce(0, +)
        guard needed > have else { continue }
        let empty = range.filter { !held.contains($0) }
        let grown = empty.isEmpty ? Array(range) : empty
        for index in grown { lengths[index] += (needed - have) / Double(grown.count) }
    }
    return lengths
}

/// Rows of cells in columns as wide as their cells ask.
final class GridNode: Node {
    let rows: [Node]
    /// Nil for what the cells ask of one another.
    let horizontal, vertical: Double?
    let alignment: Alignment
    private let mover: Mover?
    override var children: [Node] { rows }

    init(rows: [Node], horizontal: Double?, vertical: Double?, alignment: Alignment, mover: Mover? = nil) {
        self.mover = mover
        self.rows = rows
        self.horizontal = horizontal
        self.vertical = vertical
        self.alignment = alignment
    }

    private struct Cell {
        var node: Node
        var row: Int
        var column: Int
        var span: Int
        var traits: GridCellTraits
    }
    private struct Metrics {
        /// Of each row.
        var cells: [[Cell]]
        var widths: [Double]
        var heights: [Double]
    }

    /// The room between each column and the next, and between each row and the next.
    private lazy var gaps: (across: [Double], down: [Double]) = {
        let (cells, columns) = cells()
        @MainActor func between(_ count: Int, _ said: Double?, _ axis: Axis, _ lies: (Cell) -> Range<Int>) -> [Double] {
            guard count > 1 else { return [] }
            if let said { return [Double](repeating: said, count: count - 1) }
            // (what the cells that end before each line, and those that start after it, ask for)
            var before: [Int: [EdgeSpacing]] = [:]
            var after: [Int: [EdgeSpacing]] = [:]
            for cell in cells {
                let lies = lies(cell)
                before[lies.upperBound, default: []] += cell.node.spacing(.along(axis, after: true))
                after[lies.lowerBound, default: []] += cell.node.spacing(.along(axis, after: false))
            }
            return (1..<count).map { line in
                guard let before = before[line], let after = after[line] else { return defaultSpacing }
                return EdgeSpacing.distance(before, after)
            }
        }
        return (
            between(columns, horizontal, .horizontal) { $0.column..<$0.column + $0.span },
            between(rows.count, vertical, .vertical) { $0.row..<$0.row + 1 }
        )
    }()

    /// The cells with their places. A view that is not a `GridRow` is a row of its own, across every column.
    private func cells() -> (cells: [Cell], columns: Int) {
        var cells: [Cell] = []
        var columns = 1
        for (row, node) in rows.enumerated() {
            var column = 0
            for cell in (node as? GridRowNode)?.cells ?? [] {
                let traits = cell.gridCell
                let span = max(traits.columns ?? 1, 1)
                cells.append(Cell(node: cell, row: row, column: column, span: span, traits: traits))
                column += span
            }
            columns = max(columns, column)
        }
        for (row, node) in rows.enumerated() where !(node is GridRowNode) {
            cells.append(Cell(node: node, row: row, column: 0, span: columns, traits: node.gridCell))
        }
        return (cells, columns)
    }

    private func metrics(_ proposal: Proposal, _ measure: TextMeasuring) -> Metrics {
        let (cells, columns) = cells()
        let finite = { (length: Double?) in length.flatMap { $0.isFinite ? $0 : nil } }
        let across = cells.filter { !$0.traits.unsized.contains(.horizontal) }.map { cell in
            TrackDemand(start: cell.column, span: cell.span) {
                Double(cell.node.size(Proposal(width: $0, height: $0), measure).width)
            }
        }
        let widths = gridLengths(columns, room: finite(proposal.width), gaps: gaps.across, across)
        let down = cells.filter { !$0.traits.unsized.contains(.vertical) }.map { cell in
            let width = self.width(cell, widths)
            return TrackDemand(start: cell.row, span: 1) {
                Double(cell.node.size(Proposal(width: width, height: $0), measure).height)
            }
        }
        var heights = gridLengths(rows.count, room: finite(proposal.height), gaps: gaps.down, down)
        // (cells on a line of theirs may take more than the highest of them)
        var byRow = [[Cell]](repeating: [], count: rows.count)
        for cell in cells { byRow[cell.row].append(cell) }
        for row in rows.indices {
            guard let lined = lined(row, byRow[row], widths, heights[row], measure) else { continue }
            heights[row] = max(heights[row], lined.length)
        }
        return Metrics(cells: byRow, widths: widths, heights: heights)
    }

    /// The cells of a row put on one line, where their sizes alone do not say where it is: those with an anchor of
    /// their own go by that.
    private func lined(
        _ row: Int, _ cells: [Cell], _ widths: [Double], _ height: Double, _ measure: TextMeasuring
    ) -> (shifts: [Int: Double], length: Double)? {
        let own = cells.filter { $0.traits.anchor == nil }
        let key = ((rows[row] as? GridRowNode)?.alignment ?? alignment.vertical).guideKey
        guard !Node.isPlain(key, own.map(\.node)) else { return nil }
        let sizes = own.map { $0.node.size(Proposal(width: width($0, widths), height: height), measure) }
        let (shifts, length) = Node.aligned(own.map(\.node), sizes, on: key, measure)
        // (a row higher than they take has them where the line is in it: at its top, middle or bottom)
        let spare = max(0, height - length) * (key.fraction ?? 0)
        let sized = zip(own, sizes).filter { !$0.0.traits.unsized.contains(.vertical) }
        return (
            Dictionary(zip(own.map(\.column), shifts.map { $0 + spare })) { first, _ in first },
            sized.count == own.count
                ? length : Node.aligned(sized.map(\.0.node), sized.map(\.1), on: key, measure).length
        )
    }

    private func width(_ cell: Cell, _ widths: [Double]) -> Double {
        let columns = cell.column..<cell.column + cell.span
        return widths[columns].reduce(0, +) + gaps.across[columns.dropLast()].reduce(0, +)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let metrics = metrics(proposal, measure)
        return CGSize(
            width: metrics.widths.reduce(0, +) + gaps.across.reduce(0, +),
            height: metrics.heights.reduce(0, +) + gaps.down.reduce(0, +))
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let mover else { return arrange(rect, &canvas) }
        mover.container(rect, &canvas) { arrange($0, &$1) }
    }

    private func arrange(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        for (node, frame) in frames(in: rect, canvas.measure) { node.place(frame, &canvas) }
    }

    /// The cells, and where each goes in a grid of this size and place.
    private func frames(in rect: CGRect, _ measure: TextMeasuring) -> [(Node, CGRect)] {
        let metrics = metrics(offer(giving: rect.size, measure), measure)
        var columnAlignment: [Int: HorizontalAlignment] = [:]
        for cell in metrics.cells.joined() {
            if let guide = cell.traits.columnAlignment { columnAlignment[cell.column] = guide }
        }
        var y = Double(rect.minY)
        var frames: [(Node, CGRect)] = []
        for (index, cells) in metrics.cells.enumerated() {
            let height = metrics.heights[index]
            let lines = lined(index, cells, metrics.widths, height, measure)?.shifts
            let row = rows[index] as? GridRowNode
            for cell in cells {
                let aligned = Alignment(
                    horizontal: row == nil
                        ? alignment.horizontal : columnAlignment[cell.column] ?? alignment.horizontal,
                    vertical: row?.alignment ?? alignment.vertical)
                let x = metrics.widths[..<cell.column].reduce(0, +) + gaps.across[..<cell.column].reduce(0, +)
                let room = CGRect(
                    x: Double(rect.minX) + x, y: y, width: width(cell, metrics.widths), height: height)
                var frame = cell.node.aligned(in: room, aligned, measure)
                if let anchor = cell.traits.anchor {
                    frame.origin = CGPoint(
                        x: Double(room.minX) + Double(room.width - frame.width) * anchor.x,
                        y: Double(room.minY) + Double(room.height - frame.height) * anchor.y)
                } else if let shift = lines?[cell.column] {
                    frame.origin.y = room.minY + CGFloat(shift)
                }
                frames.append((cell.node, frame))
            }
            y += height + (index < gaps.down.count ? gaps.down[index] : 0)
        }
        return frames
    }

    override func guide(_ key: GuideKey, _ size: CGSize, _ measure: TextMeasuring) -> Double? {
        guard key.fraction == nil else { return nil }
        let frames = frames(in: CGRect(origin: .zero, size: size), measure)
        return Node.combined(key, frames.map(\.0), in: frames.map(\.1), measure)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        said(VerticalAlignment.firstTextBaseline.guideKey, size, measure) ?? Double(size.height)
    }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        said(VerticalAlignment.lastTextBaseline.guideKey, size, measure) ?? Double(size.height)
    }
}

public struct Grid<Content: View>: Primitive {
    let alignment: Alignment
    let horizontalSpacing: CGFloat?
    let verticalSpacing: CGFloat?
    let content: Content
    public init(
        alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        grid(alignment, horizontalSpacing, verticalSpacing, content, context)
    }
}

/// Views in rows and columns.
@MainActor func grid(
    _ alignment: Alignment, _ horizontal: CGFloat?, _ vertical: CGFloat?, _ content: any View, _ context: Context
) -> [Node] {
    // (a row in a wrapper would be no row of the grid)
    let rows = context.with { $0.elementsTagViews = false }.resolve(content)
    return [gridNode(rows, alignment, horizontal, vertical, context.placing)]
}

@MainActor func gridNode(
    _ rows: [Node], _ alignment: Alignment, _ horizontal: CGFloat?, _ vertical: CGFloat?, _ mover: Mover?
) -> GridNode {
    GridNode(
        rows: rows, horizontal: horizontal.map { Double($0) },
        vertical: vertical.map { Double($0) }, alignment: alignment, mover: mover)
}
