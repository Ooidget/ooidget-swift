import Foundation
import OoidgetAppKit

// Picker styles, and the segmented control: a row of segments of one width, the selected one filled.

public protocol PickerStyle {}
public struct DefaultPickerStyle: PickerStyle { public init() {} }
public struct SegmentedPickerStyle: PickerStyle { public init() {} }
/// On a Mac, segments.
public struct PalettePickerStyle: PickerStyle { public init() {} }
public struct InlinePickerStyle: PickerStyle { public init() {} }
public struct MenuPickerStyle: PickerStyle { public init() {} }
public struct RadioGroupPickerStyle: PickerStyle { public init() {} }
extension PickerStyle where Self == DefaultPickerStyle { public static var automatic: DefaultPickerStyle { .init() } }
extension PickerStyle where Self == SegmentedPickerStyle {
    public static var segmented: SegmentedPickerStyle { .init() }
}
extension PickerStyle where Self == PalettePickerStyle { public static var palette: PalettePickerStyle { .init() } }
extension PickerStyle where Self == InlinePickerStyle { public static var inline: InlinePickerStyle { .init() } }
extension PickerStyle where Self == MenuPickerStyle { public static var menu: MenuPickerStyle { .init() } }
extension PickerStyle where Self == RadioGroupPickerStyle {
    public static var radioGroup: RadioGroupPickerStyle { .init() }
}

extension View {
    /// Segments, or for the inline and radio group styles radio buttons; every other style is the pop-up a picker is by
    /// default.
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View {
        environment(changing: {
            $0.segmentedPickers = style is SegmentedPickerStyle || style is PalettePickerStyle
            $0.inlinePickers = style is InlinePickerStyle || style is RadioGroupPickerStyle
        })
    }
}

/// The measures of a segmented control. In a toolbar it lies in the toolbar's glass capsule, and only the selected
/// segment is filled, as macOS 27 draws it (tango's `tasks/mac/windows/editor.jpg`; the pickers' widths, 74 and 131:
/// `r12/toolbar.json`); elsewhere it is AppKit's control, with a track of its own (tango's `tasks/mac/r6/controls.json`
/// for the sizes, tasks/linux/oracle's `h4_picker_segmented_*` for the colours of a key window: the selection the accent).
private struct SegmentMetrics {
    let height: Double
    /// From the control's edges to the segments, and between two of them.
    let inset: CGSize
    let gap: Double
    /// What a segment takes beyond its words or its symbol, and the least it takes.
    let textPadding: Double
    let symbolPadding: Double
    let minimum: Double
    /// The corners of the track and of the selected segment.
    let radius: (track: Double, selection: Double)

    static let toolbar = SegmentMetrics(
        height: 36, inset: CGSize(width: 4, height: 4), gap: 4, textPadding: 16, symbolPadding: 15.5, minimum: 31,
        radius: (18, 14))

    static func control(_ size: ControlSize) -> SegmentMetrics {
        let height = size.height
        // (a segment of words is its height wider than them; a segment of a symbol, 26 for 16)
        return SegmentMetrics(
            height: height, inset: .zero, gap: 0, textPadding: height, symbolPadding: 10, minimum: 0,
            radius: (size.corner(height), size.corner(height)))
    }
}

/// The id of the `ForEach` element a view stands for, which tags it in a segmented picker when nothing else does.
final class ElementTagNode: Wrapper {
    let tag: AnyHashable
    init(_ content: Node, tag: AnyHashable) {
        self.tag = tag
        super.init(content)
    }
}

/// One segment of a segmented control.
struct Segment {
    let label: Node
    let selected: Bool
    let enabled: Bool
    let select: @MainActor () -> Void
}

/// The segments side by side. A click selects; the arrows do while it has the focus, which a click does not give it,
/// as on a Mac without full keyboard access.
final class SegmentedNode: Node {
    let id: String
    let title: String
    let segments: [Segment]
    let environment: EnvironmentValues
    private let metrics: SegmentMetrics
    /// Whether they are the tabs of a tab view: the chosen one is light with a line around it, not of the accent.
    var isTabs = false

    init(id: String, title: String, segments: [Segment], environment: EnvironmentValues) {
        self.id = id
        self.title = title
        self.segments = segments
        self.environment = environment
        metrics = environment.place == .toolbar ? .toolbar : .control(environment.controlSize)
    }

    override var children: [Node] { segments.map(\.label) }

    private func gaps() -> Double {
        2 * Double(metrics.inset.width) + metrics.gap * Double(max(segments.count - 1, 0))
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let widest = segments.reduce(metrics.minimum) { widest, segment in
            let width = Double(segment.label.size(Proposal(width: nil, height: nil), measure).width)
            let padding = segment.label.find(TextNode.self) == nil ? metrics.symbolPadding : metrics.textPadding
            return max(widest, width + padding)
        }
        return CGSize(width: widest * Double(segments.count) + gaps(), height: metrics.height)
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        guard let label = segments.first?.label else { return Double(size.height) }
        let inner = label.size(Proposal(width: nil, height: nil), measure)
        return Double(size.height - inner.height) / 2 + label.baseline(inner, measure)
    }

    private func frames(_ rect: CGRect) -> [CGRect] {
        let width = (Double(rect.width) - gaps()) / Double(max(segments.count, 1))
        return segments.indices.map { index in
            CGRect(
                x: Double(rect.minX + metrics.inset.width) + (width + metrics.gap) * Double(index),
                y: Double(rect.minY + metrics.inset.height), width: width,
                height: Double(rect.height - 2 * metrics.inset.height))
        }
    }

    /// What of the control a click gives each segment: all of it, the gaps halved between neighbours (r10's Mac
    /// segments abut), so that no click falls through to the control, which would give it the focus.
    private func targets(_ rect: CGRect, _ frames: [CGRect]) -> [CGRect] {
        frames.indices.map { index in
            let left = index == 0 ? rect.minX : frames[index].minX - metrics.gap / 2
            let right = index == frames.count - 1 ? rect.maxX : frames[index].maxX + metrics.gap / 2
            return CGRect(x: left, y: rect.minY, width: right - left, height: rect.height)
        }
    }

    /// The segment the arrows go to: the next one that can be chosen, or none past the last.
    private func move(_ key: Int) -> Bool {
        guard key == VirtualKey.left || key == VirtualKey.right else { return false }
        let step = key == VirtualKey.right ? 1 : -1
        var index = segments.firstIndex(where: \.selected) ?? (step > 0 ? -1 : segments.count)
        repeat { index += step } while segments.indices.contains(index) && !segments[index].enabled
        if segments.indices.contains(index) { segments[index].select() }
        return true
    }

    private func fills(_ canvas: PaintCanvas) -> (track: _RGBA?, selection: _RGBA) {
        if environment.place == .toolbar { return (nil, canvas.pick((0x000000, 0.083), (0xffffff, 0.1))) }
        if isTabs { return (canvas.pick((0xececec, 1), (0x3a3b3d, 1)), canvas.pick((0xf6f6f6, 1), (0x5b5c5e, 1))) }
        return (canvas.pick((0x000000, 0.077), (0xffffff, 0.074)), canvas.rgba(Color(.tint), tint: environment.tint))
    }

    /// AppKit's control parts two neighbours with a line while neither is selected: 14 of 24 tall, 180 on the light
    /// track and 100 on the dark (r3's "pinch-agent-sidebar-viewer", an offscreen, inactive window; r10 has two
    /// segments only, so no line).
    private func divide(_ frames: [CGRect], _ canvas: inout PaintCanvas) {
        let ink = canvas.pick((0x000000, 0.235), (0xffffff, 0.25))
        let inset = metrics.height * 5 / 24
        for index in segments.indices.dropFirst() where !segments[index - 1].selected && !segments[index].selected {
            let frame = frames[index]
            canvas.fill(
                CGRect(x: frame.minX - 0.5, y: frame.minY + inset, width: 1, height: frame.height - 2 * inset), ink)
        }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let enabled = environment.isEnabled
        if !enabled { canvas.painter.pushOpacity(0.4) }
        canvas.painter.beginItem()
        let fill = fills(canvas)
        if let track = fill.track { canvas.fill(rect, track, radius: metrics.radius.track) }
        if canvas.interaction.focus == id {
            canvas.border(
                rect.insetBy(dx: -2, dy: -2), canvas.rgba(Color(.tint).opacity(0.6), tint: environment.tint),
                radius: metrics.radius.track + 2, width: 2)
        }
        if enabled {
            canvas.region(id, rect) { $0.keys = KeyTaker(key: { key, _, _ in self.move(key) }, tabs: false) }
        }
        let frames = frames(rect)
        if environment.place != .toolbar { divide(frames, &canvas) }
        let targets = targets(rect, frames)
        for (index, (segment, frame)) in zip(segments, frames).enumerated() {
            if segment.selected {
                canvas.fill(frame, fill.selection, radius: metrics.radius.selection)
                if isTabs {
                    canvas.border(
                        frame, canvas.pick((0x000000, 0.27), (0xffffff, 0.2)), radius: metrics.radius.selection,
                        width: 0.5)
                }
                canvas.box("segment-selection", segment.label.words, frame)
            }
            // (before the label, whose own tooltip then lies over this)
            let usable = enabled && segment.enabled
            // (a segment that cannot be chosen takes the click and does nothing, which keeps the focus from the control
            //  behind it; the wheel and the secondary button go on to what holds it, as over a disabled control of a Mac)
            if enabled {
                canvas.region("\(id)/segment\(index)", targets[index]) { $0.press = usable ? segment.select : {} }
            }
            if !segment.enabled { canvas.painter.pushOpacity(0.4) }
            segment.label.placeAligned(in: frame, .center, &canvas)
            if !segment.enabled { canvas.painter.popOpacity() }
            canvas.element("segment", segment.label.words, frame, enabled: usable, selected: segment.selected)
        }
        canvas.element("segmented", title, rect, enabled: enabled)
        canvas.painter.endItem()
        if !enabled { canvas.painter.popOpacity() }
    }
}

extension PickerRenderer {
    /// The picker as segments, of the parts of its content that have a tag.
    func segments(_ parts: [Node]) -> [Segment] {
        let selection = selection
        return parts.compactMap { part in
            guard let value = value(of: part) else { return nil }
            return Segment(
                label: part, selected: value == selection.wrappedValue,
                enabled: part.find(UnselectableNode.self) == nil, select: { selection.wrappedValue = value })
        }
    }
}
