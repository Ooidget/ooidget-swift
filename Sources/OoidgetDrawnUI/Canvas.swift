import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

/// What a frame is made of as its nodes are placed: the draw list, the regions input reaches, and the elements and
/// words shown.
@MainActor struct PaintCanvas {
    var painter = Painter()
    var natives: [NativeSpan] = []
    /// The pictures the list names: their files go to what shows it.
    var pictures: Set<String> = []
    let measure: TextMeasuring
    let appearance: NSAppearance
    let interaction: Interaction
    let size: CGSize
    private var clips: [CGRect] = []
    var layer = 0
    /// Set while a selected row is drawn: the ink its words take.
    var emphasis: _RGBA?
    private(set) var regions: [Region] = []
    var regionCount: Int { regions.count }
    /// The first part placed since `index` that takes keys: what a `focused` binding follows.
    func firstKeyTaker(after index: Int) -> String? { regions[index...].first { $0.keys != nil }?.id }
    var elements: [Element] = []
    /// Places to be checked against a reference, apart from the elements (`RenderedFrame.boxes`).
    private(set) var boxes: [Element] = []
    var texts: [String] = []
    /// The scroll views around what is being placed, and where the views a `scrollTo` asks for were put.
    var scrollViews: [EnclosingScroll] = []
    var scrollTargets: [Int: ScrollTarget] = [:]
    /// How far the containers around have been moved from where they are laid out: a `scrollTo` goes by the layout,
    /// not by what is on its way there.
    var shift = CGPoint.zero
    /// What the scroll callbacks are to be told of this frame.
    var scrollObservations: [@MainActor () -> Void] = []
    /// The callbacks a scroll view of this frame has taken.
    var claimedObservers: Set<ObjectIdentifier> = []
    private(set) var lines: [TextLine] = []
    var missingSymbols: [String] = []

    init(measure: TextMeasuring, appearance: NSAppearance, interaction: Interaction, size: CGSize) {
        self.measure = measure
        self.appearance = appearance
        self.interaction = interaction
        self.size = size
    }

    var visible: CGRect { clips.last ?? CGRect(origin: .zero, size: size) }

    /// Far enough from what is seen that not even a shadow reaches in. Only for parts that resolve nothing as they are
    /// placed: what is not resolved in a frame is forgotten.
    func isOutOfSight(_ rect: CGRect) -> Bool { !visible.insetBy(dx: -64, dy: -64).intersects(rect) }

    func rgba(_ color: Color, tint: Color? = nil) -> _RGBA { color.resolve(appearance, tint: tint) }

    /// One of two colours, by the appearance: chrome the system has no name for.
    func pick(_ light: (UInt32, Double), _ dark: (UInt32, Double)) -> _RGBA {
        appearance._isDark ? _RGBA(hex: dark.0, alpha: dark.1) : _RGBA(hex: light.0, alpha: light.1)
    }

    mutating func fill(_ rect: CGRect, _ color: _RGBA, radius: Double = 0, continuous: Bool = false) {
        guard color.alpha > 0, rect.width > 0, rect.height > 0 else { return }
        painter.fill(.rounded(rect, radius, continuous: continuous), color)
    }
    /// A line inside the rectangle's edge.
    mutating func border(_ rect: CGRect, _ color: _RGBA, radius: Double, continuous: Bool = false, width: Double = 1) {
        guard color.alpha > 0 else { return }
        // (the line takes the curve of the edge it is inside, not what the smaller box would have room for)
        let inner = rect.insetBy(dx: width / 2, dy: width / 2)
        painter.stroke(
            .rounded(inner, radius - width / 2, continuous: continuous, grownBy: -width / 2), color, width: width)
    }
    mutating func line(from: CGPoint, to: CGPoint, _ color: _RGBA, width: Double) {
        painter.stroke(
            ListPath([.move(Double(from.x), Double(from.y)), .line(Double(to.x), Double(to.y))]), color, width: width)
    }
    mutating func shadow(_ rect: CGRect, radius: Double, alpha: Double, blur: Double, y: Double) {
        painter.shadow(.rounded(rect, radius), _RGBA(0, 0, 0, alpha), sigma: blur / 2, dx: 0, dy: y)
    }
    /// A line of text whose box has this top.
    mutating func text(
        _ string: String, x: Double, top: Double, font: Font, italic: Bool = false, spacing: Double = 0, _ color: _RGBA
    ) {
        guard !string.isEmpty else { return }
        // (nothing is written for lines scrolled out of sight)
        guard top < Double(visible.maxY), top + font.line.height > Double(visible.minY) else { return }
        let baseline = top + font.line.baseline
        var wide = width(string, font)
        if spacing == 0 {
            painter.text(string, x: x, baseline: baseline, font: font, italic: italic, color)
        } else {
            // (the host spaces no letters: each is set alone)
            for (letter, offset) in spacedLetters(string, font: font, spacing: spacing, measure) {
                painter.text(letter, x: x + offset, baseline: baseline, font: font, italic: italic, color)
            }
            wide = max(0, wide + spacing * Double(string.count))
        }
        let box = CGRect(x: x, y: top, width: wide, height: font.line.height)
        lines.append(TextLine(words: string, size: font.size, weight: font.weight, monospaced: font.mono, frame: box))
    }
    func width(_ string: String, _ font: Font) -> Double { measure.width(string, font: font) }

    mutating func clipped(
        _ rect: CGRect, radius: Double = 0, continuous: Bool = false, _ draw: (inout PaintCanvas) -> Void
    ) {
        clips.append(visible.intersection(rect))
        painter.clip(.rounded(rect, radius, continuous: continuous))
        draw(&self)
        painter.unclip()
        clips.removeLast()
    }

    /// What is drawn is cut to an outline, which lies in `rect`.
    mutating func clipped(to outline: Path, in rect: CGRect, _ draw: (inout PaintCanvas) -> Void) {
        clips.append(visible.intersection(rect))
        painter.clip(ListPath(cgPath: outline.cgPath))
        draw(&self)
        painter.unclip()
        clips.removeLast()
    }

    mutating func region(_ id: String, _ rect: CGRect, _ change: (inout Region) -> Void) {
        let shown = visible.intersection(rect)
        guard !shown.isNull, shown.width > 0, shown.height > 0 else { return }
        var region = Region(id: id, rect: shown, frame: rect, layer: layer)
        change(&region)
        regions.append(region)
    }

    /// Every part placed since `index` that takes keys offers them to `handler` too.
    mutating func handleKeys(after index: Int, _ handler: @escaping @MainActor (Int, Bool, Bool) -> Bool) {
        for place in regions.indices.dropFirst(index) { regions[place].keys?.handlers.append(handler) }
    }

    mutating func box(_ role: String, _ label: String, _ frame: CGRect) {
        let shown = visible.intersection(frame)
        guard !shown.isNull, shown.height > 0 else { return }
        boxes.append(Element(role: role, label: label, value: "", frame: frame, enabled: true, selected: false))
    }

    mutating func element(
        _ role: String, _ label: String, _ frame: CGRect, value: String = "", enabled: Bool = true,
        selected: Bool = false
    ) {
        let shown = visible.intersection(frame)
        guard !shown.isNull, shown.height > 0 else { return }
        elements.append(
            Element(role: role, label: label, value: value, frame: frame, enabled: enabled, selected: selected))
    }
}
