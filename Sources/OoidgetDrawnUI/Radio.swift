import Foundation

/// A picker's options with a round button before each: under one another, or side by side in a form with room for it.
final class RadioNode: Node {
    let id: String
    let options: [Segment]
    let sideBySide: Bool
    let environment: EnvironmentValues
    /// What moves it: its options are laid out for where it is going.
    var mover: Mover?

    init(id: String, options: [Segment], sideBySide: Bool, environment: EnvironmentValues) {
        self.id = id
        self.options = options
        self.sideBySide = sideBySide
        self.environment = environment
    }

    override var children: [Node] { options.map(\.label) }

    private var circle: Double { environment.controlSize.box }
    private var before: Double { circle + environment.controlSize.boxGap }

    private func frames(_ width: Double?, _ measure: TextMeasuring) -> [CGRect] {
        if sideBySide {
            let row = frames(.horizontal, gap: 16, measure)
            if Double(row.last?.maxX ?? 0) <= (width ?? .infinity) + 0.01 { return row }
        }
        return frames(.vertical, gap: 6, measure)
    }

    private func frames(_ axis: Axis, gap: Double, _ measure: TextMeasuring) -> [CGRect] {
        // (macOS counts half a point more for a regular one than it is tall)
        let least = environment.controlSize == .regular ? 16.5 : circle
        var at = 0.0
        return options.map { option in
            let label = option.label.size(Proposal(width: nil, height: nil), measure)
            let size = CGSize(width: Double(label.width) + before, height: max(Double(label.height), least))
            defer { at += size.along(axis) + gap }
            return CGRect(origin: axis == .vertical ? CGPoint(x: 0, y: at) : CGPoint(x: at, y: 0), size: size)
        }
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        frames(proposal.width, measure).reduce(CGRect.zero) { $0.union($1) }.size
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        guard let first = options.first, let frame = frames(Double(size.width), measure).first else {
            return Double(size.height)
        }
        let label = first.label.size(Proposal(width: nil, height: nil), measure)
        return Double(frame.height - label.height) / 2 + first.label.baseline(label, measure)
    }

    private func draw(_ box: CGRect, on: Bool, _ canvas: inout PaintCanvas) {
        canvas.painter.beginItem()
        defer { canvas.painter.endItem() }
        guard on else { return canvas.fill(box, canvas.offFill, radius: circle / 2) }
        canvas.fill(box, canvas.rgba(Color(.tint), tint: environment.tint), radius: circle / 2)
        let dot = environment.controlSize == .mini ? 4.0 : environment.controlSize == .small ? 4.5 : 5
        canvas.fill(box.insetBy(dx: (circle - dot) / 2, dy: (circle - dot) / 2), .white, radius: dot / 2)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let frames = frames(Double(rect.width), canvas.measure)
        let rect = mover?.frame(rect) ?? rect
        for (index, (option, frame)) in zip(options, frames).enumerated() {
            let frame = frame.offsetBy(dx: rect.minX, dy: rect.minY)
            let enabled = environment.isEnabled && option.enabled
            if !enabled { canvas.painter.pushOpacity(0.4) }
            draw(
                CGRect(x: Double(frame.minX), y: Double(frame.midY) - circle / 2, width: circle, height: circle),
                on: option.selected, &canvas)
            let words = CGRect(
                x: Double(frame.minX) + before, y: Double(frame.minY), width: Double(frame.width) - before,
                height: Double(frame.height))
            option.label.placeAligned(in: words, .leading, &canvas)
            if !enabled { canvas.painter.popOpacity() }
            canvas.region("\(id)/option\(index)", frame) { $0.press = enabled ? option.select : nil }
            canvas.element("radio", option.label.words, frame, enabled: enabled, selected: option.selected)
        }
    }
}
