public import Foundation
import OoidgetAppKit

/// What a list's selection is, whatever its type.
struct ListSelection {
    var isSelected: @MainActor (AnyHashable) -> Bool
    /// Whether a tag is of the selection's type.
    var takes: (AnyHashable) -> Bool
    /// These and no others.
    var select: @MainActor ([AnyHashable]) -> Void
    /// Whether more than one may be chosen, and whether none may.
    var allowsSeveral = false
    var allowsNone = true
}

/// Rows, scrolled, of which some may be chosen.
public struct List<SelectionValue: Hashable, Content: View>: Primitive {
    let selection: ListSelection?
    let content: Content

    init(chosen: ListSelection?, @ViewBuilder content: () -> Content) {
        selection = chosen
        self.content = content()
    }
    public init(selection: Binding<SelectionValue?>?, @ViewBuilder content: () -> Content) {
        self.init(chosen: selection.map(Self.one), content: content)
    }
    public init(selection: Binding<Set<SelectionValue>>?, @ViewBuilder content: () -> Content) {
        self.init(chosen: selection.map(Self.several), content: content)
    }
    /// One row is always chosen.
    @_disfavoredOverload
    public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {
        self.init(
            chosen: ListSelection(
                isSelected: { ($0.base as? SelectionValue) == selection.wrappedValue },
                takes: { $0.base is SelectionValue },
                select: { if let value = $0.last?.base as? SelectionValue { selection.wrappedValue = value } },
                allowsNone: false), content: content)
    }

    static func one(_ binding: Binding<SelectionValue?>) -> ListSelection {
        ListSelection(
            isSelected: { ($0.base as? SelectionValue).map { $0 == binding.wrappedValue } ?? false },
            takes: { $0.base is SelectionValue },
            select: { binding.wrappedValue = $0.last?.base as? SelectionValue })
    }
    static func several(_ binding: Binding<Set<SelectionValue>>) -> ListSelection {
        ListSelection(
            isSelected: { ($0.base as? SelectionValue).map { binding.wrappedValue.contains($0) } ?? false },
            takes: { $0.base is SelectionValue },
            select: { binding.wrappedValue = Set($0.compactMap { $0.base as? SelectionValue }) }, allowsSeveral: true)
    }

    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("list")
        let metrics = ListMetrics.of(inner.environment)
        let isSidebar =
            inner.environment.listStyle == .sidebar
            || inner.environment.listStyle == .automatic && inner.environment.place == .sidebar
        inner.environment.place = isSidebar ? .sidebar : .list
        inner.environment.stackAxis = .vertical
        inner.environment.scrolling = ScrollBehavior()
        let container = ContainerSize(Proposal(width: nil, height: nil))
        container.inset = metrics.lead + metrics.trail
        inner.environment.container = container
        inner.environment.isSelectedTag = selection?.isSelected
        inner.environment.elementsTagViews = true
        inner.environment.formColumns = false
        let sections = SectionNode.split(inner.resolve(content))
        let rows = RowsNode(sections: sections, selection: selection, metrics: metrics, context: context)
        let scroll = ScrollNode(
            id: context.path + "/scroll", axis: .vertical, context: context, container: container, rows)
        guard metrics.border > 0 else { return [scroll] }
        let placing = context.placing
        return [
            AroundNode(scroll) { node, rect, canvas in
                node.place(rect, &canvas)
                canvas.border(placing.frame(rect), canvas.pick((0x000000, 0.1), (0xffffff, 0.1)), radius: 0)
            }
        ]
    }
}

extension List where SelectionValue == Never {
    public init(@ViewBuilder content: () -> Content) { self.init(chosen: nil, content: content) }
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, Row> {
        self.init(chosen: nil) { ForEach(data, content: rowContent) }
    }
    public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == ForEach<Data, ID, Row> {
        self.init(chosen: nil) { ForEach(data, id: id, content: rowContent) }
    }
    public init<Row: View>(_ data: Range<Int>, @ViewBuilder rowContent: @escaping (Int) -> Row)
    where Content == ForEach<Range<Int>, Int, Row> {
        self.init(chosen: nil) { ForEach(data, id: \.self, content: rowContent) }
    }
}

// (a row made of data is chosen by its element's id, as a tag of its own would choose it)
extension List {
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, selection: Binding<SelectionValue?>?, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, Row> {
        self.init(selection: selection) { ForEach(data, content: rowContent) }
    }
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, selection: Binding<Set<SelectionValue>>?, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, Row> {
        self.init(selection: selection) { ForEach(data, content: rowContent) }
    }
    public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == ForEach<Data, ID, Row> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }
    public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == ForEach<Data, ID, Row> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }
}

/// Whether the list may select a row.
final class UnselectableNode: Wrapper {}

/// What a list remembers of the person's clicks and drags.
@MainActor final class ListMemory {
    /// The row a shift-click selects from.
    var anchor: AnyHashable?
    var lastClick: (tag: AnyHashable, at: Date)?
    struct Drag {
        /// The region of the row pressed.
        var row: String
        var site: String
        var from: Int
        var start: Double
        /// Where the rows would go, once the pointer has moved far enough to be a drag.
        var to: Int?
    }
    var drag: Drag?
    /// The row pressed of several chosen: it alone is chosen once it is let go without being dragged.
    var alone: AnyHashable?
    /// What a menu was asked for, and where.
    var menu: (tags: [AnyHashable], at: CGPoint)?
}

final class RowsNode: Node {
    private struct Row {
        let node: Node
        let traits: RowTraits
        /// Its tag, if it can be chosen.
        let tag: AnyHashable?
    }
    private let id: String
    private let sections: [(section: SectionNode, rows: [Row])]
    private let rows: [Row]
    private let selection: ListSelection?
    private let environment: EnvironmentValues
    private let metrics: ListMetrics
    private let memory: ListMemory
    private let isOutline: Bool
    /// The last row of each section.
    private let lastRows: Set<Int>
    /// The first row of each tag: an element's rows may share one, and only one of them can move by it.
    private let firstOfTag: Set<Int>
    /// What a row's motion goes by.
    private let mover: Mover

    init(sections: [SectionNode], selection: ListSelection?, metrics: ListMetrics, context: Context) {
        id = context.path
        mover = context.placing
        memory = context.graph.storage(context.path + "/~list", initial: ListMemory()).value
        environment = context.environment
        self.selection = selection
        self.metrics = metrics
        self.sections = sections.map { section in
            (
                section,
                section.rows.map { node in
                    let traits = node.rowTraits
                    // (its list draws the triangle of a group that is a row)
                    traits.group?.isRow = true
                    guard let selection, node.around(UnselectableNode.self) == nil,
                        let tag = node.around(TagNode.self)?.tag ?? node.around(ElementTagNode.self)?.tag,
                        selection.takes(tag)
                    else { return Row(node: node, traits: traits, tag: nil) }
                    return Row(node: node, traits: traits, tag: tag)
                }
            )
        }
        let rows = self.sections.flatMap(\.rows)
        self.rows = rows
        isOutline = rows.contains { $0.traits.group != nil }
        var seen: Set<AnyHashable> = []
        firstOfTag = Set(rows.indices.filter { index in rows[index].tag.map { seen.insert($0).inserted } ?? false })
        var count = 0
        lastRows = Set(
            self.sections.map {
                count += $0.rows.count
                return count - 1
            })
        super.init()
        openMenu(context)
    }
    override var children: [Node] { sections.map(\.section) }

    /// The menu a right click asked for: made as the list is, for what it is made of is kept with the views'.
    private func openMenu(_ context: Context) {
        guard !context.graph.measuring, let asked = memory.menu else { return }
        memory.menu = nil
        guard let items = environment.selectionMenu?.items(context.child("menu"), asked.tags), !items.isEmpty else {
            return
        }
        let interaction = context.interaction
        context.graph.afterRender.append {
            interaction.menu = OpenMenu(items: items, origin: asked.at)
            interaction.changed()
        }
    }

    private enum Part {
        /// A header, the band it is in, and whether it is the list's first.
        case header(Node, CGRect, band: CGRect, isFirst: Bool)
        case footer(Node, CGRect, line: Double?)
        case row(Int, CGRect)
        case target([Int], CGRect)
    }

    /// Where a row's content begins.
    private func lead(_ traits: RowTraits) -> Double {
        metrics.lead + (isOutline ? metrics.outline + metrics.level * Double(traits.level) : 0)
            + Double(traits.insets?.leading ?? 0)
    }
    private func room(_ traits: RowTraits, _ width: Double) -> Double {
        max(0, width - lead(traits) - metrics.trail - Double(traits.insets?.trailing ?? 0))
    }

    private func layout(_ width: Double, _ measure: TextMeasuring) -> (parts: [Part], height: Double) {
        var parts: [Part] = []
        var y = sections.first?.section.header == nil ? metrics.top : metrics.topOfHeader
        var number = 0
        let inner = max(0, width - metrics.lead - metrics.trail)
        let rowHeight = environment.minListRowHeight ?? metrics.rowHeight
        /// Words in a band across the list, as tall as they need.
        func band(_ node: Node, outdent: Double) -> (words: CGRect, band: CGRect) {
            let size = node.size(Proposal(width: inner, height: nil), measure)
            let least = environment.minListHeaderHeight ?? metrics.header
            let height = max(Double(size.height) + (metrics.hasLines ? 2 * ListMetrics.rowPadding : 0), least)
            let top = y + (height - Double(size.height)) / 2
            defer { y += height }
            return (
                CGRect(origin: CGPoint(x: metrics.lead - outdent, y: top), size: size),
                CGRect(x: 0, y: y, width: width, height: height)
            )
        }
        for (index, (section, rows)) in sections.enumerated() {
            if index > 0 { y += section.header == nil ? metrics.betweenHeaderless : metrics.between }
            let start = y
            if let header = section.header {
                let placed = band(header, outdent: metrics.headerOutdent)
                parts.append(.header(header, placed.words, band: placed.band, isFirst: index == 0))
                if index == 0 { y += metrics.underFirstHeader }
            }
            for row in rows {
                let size = row.node.size(Proposal(width: room(row.traits, width), height: nil), measure)
                // (a row's insets make it taller, and its content stays in the middle of it)
                let insets = Double((row.traits.insets?.top ?? 0) + (row.traits.insets?.bottom ?? 0))
                let height = max(Double(size.height) + 2 * ListMetrics.rowPadding + insets, rowHeight)
                parts.append(.row(number, CGRect(x: 0, y: y, width: width, height: height)))
                y += height
                number += 1
            }
            if metrics.showsFooters, let footer = section.footer {
                let placed = band(footer, outdent: 0)
                let isLast = index == sections.count - 1
                parts.append(.footer(footer, placed.words, line: isLast ? nil : Double(placed.band.maxY) - 1))
            }
            if !section.scrollRequests.isEmpty {
                parts.append(
                    .target(section.scrollRequests, CGRect(x: 0, y: start, width: width, height: y - start)))
            }
        }
        return (parts, y + metrics.bottom)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 240
        return CGSize(width: width, height: layout(width, measure).height)
    }

    // MARK: Choosing

    /// The tags of the rows that may be selected, in order.
    private var choices: [AnyHashable] { rows.compactMap(\.tag) }
    private var chosen: [AnyHashable] { selection.map { choices.filter($0.isSelected) } ?? [] }

    /// Where a shifted click or arrow selects from: the row last chosen by hand, unless the app has chosen others since.
    private var anchor: Int? {
        if let anchor = memory.anchor, selection?.isSelected(anchor) == true, let at = choices.firstIndex(of: anchor) {
            return at
        }
        return choices.firstIndex { selection?.isSelected($0) ?? false }
    }

    private func key(_ key: Int, shift: Bool) -> Bool {
        guard let selection else { return false }
        switch key {
        case VirtualKey.up, VirtualKey.down: return step(key == VirtualKey.down ? 1 : -1, shift: shift, selection)
        case VirtualKey.left, VirtualKey.right:
            let row = rows.first { $0.tag.map(selection.isSelected) ?? false }
            guard let group = row?.traits.group, group.isOpen.wrappedValue != (key == VirtualKey.right) else {
                return false
            }
            group.isOpen.wrappedValue.toggle()
            return true
        case VirtualKey.delete, VirtualKey.backspace:
            guard let delete = environment.deleteCommand, !chosen.isEmpty else { return false }
            delete()
            return true
        default: return false
        }
    }

    private func step(_ step: Int, shift: Bool, _ selection: ListSelection) -> Bool {
        let choices = choices
        guard !choices.isEmpty else { return true }
        let chosen = choices.indices.filter { selection.isSelected(choices[$0]) }
        // (from the end of those chosen that the arrow points to)
        guard let now = step > 0 ? chosen.last : chosen.first else {
            select([choices[0]], from: choices[0], selection)
            return true
        }
        let next = min(max(now + step, 0), choices.count - 1)
        if shift, selection.allowsSeveral {
            let anchor = anchor ?? now
            // (the end that moves is the one away from the anchor)
            let moving = chosen.first == anchor ? chosen.last ?? now : chosen.first ?? now
            let end = min(max(moving + step, 0), choices.count - 1)
            memory.anchor = choices[anchor]
            selection.select(Array(choices[min(anchor, end)...max(anchor, end)]))
            return true
        }
        select([choices[next]], from: choices[next], selection)
        return true
    }

    private func select(_ tags: [AnyHashable], from anchor: AnyHashable, _ selection: ListSelection) {
        memory.anchor = anchor
        selection.select(tags)
    }

    private func click(_ tag: AnyHashable, _ interaction: Interaction, _ selection: ListSelection) {
        interaction.focus = id
        let held = interaction.modifiers
        let now = Date()
        let isSecond = memory.lastClick.map { $0.tag == tag && now.timeIntervalSince($0.at) < 0.5 } ?? false
        memory.lastClick = isSecond ? nil : (tag, now)
        if held.ctrl {
            let chosen = chosen
            if chosen.contains(tag) {
                if selection.allowsNone { select(chosen.filter { $0 != tag }, from: tag, selection) }
            } else {
                select(selection.allowsSeveral ? chosen + [tag] : [tag], from: tag, selection)
            }
        } else if held.shift, selection.allowsSeveral, let from = anchor, let to = choices.firstIndex(of: tag) {
            memory.anchor = choices[from]
            selection.select(Array(choices[min(from, to)...max(from, to)]))
        } else {
            // (several that are chosen may be about to be dragged)
            if selection.isSelected(tag), chosen.count > 1 {
                memory.alone = tag
            } else {
                select([tag], from: tag, selection)
            }
            if isSecond { environment.selectionMenu?.primary?([tag]) }
        }
    }

    // MARK: Drawing

    private func line(
        _ rect: CGRect, _ from: Double, _ to: Double, y: Double, _ ink: _RGBA, _ canvas: inout PaintCanvas
    ) {
        canvas.fill(CGRect(x: Double(rect.minX) + from, y: y, width: to - from, height: 1), ink)
    }
    private func lineInk(_ canvas: PaintCanvas) -> _RGBA { canvas.pick((0x000000, 0.1), (0xffffff, 0.1)) }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let id = id
        let width = Double(rect.width)
        if selection != nil {
            canvas.region(id, canvas.visible) {
                $0.keys = KeyTaker(key: { key, shift, _ in self.key(key, shift: shift) })
            }
        }
        let focused = canvas.interaction.focus == id || canvas.interaction.focus == nil
        let layout = layout(width, canvas.measure)
        let frames = layout.parts.compactMap { part -> CGRect? in
            if case .row(_, let frame) = part { frame.offsetBy(dx: rect.minX, dy: rect.minY) } else { nil }
        }
        stripe(rect, under: frames, &canvas)
        for part in layout.parts {
            switch part {
            case .target(let requests, let frame):
                canvas.foundScrollTarget(requests, frame.offsetBy(dx: rect.minX, dy: rect.minY))
            case .header(let node, let frame, let band, let isFirst):
                node.place(frame.offsetBy(dx: rect.minX, dy: rect.minY), &canvas)
                guard metrics.hasLines else { continue }
                let y = Double(rect.minY + band.maxY) - 1
                if isFirst {
                    line(
                        rect, metrics.border, width - metrics.border, y: y,
                        canvas.pick((0x000000, 0.19), (0xffffff, 0.15)), &canvas)
                } else {
                    line(rect, metrics.lead, lineEnd(width), y: y, lineInk(canvas), &canvas)
                }
            case .footer(let node, let frame, let y):
                node.place(frame.offsetBy(dx: rect.minX, dy: rect.minY), &canvas)
                if let y {
                    line(rect, metrics.lead, lineEnd(width), y: Double(rect.minY) + y, lineInk(canvas), &canvas)
                }
            case .row(let number, _):
                let frame = frames[number]
                // (a row that can be selected moves whole, so that what is pressed is what is seen)
                guard let tag = rows[number].tag, firstOfTag.contains(number) else {
                    place(number, frame, frames, focused: focused, &canvas)
                    continue
                }
                mover.container(frame, &canvas, tag: tag) {
                    place(number, $0, frames, focused: focused, &$1)
                }
            }
        }
        drawDrop(rect, frames, &canvas)
    }

    private func lineEnd(_ width: Double) -> Double { metrics.linesReachSide ? width : width - metrics.trail }

    /// Every second row's ground, and on below the rows to the list's end.
    private func stripe(_ rect: CGRect, under frames: [CGRect], _ canvas: inout PaintCanvas) {
        guard environment.alternatingRows == true else { return }
        let ink = canvas.pick((0x000000, 0.043), (0xffffff, 0.05))
        func fill(_ y: Double, _ height: Double) {
            canvas.fill(
                CGRect(
                    x: Double(rect.minX) + metrics.margin, y: y, width: Double(rect.width) - 2 * metrics.margin,
                    height: height), ink, radius: metrics.radius)
        }
        for (number, frame) in frames.enumerated() where number % 2 == 1 {
            fill(Double(frame.minY), Double(frame.height))
        }
        var y = Double(frames.last?.maxY ?? rect.minY + metrics.top)
        var number = frames.count
        let height = environment.minListRowHeight ?? metrics.rowHeight
        // (a view turned in perspective sees without end)
        let end = min(Double(canvas.visible.maxY), y + 10_000)
        while y < end, height > 1 {
            if number % 2 == 1 { fill(y, height) }
            y += height
            number += 1
        }
    }

    private func isSelected(_ number: Int) -> Bool {
        guard rows.indices.contains(number), let tag = rows[number].tag else { return false }
        return selection?.isSelected(tag) ?? false
    }

    private func place(
        _ number: Int, _ frame: CGRect, _ frames: [CGRect], focused: Bool, _ canvas: inout PaintCanvas
    ) {
        let (row, selected) = (rows[number], isSelected(number))
        let traits = row.traits
        if let background = traits.background {
            background.place(frame, &canvas)
        }
        if selected {
            fillChosen(
                number, frame,
                focused
                    ? canvas.rgba(Color(.tint), tint: environment.tint)
                    : canvas.pick((0x000000, metrics.chosen), (0xffffff, 0.12)), &canvas)
        }
        let interaction = canvas.interaction
        if row.tag != nil && selection != nil || traits.move != nil {
            let rowID = "\(id) row \(row.tag.map { "\($0.base)" } ?? "\(number)")"
            canvas.region(rowID, frame) { region(&$0, rowID, row, frames, interaction) }
        }
        // (a `scrollTo` shows the whole row, not only what is in it)
        if let target = row.node.scrollTarget { canvas.foundScrollTarget(target.requests, frame) }
        canvas.element("row", row.node.words, frame, selected: selected)
        underline(number, frame, &canvas)
        if selected, focused { canvas.emphasis = .white }
        let lead = lead(traits)
        triangle(
            traits, middle: CGPoint(x: Double(frame.minX) + lead - metrics.triangle, y: Double(frame.midY)), &canvas)
        row.node.placeAligned(
            in: CGRect(
                x: Double(frame.minX) + lead, y: Double(frame.minY), width: room(traits, Double(frame.width)),
                height: Double(frame.height)), .leading, &canvas)
        canvas.emphasis = nil
    }

    /// The ground of a chosen row: one with that of the chosen row above or below it, round at the ends of the run alone.
    private func fillChosen(_ number: Int, _ frame: CGRect, _ ink: _RGBA, _ canvas: inout PaintCanvas) {
        let own = frame.insetBy(dx: metrics.margin, dy: 0)
        let above = isSelected(number - 1) && isNext(number - 1) ? metrics.radius : 0
        let below = isSelected(number + 1) && isNext(number) ? metrics.radius : 0
        guard above + below > 0 else { return canvas.fill(own, ink, radius: metrics.radius) }
        // (the corners where the two meet lie outside the row)
        let long = CGRect(x: own.minX, y: own.minY - above, width: own.width, height: own.height + above + below)
        canvas.clipped(own) { $0.fill(long, ink, radius: metrics.radius) }
    }
    /// Whether the row after this one is in the same section, and so right under it.
    private func isNext(_ number: Int) -> Bool { !lastRows.contains(number) }

    private func region(
        _ region: inout Region, _ rowID: String, _ row: Row, _ frames: [CGRect], _ interaction: Interaction
    ) {
        let (selection, memory) = (selection, memory)
        let move = row.traits.move
        region.down = { point in
            memory.alone = nil
            if let selection, let tag = row.tag { self.click(tag, interaction, selection) }
            memory.drag = move.map { .init(row: rowID, site: $0.site, from: $0.index, start: Double(point.y)) }
        }
        if let move {
            region.drag = { point in
                guard let drag = memory.drag, drag.to != nil || abs(Double(point.y) - drag.start) > 4 else { return }
                memory.drag?.to = self.place(at: Double(point.y), in: move.site, frames)
                interaction.changed()
            }
        }
        region.up = { _ in
            let wasDragged = memory.drag?.to != nil
            if let move { self.drop(move) }
            if !wasDragged, let selection, let tag = memory.alone { self.select([tag], from: tag, selection) }
            memory.alone = nil
        }
        guard environment.selectionMenu != nil, let selection, let tag = row.tag else { return }
        region.context = { point in
            // (for all that is chosen when the row is one of them, else for the row alone)
            memory.menu = (selection.isSelected(tag) ? self.chosen : [tag], point)
            interaction.changed()
        }
    }

    /// The triangle of a group that is a row: what opens and closes it.
    private func triangle(_ traits: RowTraits, middle: CGPoint, _ canvas: inout PaintCanvas) {
        guard let group = traits.group else { return }
        let ink = canvas.emphasis ?? canvas.pick((0x000000, 0.5), (0xffffff, 0.5))
        canvas.triangle(middle, isOpen: group.isOpen.wrappedValue, ink)
        canvas.region(group.id, CGRect(x: middle.x - 8, y: middle.y - 10, width: 16, height: 20)) {
            $0.press = { group.isOpen.wrappedValue.toggle() }
        }
        canvas.element(
            "button", group.words, CGRect(x: middle.x - 8, y: middle.y - 10, width: 16, height: 20), selected: false)
    }

    /// The line under a row: none under the list's last, nor beside a row that is chosen unless the next one is too.
    private func underline(_ number: Int, _ frame: CGRect, _ canvas: inout PaintCanvas) {
        guard metrics.hasLines, environment.alternatingRows != true, number < rows.count - 1 || hasFooterUnder(number)
        else {
            return
        }
        let traits = rows[number].traits
        let next = number < rows.count - 1 ? rows[number + 1].traits : RowTraits()
        let shown = traits.bottomLine != .automatic ? traits.bottomLine : next.topLine
        guard shown != .hidden, traits.bottomLine != .hidden, next.topLine != .hidden else { return }
        let both = isSelected(number) && isSelected(number + 1)
        guard both || !isSelected(number) && !isSelected(number + 1) else { return }
        let ink =
            (next.topTint ?? traits.bottomTint).map { canvas.rgba($0) }
            ?? (both ? canvas.pick((0x000000, 0.15), (0xffffff, 0.15)) : lineInk(canvas))
        // (from where the row's words begin: past a label's symbol)
        let words = rows[number].node.labelTitle ?? 0
        line(
            frame, lead(traits) - Double(traits.insets?.leading ?? 0) + words, lineEnd(Double(frame.width)),
            y: Double(frame.maxY) - 1, ink, &canvas)
    }
    private func hasFooterUnder(_ number: Int) -> Bool {
        metrics.showsFooters && number == rows.count - 1 && sections.last?.section.footer != nil
    }

    // MARK: Dragging

    /// Between which of a `ForEach`'s rows a height is: the index a row dropped there goes before.
    private func place(at y: Double, in site: String, _ frames: [CGRect]) -> Int {
        var last = 0
        for (row, frame) in zip(rows, frames) {
            guard let move = row.traits.move, move.site == site else { continue }
            if y < Double(frame.midY) { return move.index }
            last = move.index + 1
        }
        return last
    }

    private func drop(_ move: RowMove) {
        guard let drag = memory.drag else { return }
        memory.drag = nil
        guard drag.site == move.site, let to = drag.to else { return }
        var moved = IndexSet(integer: drag.from)
        // (all that are chosen go with a row that is one of them)
        let chosen = rows.indices.filter(isSelected).compactMap { rows[$0].traits.move }.filter { $0.site == move.site }
        if chosen.contains(where: { $0.index == drag.from }) { moved.formUnion(IndexSet(chosen.map(\.index))) }
        // (a row put back where it was has not moved)
        if moved.count == 1, to == drag.from || to == drag.from + 1 { return }
        move.action(moved, to)
    }

    /// Where the rows being dragged would go.
    private func drawDrop(_ rect: CGRect, _ frames: [CGRect], _ canvas: inout PaintCanvas) {
        // (a drag that was called off, by the window going behind another, leaves nothing)
        guard let drag = memory.drag, let to = drag.to, canvas.interaction.pressed == drag.row else { return }
        let own = zip(rows, frames).filter { $0.0.traits.move?.site == drag.site }
        let next = own.first { $0.0.traits.move?.index == to }
        guard let y = next.map({ Double($0.1.minY) }) ?? own.last.map({ Double($0.1.maxY) }) else { return }
        canvas.fill(
            CGRect(
                x: Double(rect.minX) + metrics.margin, y: y - 1, width: Double(rect.width) - 2 * metrics.margin,
                height: 2),
            canvas.rgba(Color(.tint), tint: environment.tint), radius: 1)
    }
}

extension PaintCanvas {
    /// The mark of something that opens: pointing down where it is open.
    mutating func triangle(_ middle: CGPoint, isOpen: Bool, _ ink: _RGBA) {
        if isOpen { return chevron(middle, up: false, half: 3.25, rise: 3.5, ink, width: 1.75) }
        let (x, y) = (Double(middle.x), Double(middle.y))
        painter.stroke(
            ListPath([.move(x - 1.75, y - 3.25), .line(x + 1.75, y), .line(x - 1.75, y + 3.25)]), ink, width: 1.75)
    }
}

extension Node {
    /// The mark of a `scrollTo` on this node itself, whatever else is around it.
    fileprivate var scrollTarget: ScrollTargetNode? {
        self as? ScrollTargetNode ?? (self as? Wrapper)?.content.scrollTarget
    }
    /// How far into a row that is a label its title begins.
    fileprivate var labelTitle: Double? {
        if self is LabelNode { return find(SymbolColumnNode.self)?.titleLead }
        return (self as? Wrapper)?.content.labelTitle
    }
}
