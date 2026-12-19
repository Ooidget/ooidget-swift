public import Foundation

public enum CGLineCap: Int32, Sendable { case butt, round, square }
public enum CGLineJoin: Int32, Sendable { case miter, round, bevel }

/// Core Graphics' context as far as outlines go: a state of colours, line and transform over a draw list. Not tied to an
/// actor: Core Graphics' contexts are drawn into on any thread, one at a time.
public final class CGContext {
    /// x' = a x + c y + tx, y' = b x + d y + ty.
    package typealias Matrix = (a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double)

    struct State {
        var matrix: Matrix = (1, 0, 0, 1, 0, 0)
        /// Whether what is drawn is a mirror image of the screen, top for bottom (`_mirrorScreen`).
        var mirrored = false
        /// What fills, lines and shadows are multiplied by (`setAlpha`).
        var alpha = 1.0
        var dash: (phase: CGFloat, lengths: [CGFloat])?
        /// A shadow's offset in the base space (y up), its blur and colour (`setShadow`).
        var shadow: (offset: CGSize, blur: CGFloat, color: _RGBA)?
        var fillRule = CGPathFillRule.winding
        var fill = _RGBA(0, 0, 0)
        var stroke = _RGBA(0, 0, 0)
        var lineWidth = 1.0
        var cap = Painter.Cap.butt
        var join = Painter.Join.miter
        /// How many groups (clips, transparency layers) were open when this state was current.
        var groups = 0
    }

    var state = State()
    /// Where a line of text is drawn from and how its glyphs are turned (`CTLineDraw`): not part of the saved state.
    public var textMatrix = CGAffineTransform.identity
    public var textPosition = CGPoint.zero
    /// The colour fills take now.
    package var _fillColor: _RGBA { state.fill }
    private var saved: [State] = []
    var path = ListPath()
    package var painter: Painter
    /// The pictures this context's list names, to be given to what shows the list.
    package var pictureNames: Set<String> = []
    /// The names drawn since the pixels last showed what was drawn, those already given to a bitmap's renderer, and the
    /// live pictures held until drawn (nothing else may hold them by then).
    var newPictures: Set<String> = []
    private var sentPictures: Set<String> = []
    var heldPictures: [CGImage] = []
    /// Whether a drawing into the pixels has failed: they do not show all that was drawn.
    package private(set) var _drawFailed = false
    /// How finely images are resampled: kept (the draw list samples them its own way).
    public var interpolationQuality = CGInterpolationQuality.default

    /// A bitmap's pixels, when it is one.
    let bitmap: Bitmap?
    /// What maps the context's own space to the draw list's: a bitmap's flip (y up from its bottom left, where a draw
    /// list is y down from its top left). Not part of `ctm`, which starts as the identity, as Apple's.
    private var base: Matrix = (1, 0, 0, 1, 0, 0)
    /// The groups open now (clips and transparency layers), in the order they were opened: the bytes that open each, and
    /// the one that closes it.
    var openGroups: [(opening: Range<Int>, closer: UInt8)] = []
    /// How much of the list a bitmap's pixels show, and the clips that were open at that point.
    private var drawnTo = 0
    private var openGroupsDrawn: [(opening: Range<Int>, closer: UInt8)] = []
    /// What the list drawn since then can reach, in the list's space; nil for nothing.
    var pending: CGRect?

    package init(painter: Painter = Painter()) {
        self.painter = painter
        bitmap = nil
    }

    /// A bitmap context: 8 bits a component in RGB, with alpha premultiplied or skipped, in either byte order. Drawn by
    /// the renderer installed in `_CGRasterizer` when the context is made: nil where there is none, and for a layout,
    /// colour space or size it does not take, as Apple's returns nil for those. Components are drawn as given: colours
    /// are not converted to a linear or Display P3 space.
    ///
    /// Each drawing call is drawn into the pixels right away when they are the caller's, or once `data` has been asked
    /// for; else when they are read (`makeImage()`, `data`). Pixels written by the caller are drawn over, never undone.
    public init?(
        data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int,
        space: CGColorSpace, bitmapInfo: UInt32
    ) {
        guard let renderer = _CGRasterizer.draw, width > 0, height > 0, bitsPerComponent == 8,
            space.numberOfComponents == 3, let layout = Bitmap.Layout(CGBitmapInfo(rawValue: bitmapInfo))
        else { return nil }
        let (least, overflow) = width.multipliedReportingOverflow(by: 4)
        let rowBytes = bytesPerRow == 0 ? least : bytesPerRow
        guard !overflow, rowBytes >= least, !rowBytes.multipliedReportingOverflow(by: height).overflow else {
            return nil
        }
        bitmap = Bitmap(
            data: data, width: width, height: height, bytesPerRow: rowBytes, layout: layout,
            info: CGBitmapInfo(rawValue: bitmapInfo), space: space, renderer: renderer)
        painter = Painter()
        base = (1, 0, 0, -1, 0, Double(height))
    }

    public var width: Int { bitmap?.width ?? 0 }
    public var height: Int { bitmap?.height ?? 0 }
    public var bytesPerRow: Int { bitmap?.bytesPerRow ?? 0 }
    public var bitsPerComponent: Int { bitmap == nil ? 0 : 8 }
    public var bitsPerPixel: Int { bitmap == nil ? 0 : 32 }
    public var bitmapInfo: CGBitmapInfo { bitmap?.info ?? [] }
    public var alphaInfo: CGImageAlphaInfo { bitmap?.info.alphaInfo ?? .none }
    public var colorSpace: CGColorSpace? { bitmap?.space }

    /// A bitmap's pixels, with everything drawn so far; from now on each drawing call is drawn into them at once.
    public var data: UnsafeMutableRawPointer? {
        guard let bitmap else { return nil }
        bitmap.drawsAtOnce = true
        drawPending(into: bitmap)
        return bitmap.data
    }

    /// A bitmap's pixels as a picture; nil for a context that is no bitmap, or when they could not be drawn.
    public func makeImage() -> CGImage? {
        guard let bitmap, drawPending(into: bitmap) else { return nil }
        let bytes = [UInt8](UnsafeRawBufferPointer(start: bitmap.data, count: bitmap.bytesPerRow * bitmap.height))
        return CGImage(
            width: bitmap.width, height: bitmap.height, bytesPerRow: bitmap.bytesPerRow, bitmapInfo: bitmap.info,
            colorSpace: bitmap.space, pixels: bytes)
    }

    /// Draws what the pixels do not show yet over them as they are now; whether it could (and says so when not).
    @discardableResult private func drawPending(into bitmap: Bitmap) -> Bool {
        guard painter.bytes.count > drawnTo else { return true }
        // (only what the new drawing reaches is drawn and read again: whole pixels, one more for antialiasing)
        let whole = CGRect(x: 0, y: 0, width: bitmap.width, height: bitmap.height)
        let reach = (pending ?? .null).insetBy(dx: -1, dy: -1).intersection(whole)
        pending = nil
        guard !reach.isNull, !reach.isEmpty else {
            newPictures = []
            drawnTo = painter.bytes.count
            openGroupsDrawn = openGroups
            return true
        }
        let region = _CGRasterizer.Region(
            x: Int(reach.minX.rounded(.down)), y: Int(reach.minY.rounded(.down)),
            width: Int(reach.maxX.rounded(.up)) - Int(reach.minX.rounded(.down)),
            height: Int(reach.maxY.rounded(.up)) - Int(reach.minY.rounded(.down)))
        // (the groups open where the last drawing stopped are opened again; those open now are closed, last first)
        var list: [UInt8] = []
        for group in openGroupsDrawn { list += painter.bytes[group.opening] }
        list += painter.bytes[drawnTo...]
        list += openGroups.reversed().map(\.closer)
        let pictures = newPictures.union(pictureNames.subtracting(sentPictures))
        sentPictures.formUnion(pictures)
        newPictures = []
        defer { heldPictures = [] }
        guard bitmap.draw(list, region, pictures: pictures) else {
            _drawFailed = true
            _report("the bitmap's renderer could not draw what was drawn into it")
            return false
        }
        drawnTo = painter.bytes.count
        openGroupsDrawn = openGroups
        return true
    }

    /// After a drawing call: pixels that show each call get it.
    package func drawn() {
        // (a transparency layer is drawn whole as it ends: drawn in pieces, each would blend on its own)
        guard let bitmap, bitmap.drawsAtOnce, !openGroups.contains(where: { $0.closer == Painter.popOpacityCommand })
        else { return }
        drawPending(into: bitmap)
    }

    public func saveGState() { saved.append(state) }

    /// How many states are saved: a view's drawing is held to the depth it began at.
    package var depth: Int { saved.count }

    /// Restores states until `depth` are saved: what a view saved and never restored must not shift those after it.
    /// Says so when it had to.
    package func restore(toDepth depth: Int) {
        guard saved.count > depth else { return }
        _reportUnbalanced("\(saved.count - depth) saveGState without a restoreGState")
        while saved.count > depth { restoreGState() }
    }

    public func restoreGState() {
        guard let before = saved.popLast() else { return _reportUnbalanced("restoreGState with nothing saved") }
        closeGroups(to: before.groups)
        // (a transparency layer whose state this was is closed with it)
        layers.removeAll { $0 >= saved.count }
        state = before
    }

    public func translateBy(x: CGFloat, y: CGFloat) { concatenate((1, 0, 0, 1, Double(x), Double(y))) }
    public func scaleBy(x: CGFloat, y: CGFloat) { concatenate((Double(x), 0, 0, Double(y), 0, 0)) }
    public func rotate(by angle: CGFloat) {
        let (sine, cosine) = (sin(Double(angle)), cos(Double(angle)))
        concatenate((cosine, sine, -sine, cosine, 0, 0))
    }

    /// What is drawn from now on is mapped by `m`, then as before.
    package func concatenate(_ m: Matrix) {
        let now = state.matrix
        state.matrix = (
            now.a * m.a + now.c * m.b, now.b * m.a + now.d * m.b, now.a * m.c + now.c * m.d, now.b * m.c + now.d * m.d,
            now.a * m.tx + now.c * m.ty + now.tx, now.b * m.tx + now.d * m.ty + now.ty
        )
    }

    public func setLineWidth(_ width: CGFloat) { state.lineWidth = Double(width) }
    public func setLineCap(_ cap: CGLineCap) { state.cap = Painter.Cap(rawValue: UInt8(cap.rawValue)) ?? .butt }
    public func setLineJoin(_ join: CGLineJoin) { state.join = Painter.Join(rawValue: UInt8(join.rawValue)) ?? .miter }
    package func setFill(_ color: _RGBA) { state.fill = color }
    package func setStroke(_ color: _RGBA) { state.stroke = color }
    public func setFillColor(_ color: CGColor) { state.fill = color._rgba }
    public func setStrokeColor(_ color: CGColor) { state.stroke = color._rgba }
    public func setFillColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        state.fill = _RGBA(Double(red), Double(green), Double(blue), Double(alpha))
    }
    public func setStrokeColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        state.stroke = _RGBA(Double(red), Double(green), Double(blue), Double(alpha))
    }
    public func setFillColor(gray: CGFloat, alpha: CGFloat) {
        state.fill = _RGBA(Double(gray), Double(gray), Double(gray), Double(alpha))
    }
    public func setStrokeColor(gray: CGFloat, alpha: CGFloat) {
        state.stroke = _RGBA(Double(gray), Double(gray), Double(gray), Double(alpha))
    }

    /// The transform from user space to the context's own, as `concatenate` and the others have made it.
    public var ctm: CGAffineTransform {
        let m = state.matrix
        return CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d, tx: m.tx, ty: m.ty)
    }
    public func concatenate(_ transform: CGAffineTransform) {
        concatenate(
            (
                Double(transform.a), Double(transform.b), Double(transform.c), Double(transform.d),
                Double(transform.tx),
                Double(transform.ty)
            ))
    }

    /// The path's outline added to the one being built.
    public func addPath(_ added: CGPath) {
        var from = CGPoint.zero
        for element in added.elements {
            switch element {
            case .move(let p):
                path.verbs.append(.move(Double(p.x), Double(p.y)))
                from = p
            case .line(let p):
                path.verbs.append(.line(Double(p.x), Double(p.y)))
                from = p
            case .quad(let c, let p):
                // (the same curve as a cubic: its controls two thirds of the way to the quadratic's)
                let c1 = CGPoint(x: from.x + (c.x - from.x) * 2 / 3, y: from.y + (c.y - from.y) * 2 / 3)
                let c2 = CGPoint(x: p.x + (c.x - p.x) * 2 / 3, y: p.y + (c.y - p.y) * 2 / 3)
                addCurve(to: p, control1: c1, control2: c2)
                from = p
            case .curve(let c1, let c2, let p):
                addCurve(to: p, control1: c1, control2: c2)
                from = p
            case .close:
                path.verbs.append(.close)
            }
        }
    }

    public func beginPath() { path = ListPath() }
    public func move(to point: CGPoint) { path.verbs.append(.move(Double(point.x), Double(point.y))) }
    public func addLine(to point: CGPoint) { path.verbs.append(.line(Double(point.x), Double(point.y))) }
    public func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {
        path.verbs.append(
            .cubic(
                Double(control1.x), Double(control1.y), Double(control2.x), Double(control2.y), Double(end.x),
                Double(end.y)))
    }
    public func closePath() { path.verbs.append(.close) }
    public func addRect(_ rect: CGRect) { path.verbs += ListPath.rounded(rect, 0).verbs }
    public func addEllipse(in rect: CGRect) {
        path.verbs += ListPath.rounded(rect, x: Double(rect.width) / 2, y: Double(rect.height) / 2).verbs
    }

    public func fillPath() {
        fill(path)
        beginPath()
    }
    public func strokePath() {
        stroke(path, width: state.lineWidth, cap: state.cap, join: state.join)
        beginPath()
    }
    public func clip() {
        clip(to: path)
        beginPath()
    }
    public func fill(_ rect: CGRect) { fill(ListPath.rounded(rect, 0)) }
    public func stroke(_ rect: CGRect) {
        stroke(ListPath.rounded(rect, 0), width: state.lineWidth, cap: state.cap, join: state.join)
    }
    public func clip(to rect: CGRect) { clip(to: ListPath.rounded(rect, 0)) }

    package func fill(_ outline: ListPath) {
        guard !outline.verbs.isEmpty, state.fill.alpha * state.alpha > 0 else { return }
        var shape = mapped(outline)
        shape.evenOdd = outline.evenOdd
        castShadow(shape, alpha: state.fill.alpha)
        painter.fill(shape, state.fill.times(state.alpha))
        reaches(shape, pad: 0)
        drawn()
    }

    /// The state's shadow, cast by a shape in the list's space, under what is drawn next.
    /// `alpha`: what is drawn's own, which its shadow is as dark as.
    package func castShadow(_ shape: ListPath, alpha: Double = 1) {
        guard let shadow = state.shadow, shadow.color.alpha * state.alpha * alpha > 0 else { return }
        // (Core Graphics' blur is about two of a Gaussian's sigmas; the host blurs no more than 1000)
        let sigma = min(Double(shadow.blur) / 2, 1000)
        painter.shadow(
            shape, shadow.color.times(state.alpha * alpha), sigma: sigma, dx: Double(shadow.offset.width),
            dy: -Double(shadow.offset.height))
        var moved = shape
        moved.verbs = shape.verbs.map { verb in
            let (dx, dy) = (Double(shadow.offset.width), -Double(shadow.offset.height))
            switch verb {
            case .move(let x, let y): return .move(x + dx, y + dy)
            case .line(let x, let y): return .line(x + dx, y + dy)
            case .cubic(let a, let b, let c, let d, let e, let f):
                return .cubic(a + dx, b + dy, c + dx, d + dy, e + dx, f + dy)
            case .close: return .close
            }
        }
        reaches(moved, pad: sigma * 3)
    }

    package func stroke(_ outline: ListPath, width: Double, cap: Painter.Cap, join: Painter.Join) {
        guard !outline.verbs.isEmpty, state.stroke.alpha * state.alpha > 0, width > 0 else { return }
        // (a line is as wide as the transform scales areas; one stretched one way only is drawn evenly)
        let m = device
        var outline = outline
        if let dash = state.dash {
            outline = ListPath(cgPath: outline.cgPath.copy(dashingWithPhase: dash.phase, lengths: dash.lengths))
            guard !outline.verbs.isEmpty else { return }
        }
        let shape = mapped(outline)
        let drawnWidth = width * abs(m.a * m.d - m.b * m.c).squareRoot()
        if state.shadow != nil {
            let lineCap: CGLineCap = cap == .round ? .round : cap == .square ? .square : .butt
            let lineJoin: CGLineJoin = join == .round ? .round : join == .bevel ? .bevel : .miter
            let outline = ListPath(
                cgPath: outline.cgPath.copy(
                    strokingWithWidth: width, lineCap: lineCap, lineJoin: lineJoin, miterLimit: 10))
            castShadow(mapped(outline), alpha: state.stroke.alpha)
        }
        painter.stroke(shape, state.stroke.times(state.alpha), width: drawnWidth, cap: cap, join: join)
        // (a mitred corner reaches as far as the renderer's limit, ten times the half width, lets it)
        reaches(
            shape, pad: join == .miter ? drawnWidth * 5 : drawnWidth / 2 + drawnWidth / 2 * (cap == .square ? 0.5 : 0))
        drawn()
    }

    package func clip(to outline: ListPath) {
        let start = painter.bytes.count
        var shape = mapped(outline)
        shape.evenOdd = outline.evenOdd
        painter.clip(shape)
        openGroups.append((start..<painter.bytes.count, Painter.unclipCommand))
        state.groups = openGroups.count
    }

    /// A draw list written in this context's coordinates.
    package func draw(list: [UInt8]) {
        painter.pushTransform(device)
        painter.append(list)
        painter.popTransform()
        // (another list's reach is not read: all of it)
        if let bitmap { pending = CGRect(x: 0, y: 0, width: bitmap.width, height: bitmap.height) }
        drawn()
    }

    /// The groups of states never restored are closed, so that the list stays balanced.
    package func finish() {
        closeGroups(to: 0)
        saved = []
        layers = []
        state = State()
    }

    /// The saved depths transparency layers began at, innermost last.
    var layers: [Int] = []

    /// Closes the groups opened since `count` were open, last first, each with its own closing command.
    func closeGroups(to count: Int) {
        while openGroups.count > count, let group = openGroups.popLast() {
            if group.closer == Painter.unclipCommand { painter.unclip() } else { painter.append([group.closer]) }
        }
        state.groups = min(state.groups, openGroups.count)
    }

    /// A bitmap's pending drawing reaches the shape's box (its control points'), and `pad` round it.
    func reaches(_ shape: ListPath, pad: Double) {
        guard bitmap != nil else { return }
        var low = (x: Double.infinity, y: Double.infinity)
        var high = (x: -Double.infinity, y: -Double.infinity)
        func take(_ x: Double, _ y: Double) {
            low = (min(low.x, x), min(low.y, y))
            high = (max(high.x, x), max(high.y, y))
        }
        for verb in shape.verbs {
            switch verb {
            case .move(let x, let y), .line(let x, let y): take(x, y)
            case .cubic(let a, let b, let c, let d, let e, let f):
                take(a, b)
                take(c, d)
                take(e, f)
            case .close: break
            }
        }
        guard low.x.isFinite, low.y.isFinite, high.x.isFinite, high.y.isFinite else { return }
        let box = CGRect(
            x: low.x - pad, y: low.y - pad, width: high.x - low.x + 2 * pad, height: high.y - low.y + 2 * pad)
        pending = pending.map { $0.union(box) } ?? box
    }

    /// The user's transform, then the base: user space to the draw list's.
    var device: Matrix {
        let (m, b) = (state.matrix, base)
        return (
            b.a * m.a + b.c * m.b, b.b * m.a + b.d * m.b, b.a * m.c + b.c * m.d, b.b * m.c + b.d * m.d,
            b.a * m.tx + b.c * m.ty + b.tx, b.b * m.tx + b.d * m.ty + b.ty
        )
    }

    package func mapped(_ outline: ListPath) -> ListPath {
        let m = device
        func x(_ px: Double, _ py: Double) -> Double { m.a * px + m.c * py + m.tx }
        func y(_ px: Double, _ py: Double) -> Double { m.b * px + m.d * py + m.ty }
        return ListPath(
            outline.verbs.map { verb in
                switch verb {
                case .move(let px, let py): .move(x(px, py), y(px, py))
                case .line(let px, let py): .line(x(px, py), y(px, py))
                case .cubic(let a, let b, let c, let d, let e, let f):
                    .cubic(x(a, b), y(a, b), x(c, d), y(c, d), x(e, f), y(e, f))
                case .close: .close
                }
            })
    }

    private func _reportUnbalanced(_ what: String) { _report(what) }

    private func _report(_ what: String) {
        FileHandle.standardError.write(Data("ooidget adapters: CGContext: \(what)\n".utf8))
    }
}

/// A bitmap context's pixels and their layout.
package final class Bitmap {
    /// Where each component of a pixel is in memory; the byte with no colour holds alpha, or is skipped (opaque).
    package struct Layout {
        package let red, green, blue, alpha: Int
        package let skipsAlpha: Bool

        package init?(_ info: CGBitmapInfo) {
            let order = info.intersection(.byteOrderMask)
            let little = order == .byteOrder32Little
            guard order.isEmpty || order == .byteOrder32Big || little, let alpha = info.alphaInfo else { return nil }
            // (the order in memory: big-endian words read as written, little-endian ones backwards)
            let memory: [Character]
            switch alpha {
            case .premultipliedLast, .noneSkipLast: memory = little ? ["a", "b", "g", "r"] : ["r", "g", "b", "a"]
            case .premultipliedFirst, .noneSkipFirst: memory = little ? ["b", "g", "r", "a"] : ["a", "r", "g", "b"]
            default: return nil
            }
            red = memory.firstIndex(of: "r")!
            green = memory.firstIndex(of: "g")!
            blue = memory.firstIndex(of: "b")!
            self.alpha = memory.firstIndex(of: "a")!
            skipsAlpha = alpha == .noneSkipLast || alpha == .noneSkipFirst
        }

        /// The renderer's own format, when the pixels are in it.
        var native: _CGRasterizer.Format? {
            switch (red, green, blue, alpha) {
            case (0, 1, 2, 3): .rgbaPremultiplied
            case (2, 1, 0, 3): .bgraPremultiplied
            default: nil
            }
        }
    }

    let width, height, bytesPerRow: Int
    let layout: Layout
    let info: CGBitmapInfo
    let space: CGColorSpace
    let data: UnsafeMutableRawPointer
    /// Whether the pixels are the caller's (else this context's, freed with it).
    private let callers: Bool
    /// Whether each drawing call is drawn into the pixels at once: the caller's pixels, or once `data` was handed out.
    var drawsAtOnce: Bool
    /// The renderer there was when the context was made.
    private let renderer: _CGRasterizer.Draw

    init(
        data: UnsafeMutableRawPointer?, width: Int, height: Int, bytesPerRow: Int, layout: Layout, info: CGBitmapInfo,
        space: CGColorSpace, renderer: @escaping _CGRasterizer.Draw
    ) {
        (self.width, self.height, self.bytesPerRow, self.layout, self.info, self.space, self.renderer) =
            (width, height, bytesPerRow, layout, info, space, renderer)
        if let data {
            self.data = data
            callers = true
        } else {
            self.data = UnsafeMutableRawPointer.allocate(byteCount: bytesPerRow * height, alignment: 16)
            self.data.initializeMemory(as: UInt8.self, repeating: 0, count: bytesPerRow * height)
            callers = false
        }
        drawsAtOnce = callers
    }

    deinit { if !callers { data.deallocate() } }

    /// The list drawn over the pixels as they are. In the renderer's own format they are drawn in place; else through a
    /// copy in RGBA. A skipped alpha byte is drawn as opaque, and left so.
    func draw(_ list: [UInt8], _ region: _CGRasterizer.Region, pictures: Set<String>) -> Bool {
        if layout.skipsAlpha { setOpaque(data, bytesPerRow, index: layout.alpha) }
        if let format = layout.native {
            let done = renderer(list, width, height, bytesPerRow, data, format, region, pictures)
            if layout.skipsAlpha { setOpaque(data, bytesPerRow, index: layout.alpha) }
            return done
        }
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let order = [layout.red, layout.green, layout.blue, layout.alpha]
        copy(order: order, toRGBA: true, &rgba)
        let done = rgba.withUnsafeMutableBytes {
            renderer(list, width, height, width * 4, $0.baseAddress!, .rgbaPremultiplied, region, pictures)
        }
        if done { copy(order: order, toRGBA: false, &rgba) }
        if layout.skipsAlpha { setOpaque(data, bytesPerRow, index: layout.alpha) }
        return done
    }

    private func setOpaque(_ pixels: UnsafeMutableRawPointer, _ rowBytes: Int, index: Int) {
        for y in 0..<height {
            let row = pixels.advanced(by: y * rowBytes).assumingMemoryBound(to: UInt8.self)
            for x in 0..<width { row[x * 4 + index] = 255 }
        }
    }

    /// The pixels to RGBA (`toRGBA`) or back, `order` saying where R, G, B and A are in theirs.
    private func copy(order: [Int], toRGBA: Bool, _ rgba: inout [UInt8]) {
        for y in 0..<height {
            let row = data.advanced(by: y * bytesPerRow).assumingMemoryBound(to: UInt8.self)
            for x in 0..<width {
                for (component, at) in order.enumerated() {
                    if toRGBA {
                        rgba[(y * width + x) * 4 + component] = row[x * 4 + at]
                    } else {
                        row[x * 4 + at] = rgba[(y * width + x) * 4 + component]
                    }
                }
            }
        }
    }
}
