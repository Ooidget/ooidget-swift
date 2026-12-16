public import Foundation
import OoidgetAppKit

/// What a list's selection is, whatever its type.
struct ListSelection {
    var isSelected: @MainActor (AnyHashable) -> Bool
    var select: @MainActor (AnyHashable) -> Void
}

/// Rows, scrolled, one of them selected.
public struct List<SelectionValue: Hashable, Content: View>: Primitive {
    let selection: Binding<SelectionValue?>?
    let content: Content
    public init(selection: Binding<SelectionValue?>?, @ViewBuilder content: () -> Content) {
        self.selection = selection
        self.content = content()
    }

    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("list")
        if inner.environment.place != .sidebar { inner.environment.place = .list }
        inner.environment.stackAxis = .vertical
        inner.environment.scrolling = ScrollBehavior()
        let bound = selection.map { binding in
            ListSelection(
                isSelected: { ($0.base as? SelectionValue).map { $0 == binding.wrappedValue } ?? false },
                select: { if let value = $0.base as? SelectionValue { binding.wrappedValue = value } })
        }
        inner.environment.isSelectedTag = bound?.isSelected
        let sections = SectionNode.split(inner.resolve(content))
        let rows = RowsNode(
            id: context.path, sections: sections, selection: bound, environment: inner.environment,
            mover: context.placing)
        return [ScrollNode(id: context.path + "/scroll", axis: .vertical, context: context, rows)]
    }
}

extension List where SelectionValue == Never {
    public init(@ViewBuilder content: () -> Content) { self.init(selection: nil, content: content) }
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, Row> {
        self.init(selection: nil) { ForEach(data, content: rowContent) }
    }
}

/// Whether the list may select a row.
final class UnselectableNode: Wrapper {}

final class RowsNode: Node {
    let id: String
    let sections: [SectionNode]
    let selection: ListSelection?
    let environment: EnvironmentValues
    /// What a row's motion goes by.
    private let mover: Mover
    init(
        id: String, sections: [SectionNode], selection: ListSelection?, environment: EnvironmentValues, mover: Mover
    ) {
        self.mover = mover
        self.id = id
        self.sections = sections
        self.selection = selection
        self.environment = environment
    }
    override var children: [Node] { sections }

    private var sidebar: Bool { environment.place == .sidebar }
    private var margin: Double { sidebar ? 10 : 8 }
    /// The measures of a row and a header: a sidebar's are macOS 27's.
    private var metrics: (inset: Double, rowPadding: Double, rowHeight: Double, top: Double, between: Double) {
        sidebar ? (6, 4.75, 32, 10, 13) : (8, 4, 28, 2, 10)
    }
    private static let headerHeight = 19.0

    private enum Part {
        case header(Node, CGRect)
        case row(Node, CGRect, number: Int)
        case target([Int], CGRect)
    }

    private func layout(_ width: Double, _ measure: TextMeasuring) -> (parts: [Part], height: Double) {
        var parts: [Part] = []
        let metrics = metrics
        var y = metrics.top
        var number = 0
        let inner = width - 2 * margin - 2 * metrics.inset
        for (index, section) in sections.enumerated() {
            if section.header != nil, index > 0 { y += metrics.between }
            let start = y
            if let header = section.header {
                let size = header.size(Proposal(width: inner, height: nil), measure)
                let height = max(Double(size.height), Self.headerHeight)
                let top = y + (height - Double(size.height)) / 2
                parts.append(
                    .header(
                        // (macOS 27 sets a header 2 pt left of a row's text, as wide as its words)
                        header,
                        CGRect(
                            x: margin + metrics.inset - (sidebar ? 2 : 0), y: top, width: Double(size.width),
                            height: Double(size.height)))
                )
                y += height
            }
            for row in section.rows {
                let size = row.size(Proposal(width: inner, height: nil), measure)
                let height = max(Double(size.height) + 2 * metrics.rowPadding, metrics.rowHeight)
                parts.append(
                    .row(row, CGRect(x: margin, y: y, width: width - 2 * margin, height: height), number: number))
                y += height
                number += 1
            }
            if !section.scrollRequests.isEmpty {
                parts.append(
                    .target(section.scrollRequests, CGRect(x: margin, y: start, width: width, height: y - start)))
            }
        }
        return (parts, y + 4)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 240
        return CGSize(width: width, height: layout(width, measure).height)
    }

    /// The tags of the rows that may be selected, in order.
    private var choices: [AnyHashable] {
        sections.flatMap(\.rows).compactMap { $0.find(UnselectableNode.self) == nil ? $0.find(TagNode.self)?.tag : nil }
    }

    private func key(_ key: Int) -> Bool {
        guard let selection, key == VirtualKey.up || key == VirtualKey.down else { return false }
        let choices = choices
        guard !choices.isEmpty else { return true }
        let now = choices.firstIndex(where: selection.isSelected)
        let next = now.map { min(max($0 + (key == VirtualKey.down ? 1 : -1), 0), choices.count - 1) } ?? 0
        selection.select(choices[next])
        return true
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let id = id
        if selection != nil {
            canvas.region(id, canvas.visible) { $0.keys = KeyTaker(key: { key, _, _ in self.key(key) }) }
        }
        let focused = canvas.interaction.focus == id || canvas.interaction.focus == nil
        for part in layout(Double(rect.width), canvas.measure).parts {
            switch part {
            case .target(let requests, let frame):
                canvas.foundScrollTarget(requests, frame.offsetBy(dx: rect.minX, dy: rect.minY))
            case .header(let node, let frame):
                node.place(frame.offsetBy(dx: rect.minX, dy: rect.minY), &canvas)
            case .row(let node, let relative, let number):
                let frame = relative.offsetBy(dx: rect.minX, dy: rect.minY)
                let tag = node.find(UnselectableNode.self) == nil ? node.find(TagNode.self)?.tag : nil
                // (a row that can be selected moves whole, so that what is pressed is what is seen)
                guard selection != nil, let tag else {
                    place(node, tag, frame, number, focused: focused, &canvas)
                    continue
                }
                mover.container(frame, &canvas, tag: tag) {
                    place(node, tag, $0, number, focused: focused, &$1)
                }
            }
        }
    }

    private func place(
        _ row: Node, _ tag: AnyHashable?, _ frame: CGRect, _ number: Int, focused: Bool, _ canvas: inout PaintCanvas
    ) {
        let selected = tag.map { selection?.isSelected($0) ?? false } ?? false
        if environment.alternatingRows, number % 2 == 1 {
            canvas.fill(frame, canvas.pick((0x000000, 0.035), (0xffffff, 0.04)), radius: 5)
        }
        if selected {
            canvas.fill(
                frame,
                focused
                    ? canvas.rgba(.accentColor, tint: environment.tint)
                    : canvas.pick((0x000000, 0.1), (0xffffff, 0.12)), radius: 6)
        }
        let interaction = canvas.interaction
        let rowID = "\(id) row \(tag.map { "\($0.base)" } ?? "\(number)")"
        if let tag, let selection {
            let id = id
            canvas.region(rowID, frame) {
                $0.down = { _ in
                    interaction.focus = id
                    selection.select(tag)
                }
            }
        }
        // (a `scrollTo` shows the whole row, not only what is in it)
        if let target = row.scrollTarget { canvas.foundScrollTarget(target.requests, frame) }
        canvas.element("row", row.words, frame, selected: selected)
        if selected, focused { canvas.emphasis = .white }
        row.placeAligned(in: frame.insetBy(dx: metrics.inset, dy: 0), .leading, &canvas)
        canvas.emphasis = nil
    }
}

extension Node {
    /// The mark of a `scrollTo` on this node itself, whatever else is around it.
    fileprivate var scrollTarget: ScrollTargetNode? {
        self as? ScrollTargetNode ?? (self as? Wrapper)?.content.scrollTarget
    }
}
