import Foundation

/// A form's row in two columns: a control's title, and the control.
final class ColumnRowNode: Wrapper {
    let label: Node
    static let gap = 8.0
    init(label: Node, control: Node) {
        self.label = label
        let alignment = Alignment(horizontal: .center, vertical: .firstTextBaseline)
        super.init(StackNode(axis: .horizontal, spacing: Self.gap, alignment: alignment, children: [label, control]))
    }
    override func spacing(_ edge: Edge) -> [EdgeSpacing] { children[0].children[1].spacing(edge) }
}

extension Node {
    /// From the row's start to its control, where it has a title; in a stack, the first that has.
    fileprivate func title(_ measure: TextMeasuring) -> Double? {
        if let row = self as? ColumnRowNode {
            return Double(row.label.size(Proposal(width: nil, height: nil), measure).width) + ColumnRowNode.gap
        }
        if let wrapper = self as? Wrapper { return wrapper.content.title(measure) }
        guard let stack = self as? StackNode, stack.axis == .horizontal else { return nil }
        for (index, part) in stack.parts.enumerated() {
            if let title = part.title(measure) { return stack.start(of: index, measure) + title }
        }
        return nil
    }
    fileprivate var isCheckbox: Bool { find(ToggleNode.self)?.kind == .checkbox }
}

/// A form in the columns style, a Mac's own: the titles end where the controls begin (tango tasks/linux/oracle,
/// `h5_form_columns_*`).
final class FormColumnsNode: Node {
    private let rows: [Node]
    init(_ rows: [Node]) { self.rows = rows }
    override var children: [Node] { rows }

    /// (a checkbox is 2 nearer what is above and below it than other controls are)
    private func gap(_ above: Node, _ below: Node) -> Double {
        let asked = EdgeSpacing.distance(above.spacing(.bottom), below.spacing(.top))
        return asked == 8 && (above.isCheckbox || below.isCheckbox) ? 6 : asked
    }
    private func frames(_ width: Double?, _ measure: TextMeasuring) -> [CGRect] {
        let titles = rows.map { $0.title(measure) ?? 0 }
        let column = titles.max() ?? 0
        var y = 0.0
        return rows.enumerated().map { index, row in
            let x = column - titles[index]
            let size = row.size(Proposal(width: width.map { max(0, $0 - x) }, height: nil), measure)
            if index > 0 { y += gap(rows[index - 1], row) }
            defer { y += Double(size.height) }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let frames = frames(proposal.width.flatMap { $0.isFinite ? $0 : nil }, measure)
        return CGSize(width: Double(frames.map(\.maxX).max() ?? 0), height: Double(frames.last?.maxY ?? 0))
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        for (row, frame) in zip(rows, frames(Double(rect.width), canvas.measure)) {
            row.place(frame.offsetBy(dx: rect.minX, dy: rect.minY), &canvas)
        }
    }
}
