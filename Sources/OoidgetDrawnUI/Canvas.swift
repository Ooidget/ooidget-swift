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
    /// Where a point of the window is in the space being placed in: not the identity inside a view that is scaled, turned
    /// or seen in perspective, where the parts placed take input where they are seen.
    private var windowToLocal = Projection.identity
    /// What the clips applied outside every scale and turn leave of the window: a part inside one takes no input beyond
    /// it, though `clips` holds the box of it as the part's space has it, which can reach past the clip's own outline.
    private var windowVisible: CGRect?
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
    func isOutOfSight(_ rect: CGRect) -> Bool {
        let far = -64 - painter.castReach
        return !visible.insetBy(dx: far, dy: far).intersects(rect)
    }

    func rgba(_ color: Color, tint: Color? = nil) -> _RGBA { color.resolve(appearance, tint: tint) }

    /// One of two colours, by the appearance: chrome the system has no name for.
    func pick(_ light: (UInt32, Double), _ dark: (UInt32, Double)) -> _RGBA {
        appearance._isDark ? _RGBA(hex: dark.0, alpha: dark.1) : _RGBA(hex: light.0, alpha: light.1)
    }

    /// A link's words, where no tint is set.
    var linkInk: _RGBA { pick((0x0068da, 1), (0x419cff, 1)) }

    mutating func fill(_ rect: CGRect, _ color: _RGBA, radius: Double = 0, continuous: Bool = false) {
        guard color.alpha > 0, rect.width > 0, rect.height > 0 else { return }
        painter.fill(.rounded(rect, radius, continuous: continuous), color)
    }
    /// A line inside the rectangle's edge.
    mutating func border(_ rect: CGRect, _ color: _RGBA, radius: Double, continuous: Bool = false, width: Double = 1) {
        border(rect, .solid(color), radius: radius, continuous: continuous, width: width)
    }
    mutating func border(
        _ rect: CGRect, _ paint: Painter.Paint, radius: Double, continuous: Bool = false, width: Double
    ) {
        if case .solid(let color) = paint, color.alpha <= 0 { return }
        // (the line takes the curve of the edge it is inside, not what the smaller box would have room for)
        let inner = rect.insetBy(dx: width / 2, dy: width / 2)
        painter.stroke(
            .rounded(inner, radius - width / 2, continuous: continuous, grownBy: -width / 2), paint, width: width,
            // (a corner with no rounding left in the middle of the line is a sharp one)
            join: radius > width / 2 ? .round : .miter)
    }
    mutating func line(from: CGPoint, to: CGPoint, _ color: _RGBA, width: Double) {
        painter.stroke(
            ListPath([.move(Double(from.x), Double(from.y)), .line(Double(to.x), Double(to.y))]), color, width: width)
    }
    mutating func shadow(_ rect: CGRect, radius: Double, alpha: Double, blur: Double, y: Double) {
        painter.shadow(.rounded(rect, radius), _RGBA(0, 0, 0, alpha), sigma: blur / 2, dx: 0, dy: y)
    }
    /// A line of text whose box has this top, as wide as `width` (its spacing in it) or as it is measured.
    mutating func text(
        _ string: String, x: Double, top: Double, font: Font, italic: Bool = false, width: Double? = nil,
        spacing: Double = 0, _ color: _RGBA
    ) {
        guard !string.isEmpty else { return }
        // (nothing is written for lines scrolled out of sight)
        let reach = painter.castReach
        guard top < Double(visible.maxY) + reach, top + font.line.height > Double(visible.minY) - reach else { return }
        let baseline = top + font.line.baseline
        let wide = max(0, width ?? self.width(string, font) + spacing * Double(string.count))
        painter.text(
            string, x: x, baseline: baseline, font: font, italic: italic, width: wide, spacing: spacing, color)
        let box = CGRect(x: x, y: top, width: wide, height: font.line.height)
        lines.append(TextLine(words: string, size: font.size, weight: font.weight, monospaced: font.mono, frame: box))
    }
    func width(_ string: String, _ font: Font) -> Double { measure.width(string, font: font) }

    /// What is drawn by `draw` is one thing, as a text of some lines is: a shadow is cast by the whole of it, and none by a
    /// part on another.
    mutating func asOne(_ draw: (inout PaintCanvas) -> Void) {
        painter.beginItem()
        draw(&self)
        painter.endItem()
    }
    /// As `asOne`, and what is blended in it is so with the rest of it only, not with what is under it.
    mutating func asPicture(_ draw: (inout PaintCanvas) -> Void) {
        painter.beginPicture()
        draw(&self)
        painter.endPicture()
    }

    /// What `draw` draws is seen as far as what `mask` draws covers it, the two each one picture. What the mask places takes
    /// no input and is no element; with `keeps` it is (words, whose mask is what they are).
    mutating func masked(
        keeps: Bool = false, _ draw: (inout PaintCanvas) -> Void, by mask: (inout PaintCanvas) -> Void
    ) {
        painter.beginMasked()
        draw(&self)
        painter.beginMask()
        let before = (regions, elements, boxes, texts, lines, natives)
        mask(&self)
        if !keeps { (regions, elements, boxes, texts, lines, natives) = before }
        painter.endMasked()
    }

    /// What is drawn by `draw` is put through a transform of the plane (a scale, a turn), as are the parts it places.
    mutating func transformed(
        _ t: (a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double), _ draw: (inout PaintCanvas) -> Void
    ) {
        painter.pushTransform(t)
        following(Projection(CGAffineTransform(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty)), draw)
        painter.popTransform()
    }

    /// What is drawn by `draw` is seen through a projection (a view turned in space, in perspective), as are the parts it
    /// places: input reaches them where they are seen.
    mutating func projected(_ projection: Projection, _ draw: (inout PaintCanvas) -> Void) {
        // (no perspective in it, as when a view is only scaled by an anchor in front of it: a transform of the plane, which
        //  the host draws directly, not as a picture seen through a matrix)
        let m = projection.matrix
        if m[6] == 0, m[7] == 0, m[8] > Projection.nearest {
            return transformed((m[0] / m[8], m[3] / m[8], m[1] / m[8], m[4] / m[8], m[2] / m[8], m[5] / m[8]), draw)
        }
        painter.pushProjection(projection)
        following(projection, draw)
        painter.popProjection()
    }

    private mutating func following(_ projection: Projection, _ draw: (inout PaintCanvas) -> Void) {
        let before = windowToLocal
        // (a transform that does not turn back shows nothing there: no point of the window is in it)
        let back = projection.inverted() ?? Projection([0, 0, 1e9, 0, 0, 1e9, 0, 0, 1])
        windowToLocal = before.then(back)
        // (what is visible is kept in the space being placed in, as the boxes cut to it are: a box of that space against
        //  the outer one's would be cut where it is not)
        clips.append(Self.bounds(of: visible, through: back))
        draw(&self)
        clips.removeLast()
        windowToLocal = before
    }

    /// The box that holds `rect` as `projection` puts it; the whole plane when a corner of it has no place.
    private static func bounds(of rect: CGRect, through projection: Projection) -> CGRect {
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY),
        ].compactMap { projection.apply($0) }
        guard corners.count == 4, corners.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else {
            return CGRect(x: -1e9, y: -1e9, width: 2e9, height: 2e9)
        }
        let xs = corners.map(\.x)
        let ys = corners.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }

    /// Cuts `windowVisible` to a clip placed at `rect`, in the window's own space or one only scaled, moved or turned in
    /// the plane from it (there the box of the clip as the window sees it: exact for a scale, wider for a turn); a clip in
    /// a space seen in perspective leaves it as it is. Returns what it was.
    private mutating func narrowWindowVisible(to rect: CGRect) -> CGRect? {
        let before = windowVisible
        let m = windowToLocal.matrix
        if windowToLocal == .identity {
            windowVisible = (before ?? visible).intersection(rect)
        } else if m[6] == 0, m[7] == 0, let toWindow = windowToLocal.inverted() {
            let seen = Self.bounds(of: rect, through: toWindow)
            windowVisible = (before ?? Self.bounds(of: visible, through: toWindow)).intersection(seen)
        }
        return before
    }

    mutating func clipped(
        _ rect: CGRect, radius: Double = 0, continuous: Bool = false, _ draw: (inout PaintCanvas) -> Void
    ) {
        let outer = narrowWindowVisible(to: rect)
        clips.append(visible.intersection(rect))
        painter.clip(.rounded(rect, radius, continuous: continuous))
        draw(&self)
        painter.unclip()
        clips.removeLast()
        windowVisible = outer
    }

    /// What is drawn is cut to an outline, which lies in `rect`.
    mutating func clipped(to outline: Path, in rect: CGRect, _ draw: (inout PaintCanvas) -> Void) {
        let outer = narrowWindowVisible(to: rect)
        clips.append(visible.intersection(rect))
        painter.clip(ListPath(cgPath: outline.cgPath))
        draw(&self)
        painter.unclip()
        clips.removeLast()
        windowVisible = outer
    }

    mutating func region(_ id: String, _ rect: CGRect, _ change: (inout Region) -> Void) {
        let shown = visible.intersection(rect)
        guard !shown.isNull, shown.width > 0, shown.height > 0 else { return }
        var region = Region(id: id, rect: shown, frame: rect, layer: layer)
        if windowToLocal != .identity {
            region.unmap = windowToLocal
            region.windowVisible = windowVisible
        }
        change(&region)
        regions.append(region)
    }

    /// Every part placed since `index` that takes keys offers them to `handler` too.
    mutating func handleKeys(after index: Int, _ handler: @escaping @MainActor (Int, Bool, Bool) -> Bool) {
        for place in regions.indices.dropFirst(index) { regions[place].keys?.handlers.append(handler) }
    }

    /// The same for the characters typed.
    mutating func handleText(after index: Int, _ handler: @escaping @MainActor (String) -> Bool) {
        for place in regions.indices.dropFirst(index) { regions[place].keys?.textHandlers.append(handler) }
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
