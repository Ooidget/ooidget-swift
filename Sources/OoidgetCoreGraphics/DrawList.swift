public import Foundation

/// An outline in the draw list's verbs.
package struct ListPath {
    package enum Verb: Equatable {
        case move(Double, Double)
        case line(Double, Double)
        case cubic(Double, Double, Double, Double, Double, Double)
        case close
    }
    package var verbs: [Verb] = []
    /// Filled by the even-odd rule (else by winding).
    package var evenOdd = false

    package init(_ verbs: [Verb] = []) { self.verbs = verbs }

    /// A rectangle with rounded corners, circular or Apple's continuous ones (where there is room: Corners.swift, which
    /// says what `grownBy` is).
    package static func rounded(_ r: CGRect, _ radius: Double, continuous: Bool = false, grownBy growth: Double = 0)
        -> ListPath
    {
        let radius = max(0, min(radius, Double(r.width) / 2, Double(r.height) / 2))
        let edge = r.insetBy(dx: growth, dy: growth).size
        // (asked here too: a circular corner stays this list's quarter cubic, which `addRoundedBox` would start and
        //  round off otherwise)
        guard continuous, radius > 0, CornerSizes.hasRoomForContinuous(radius: radius - growth, in: edge) else {
            return rounded(r, x: radius, y: radius)
        }
        let made = CGMutablePath()
        made.addRoundedBox(
            r, corners: CornerSizes(CGSize(width: radius, height: radius)), continuous: true, grownBy: growth)
        return ListPath(cgPath: made)
    }

    /// A rectangle with elliptical corners; with radii of half its sides, an ellipse.
    package static func rounded(_ r: CGRect, x radiusX: Double, y radiusY: Double) -> ListPath {
        let x0 = Double(r.minX)
        let y0 = Double(r.minY)
        let x1 = Double(r.maxX)
        let y1 = Double(r.maxY)
        let rx = max(0, min(radiusX, Double(r.width) / 2))
        let ry = max(0, min(radiusY, Double(r.height) / 2))
        guard rx > 0, ry > 0 else {
            return ListPath([.move(x0, y0), .line(x1, y0), .line(x1, y1), .line(x0, y1), .close])
        }
        // (a quarter ellipse as a cubic: its control points this far from the corner along the tangents)
        let kx = rx * (1 - 0.5522847498)
        let ky = ry * (1 - 0.5522847498)
        return ListPath([
            .move(x0 + rx, y0), .line(x1 - rx, y0), .cubic(x1 - kx, y0, x1, y0 + ky, x1, y0 + ry),
            .line(x1, y1 - ry), .cubic(x1, y1 - ky, x1 - kx, y1, x1 - rx, y1),
            .line(x0 + rx, y1), .cubic(x0 + kx, y1, x0, y1 - ky, x0, y1 - ry),
            .line(x0, y0 + ry), .cubic(x0, y0 + ky, x0 + kx, y0, x0 + rx, y0), .close,
        ])
    }
}

/// A draw list being written: the bytes of ooidget-swift's host patch (its DrawList.h).
package struct Painter {
    package private(set) var bytes: [UInt8] = []
    /// The transforms in force, each already composed with those under it.
    private var transforms: [CGAffineTransform] = []
    /// The groups open that read what is drawn in them to say how far it reaches: where each says its area, its blur or
    /// its projection, and what the groups under it reached when it was opened.
    private var groups: [Group] = []
    private struct Group {
        var at: Int
        var sigma = 0.0
        var projection: Projection?
        var offset = CGSize.zero
        var area = CGRect.null
        var outer: [CGRect] = []
    }
    /// The changes of colour open, the outermost first.
    private var colourEffects: [ColourEffect] = []
    /// A shadow each item drawn casts by itself.
    private struct Cast {
        var colour: _RGBA
        var sigma, dx, dy: Double
    }
    /// The shadows the next item casts, the outermost first, and how much of it is seen.
    private var casts: [Cast] = []
    private var fade = 1.0
    /// How the next item is put onto what is under it, and how many were put other than over it.
    private var blend = Blend.normal
    private var blended = 0
    /// The groups open that may have to be one picture (`beginPicture`): `blended` when each began.
    private var pictures: [Int] = []
    private struct Mode {
        var at: Int
        var blend: Blend
        /// What is written there when the blend goes further out: a mask cuts all there is in the group it is in, so the
        /// group of what is masked stays.
        var without = Blend.none
    }
    /// What is masked, open.
    private struct Masked {
        /// How many items were open round its own.
        var items: Int
        /// Where the mode of its outermost group is written, and the mode asked for round it.
        var mode: Mode
        /// What is masked round it, when this is put there by itself.
        var outer: Int?
        /// The blends asked for in it and where each is written, and whether a thing in it is put there by none.
        var blends: [Mode] = []
        var isPlain = false
    }
    private var masked: [Masked] = []
    /// For each mask open, whether a group was kept round its item.
    private var kept: [Bool] = []
    /// What is masked round the next thing, when that is put there by itself and not in another thing.
    private var maskedRound: Int? {
        guard let last = masked.indices.last, !items[masked[last].items...].contains(where: \.isThing) else {
            return nil
        }
        return last
    }
    private mutating func note(_ blend: Mode?, in outer: Int) {
        if let blend { masked[outer].blends.append(blend) } else { masked[outer].isPlain = true }
    }
    /// For each item open, what was in force round it, whether a group of the list fades it, and how far its shadows reach
    /// in the coordinates of the whole list.
    private var items: [(casts: [Cast], fade: Double, isFaded: Bool, reach: Double, blend: Blend, isThing: Bool)] = []
    /// For each fade open, how much was seen round it.
    private var faded: [Double] = []
    /// The fade of the command being written, when its own colours take it.
    private var ownFade = 1.0
    /// For each transform open, the shadows in force round it when it only scales; nil when what it holds is one item.
    private var scaled: [[Cast]?] = []

    package init() {}

    /// What is drawn until `endItem` is one item: it casts the shadows in force (`pushCast`) as one, it and they are seen as
    /// much as the fades in force say (`pushFade`), and what is in it has none of its own.
    ///
    /// With `apart`, nothing in it covers another thing in it: each may be faded by itself, and no group is kept for that.
    package mutating func beginItem(apart: @autoclosure () -> Bool = false) {
        if casts.isEmpty, fade == 1 || apart() { return open(fading: false) }
        open(fading: fade < 1)
        fade = 1
    }
    /// A command of its own colours: with no shadow they take the fade, and no group is kept for that.
    private mutating func beginColours() {
        guard casts.isEmpty else { return beginItem() }
        open(fading: false)
        ownFade = fade
        fade = 1
    }
    /// A clip, a blur, a turn or a projection: it casts a shadow as one, and the fade goes on to each thing in it. (A scale
    /// lets shadows through too, and does not scale them.)
    /// `lets`: what is in it is put onto what is under it, each thing as the blend in force says (else all of it as one).
    private mutating func beginHolder(lets blends: Bool = false) {
        open(fading: false, isThing: !(blends && casts.isEmpty))
    }
    /// `isThing`: it is put onto what is under it, and does not only hold things that are.
    private mutating func open(fading: Bool, isThing: Bool = true) {
        if isThing, let outer = maskedRound {
            note(blend == .normal ? nil : Mode(at: bytes.count + 1, blend: blend), in: outer)
        }
        items.append((casts, fade, fading, casts.isEmpty ? 0 : Self.reach(casts) * stretch.most, blend, isThing))
        if isThing, blend != .normal {
            pushGroup(blend)
            blended += 1
            blend = .normal
        }
        if fading { pushOpacity(fade) }
        for c in casts { pushShadow(c.colour, sigma: c.sigma, dx: c.dx, dy: c.dy) }
        casts = []
    }
    package mutating func endItem() {
        ownFade = 1
        guard let item = items.popLast() else { return }
        (casts, fade) = (item.casts, item.fade)
        for _ in casts { popShadow() }
        if item.isFaded { popOpacity() }
        if item.isThing, item.blend != .normal { popGroup() }
        blend = item.blend
    }
    /// How a group is put onto what is under it, by the host's numbers (its Blend.h).
    package enum Blend: UInt8 {
        case normal, multiply, screen, overlay, darken, lighten, colourDodge, colourBurn, hardLight
        case difference = 10
        case exclusion, hue, saturation, colour, luminosity, plusLighter
        /// Core Graphics' soft light, which is not a page's.
        case softLight, plusDarker, sourceAtop, destinationOver, destinationOut
        /// What is under it is kept as far as it covers: a mask.
        case destinationIn
        /// No group: what is in it is drawn as if it were not there. (What a group turned out not to be needed for: its
        /// bytes stay, since those after them are known by their places.)
        case none = 255
    }
    /// Each item drawn until `popBlend` is put onto what is under it by this, as on the Mac; a blend asked for inside
    /// another is the one in force.
    package mutating func pushBlend(_ next: Blend) -> Blend {
        defer { blend = next }
        return blend
    }
    package mutating func popBlend(_ before: Blend) { blend = before }

    /// What follows until `popGroup` is one picture, put by `blend` onto what is under it.
    private mutating func pushGroup(_ blend: Blend) {
        command(.pushGroup)
        integer(blend.rawValue)
        groups.append(Group(at: bytes.count))
        for _ in 0..<4 { number(0) }
    }
    private mutating func popGroup() {
        command(.popGroup)
        guard let group = groups.popLast(), !group.area.isNull else { return }
        // (one that is none reaches nowhere said: it stays the same as what is in it moves)
        guard bytes[group.at - 1] != Blend.none.rawValue else { return }
        write(reach: inForce(group.area), at: group.at)
    }
    /// An area of the list's own coordinates in those now in force, with the pixel its edge is softened over.
    private func inForce(_ area: CGRect) -> CGRect {
        area.applying((transforms.last ?? .identity).inverted()).insetBy(dx: -1, dy: -1).integral
    }

    /// What follows until `endPicture` is one item, and one picture to a blend in it: what is under it is not blended with.
    package mutating func beginPicture() {
        beginItem()
        pictures.append(blended)
        pushGroup(.none)
    }
    package mutating func endPicture() {
        // (only with a blend in it is a picture of it needed)
        if let before = pictures.popLast(), blended > before, let group = groups.last {
            bytes[group.at - 1] = Blend.normal.rawValue
        }
        popGroup()
        endItem()
    }

    /// What follows until `endMasked` is one item, seen as far as what is drawn between `beginMask` and `endMasked` covers.
    package mutating func beginMasked() {
        let outer = maskedRound
        let round = blend
        // (a blend that goes out through the mask goes out through the item's shadows and fade too: a group for it, round
        //  those)
        let keeps = round == .normal && (!casts.isEmpty || fade < 1)
        let at = bytes.count + 1
        if keeps { pushGroup(.none) }
        kept.append(keeps)
        items.append(([], 1, false, 0, .normal, true))  // (what is opened now is noted when the mask begins)
        beginItem()
        items.remove(at: items.count - 2)
        // (with nothing round it, what is masked is itself the outermost)
        let mode =
            keeps || round != .normal
            ? Mode(at: at, blend: round) : Mode(at: bytes.count + 1, blend: .normal, without: .normal)
        pushGroup(.normal)
        masked.append(Masked(items: items.count, mode: mode, outer: outer))
    }
    package mutating func beginMask() {
        if let content = masked.popLast() {
            var mode = content.mode
            // (a blend in what is masked goes out through the mask, as on the Mac. Only where all of it is blended by one
            //  mode; else each is blended with what of it is under it)
            if !content.isPlain, let blend = content.blends.first?.blend,
                content.blends.allSatisfy({ $0.blend == blend })
            {
                for inner in content.blends { bytes[inner.at] = inner.without.rawValue }
                mode.blend = blend
                bytes[mode.at] = blend.rawValue
            }
            if let outer = content.outer { note(mode.blend == .normal ? nil : mode, in: outer) }
        }
        pushGroup(.destinationIn)
        groups[groups.count - 1].outer = groups.dropLast().map(\.area)
    }
    package mutating func endMasked() {
        guard groups.count >= 2 else { return }
        let mask = groups[groups.count - 1]
        // (the groups round it reach as far as what is masked does, where the mask covers it)
        for index in mask.outer.indices { groups[index].area = mask.outer[index] }
        let content = groups.count - 2
        let seen = groups[content].area.intersection(mask.area)
        groups[content].area = seen
        groups[content + 1].area = seen
        popGroup()
        popGroup()
        endItem()
        if kept.popLast() == true { popGroup() }
    }

    /// Each item drawn until `popCast` casts this shadow, its colour changed as those open round it say and not by those in it.
    package mutating func pushCast(_ c: _RGBA, sigma: Double, dx: Double, dy: Double) {
        casts.append(Cast(colour: ColourEffect.apply(colourEffects, to: c), sigma: sigma, dx: dx, dy: dy))
    }
    package mutating func popCast() { _ = casts.popLast() }
    /// Each item drawn until `popFade` is seen this much, as on the Mac: what one of them covers of another shows through it.
    /// (`pushOpacity` fades what follows as one picture.)
    package mutating func pushFade(_ alpha: Double) {
        faded.append(fade)
        fade *= alpha
    }
    package mutating func popFade() { fade = faded.popLast() ?? 1 }
    /// How far from itself what is drawn now may still be seen, by the shadows it casts, in the coordinates in force.
    package var castReach: Double {
        let round = items.reduce(0) { $0 + $1.reach }
        guard round > 0 else { return Self.reach(casts) }
        // (in a view turned in space, where it is seen is not said by these coordinates: anywhere)
        let least = stretch.least
        guard least > 0, !groups.contains(where: { $0.projection != nil }) else { return Self.anywhere }
        return min(Self.reach(casts) + round / least, Self.anywhere)
    }
    private static let anywhere = 5e6
    private static func reach(_ casts: [Cast]) -> Double {
        casts.reduce(0) { $0 + 3 * $1.sigma + ($1.dx * $1.dx + $1.dy * $1.dy).squareRoot() }
    }
    /// The most and the least the transform in force makes of a length of one.
    private var stretch: (most: Double, least: Double) {
        guard let t = transforms.last else { return (1, 1) }
        let (a, b, c, d) = (Double(t.a), Double(t.b), Double(t.c), Double(t.d))
        let turned = ((a + d) * (a + d) + (b - c) * (b - c)).squareRoot() / 2
        let mirrored = ((a - d) * (a - d) + (b + c) * (b + c)).squareRoot() / 2
        return (turned + mirrored, abs(turned - mirrored))
    }

    /// What a command reaches, taken into the blurred groups open.
    private mutating func reaches(_ box: @autoclosure () -> CGRect) {
        guard !groups.isEmpty else { return }
        let reached = box().applying(transforms.last ?? .identity)
        for index in groups.indices { groups[index].area = groups[index].area.union(reached) }
    }
    private static func box(_ shape: ListPath) -> CGRect {
        var box = CGRect.null
        func take(_ x: Double, _ y: Double) { box = box.union(CGRect(x: x, y: y, width: 0, height: 0)) }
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
        return box
    }

    private enum Command: UInt8 {
        case pushTransform = 1
        case popTransform, pushOpacity, popOpacity, clip, unclip, fill, stroke, shadow, text, image
        case backdrop, glass, pushBlur, popBlur, pushProject, popProject, pushShadow, popShadow
        case fittedText, pushGroup, popGroup
    }

    private mutating func command(_ command: Command) { bytes.append(command.rawValue) }
    private mutating func number(_ value: Double) {
        withUnsafeBytes(of: Float(value).bitPattern.littleEndian) { bytes.append(contentsOf: $0) }
    }
    private mutating func integer<T: FixedWidthInteger>(_ value: T) {
        withUnsafeBytes(of: value.littleEndian) { bytes.append(contentsOf: $0) }
    }
    private mutating func string(_ value: String) {
        integer(UInt32(value.utf8.count))
        bytes.append(contentsOf: value.utf8)
    }
    private mutating func colour(_ c: _RGBA) {
        var c = ColourEffect.apply(colourEffects, to: c)
        c.alpha *= ownFade
        settled(c)
    }
    /// A colour as it is, whatever changes of colour are open.
    private mutating func settled(_ c: _RGBA) {
        func part(_ v: Double) -> UInt32 { v.isFinite ? UInt32((min(max(v, 0), 1) * 255).rounded()) : 0 }
        integer(part(c.red) << 24 | part(c.green) << 16 | part(c.blue) << 8 | part(c.alpha))
    }
    private mutating func path(_ path: ListPath) {
        integer(UInt8(path.evenOdd ? 1 : 0))
        integer(UInt32(path.verbs.count))
        for verb in path.verbs {
            switch verb {
            case .move(let x, let y):
                integer(UInt8(0))
                number(x)
                number(y)
            case .line(let x, let y):
                integer(UInt8(1))
                number(x)
                number(y)
            case .cubic(let a, let b, let c, let d, let e, let f):
                integer(UInt8(3))
                for value in [a, b, c, d, e, f] { number(value) }
            case .close:
                integer(UInt8(4))
            }
        }
    }
    private mutating func solid(_ c: _RGBA) {
        integer(UInt8(0))
        colour(c)
    }

    /// What a shape is filled or a line drawn with (the draw list's paints).
    package enum Paint {
        case solid(_RGBA)
        case linear(from: CGPoint, to: CGPoint, stops: [(Double, _RGBA)])
        /// Out from a centre, to a radius across and one down.
        case radial(centre: CGPoint, radiusX: Double, radiusY: Double, stops: [(Double, _RGBA)])
        /// Round a centre, from an angle over another (radians, from x towards y, in a square stretched to the size); past it the end's colour, then the
        /// start's.
        case sweep(centre: CGPoint, in: CGSize, start: Double, span: Double, stops: [(Double, _RGBA)])
        /// Rows of colours over a box, the first and last of each on its edges.
        case pixels(CGRect, columns: Int, rows: Int, [_RGBA])

        /// Whether the host takes it and it may be seen.
        var paints: Bool {
            switch self {
            case .solid: true
            case .linear(_, _, let stops), .radial(_, _, _, let stops), .sweep(_, _, _, _, let stops): !stops.isEmpty
            case .pixels(let box, let columns, let rows, let colours):
                columns > 1 && rows > 1 && columns * rows <= 1 << 18 && colours.count == columns * rows
                    && box.width > 0 && box.height > 0
            }
        }
    }
    private mutating func paint(_ paint: Paint) {
        func numbers(_ values: [Double]) { for value in values { number(value) } }
        // (the host takes 1 to 255 stops: a gradient of more is cut)
        func write(_ stops: [(Double, _RGBA)]) {
            let stops = stops.prefix(Int(UInt8.max))
            integer(UInt8(stops.count))
            for (at, c) in stops {
                number(at)
                colour(c)
            }
        }
        switch paint {
        case .solid(let c): solid(c)
        case .linear(let from, let to, let stops):
            integer(UInt8(1))
            numbers([Double(from.x), Double(from.y), Double(to.x), Double(to.y)])
            write(stops)
        case .radial(let centre, let radiusX, let radiusY, let stops):
            integer(UInt8(radiusX == radiusY ? 2 : 3))
            numbers([Double(centre.x), Double(centre.y), radiusX])
            if radiusX != radiusY { number(radiusY) }
            write(stops)
        case .sweep(let centre, let size, let start, let span, let stops):
            integer(UInt8(4))
            numbers([Double(centre.x), Double(centre.y), start, span, Double(size.width), Double(size.height)])
            write(stops)
        case .pixels(let box, let columns, let rows, let colours):
            integer(UInt8(5))
            numbers([Double(box.minX), Double(box.minY), Double(box.width), Double(box.height)])
            integer(UInt16(columns))
            integer(UInt16(rows))
            for c in colours { colour(c) }
        }
    }

    package mutating func fill(_ shape: ListPath, _ paint: Paint) {
        guard paint.paints else { return }
        beginColours()
        defer { endItem() }
        reaches(Self.box(shape))
        command(.fill)
        path(shape)
        self.paint(paint)
    }
    package mutating func fill(_ shape: ListPath, _ c: _RGBA) { fill(shape, .solid(c)) }
    package mutating func fill(_ shape: ListPath, from: CGPoint, to: CGPoint, stops: [(Double, _RGBA)]) {
        fill(shape, .linear(from: from, to: to, stops: stops))
    }
    /// A fill fading from a centre out to a radius, through the stops.
    package mutating func fill(_ shape: ListPath, centre: CGPoint, radius: Double, stops: [(Double, _RGBA)]) {
        fill(shape, .radial(centre: centre, radiusX: radius, radiusY: radius, stops: stops))
    }
    /// How a line ends and how it turns: the values are the draw list's own (DrawList.h).
    package enum Cap: UInt8 { case butt, round, square }
    package enum Join: UInt8 { case miter, round, bevel }

    /// A line `width` wide along the outline.
    package mutating func stroke(_ shape: ListPath, _ c: _RGBA, width: Double, cap: Cap = .round, join: Join = .round) {
        stroke(shape, .solid(c), width: width, cap: cap, join: join)
    }
    package mutating func stroke(
        _ shape: ListPath, _ paint: Paint, width: Double, cap: Cap = .round, join: Join = .round
    ) {
        guard paint.paints else { return }
        beginColours()
        defer { endItem() }
        reaches(Self.box(shape).insetBy(dx: -width, dy: -width))
        command(.stroke)
        path(shape)
        number(width)
        integer(cap.rawValue)
        integer(join.rawValue)
        self.paint(paint)
    }
    package mutating func shadow(_ shape: ListPath, _ c: _RGBA, sigma: Double, dx: Double, dy: Double) {
        beginColours()
        defer { endItem() }
        reaches(Self.box(shape).offsetBy(dx: dx, dy: dy).insetBy(dx: -3 * sigma, dy: -3 * sigma))
        command(.shadow)
        path(shape)
        number(sigma)
        number(dx)
        number(dy)
        colour(c)
    }
    /// Words from a baseline, set at `size` in a family ("" for the application's own).
    package mutating func text(
        _ text: String, x: Double, baseline: Double, size: Double, weight: Int, family: String, italic: Bool,
        _ c: _RGBA
    ) {
        beginColours()
        defer { endItem() }
        // (a line's box, generously: no character is wider than its size)
        reaches(CGRect(x: x, y: baseline - size * 1.2, width: size * Double(text.count), height: size * 1.6))
        command(.text)
        number(x)
        number(baseline)
        number(size)
        integer(UInt16(weight))
        integer(UInt8(italic ? 1 : 0))
        colour(c)
        string(family)
        string(text)
    }
    /// Words on a line `width` wide, set in a face whose own line would differ: `tracking` after every character is in the
    /// width, and what is left is shared by the gaps. `tabular`: digits of one width.
    package mutating func text(
        _ text: String, x: Double, baseline: Double, size: Double, weight: Int, family: String, italic: Bool,
        width: Double, tracking: Double, tabular: Bool, _ c: _RGBA
    ) {
        beginColours()
        defer { endItem() }
        // (no letter reaches further out of its line than its size)
        // (but letters pulled back over one another reach past it)
        let wide = max(width, tracking < 0 ? size * Double(text.count) : 0)
        reaches(CGRect(x: x - size, y: baseline - size * 1.2, width: wide + size * 2, height: size * 1.6))
        command(.fittedText)
        number(x)
        number(baseline)
        number(size)
        integer(UInt16(weight))
        integer(UInt8((italic ? 1 : 0) | (tabular ? 2 : 0)))
        colour(c)
        number(width)
        number(tracking)
        string(family)
        string(text)
    }
    /// How a picture fills its box.
    package enum Fit: UInt8 { case stretch, fill, fit }

    /// A picture, by the name it was given the window with, in a box.
    package mutating func image(_ name: String, in box: CGRect, fit: Fit = .stretch, alpha: Double = 1) {
        beginColours()
        defer { endItem() }
        reaches(box)
        command(.image)
        for value in [box.minX, box.minY, box.width, box.height] { number(Double(value)) }
        integer(fit.rawValue)
        number(alpha * ownFade)
        string(name)
    }
    package mutating func clip(_ shape: ListPath) {
        beginHolder(lets: true)
        command(.clip)
        path(shape)
    }
    package mutating func unclip() {
        command(.unclip)
        endItem()
    }
    /// The byte that closes a clip.
    package static var unclipCommand: UInt8 { Command.unclip.rawValue }
    /// The byte that closes an opacity group.
    package static var popOpacityCommand: UInt8 { Command.popOpacity.rawValue }
    package mutating func pushOpacity(_ alpha: Double) {
        command(.pushOpacity)
        number(alpha)
    }
    package mutating func popOpacity() { command(.popOpacity) }
    /// What is drawn until `popColourEffect` has its colours changed (what pictures hold, not).
    package mutating func pushColourEffect(_ effect: ColourEffect) { colourEffects.append(effect) }
    package mutating func popColourEffect() { _ = colourEffects.popLast() }
    /// The changes of colour open, the outermost first.
    package var openColourEffects: [ColourEffect] { colourEffects }
    /// What follows is mapped by x' = a x + c y + tx, y' = b x + d y + ty, until `popTransform`.
    package mutating func pushTransform(_ t: (a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double)) {
        if t.b == 0, t.c == 0, t.a == t.d, t.a > 0.001 {
            scaled.append(casts)
            // (the host scales them with the rest: so much less is what they were)
            for index in casts.indices {
                casts[index].sigma /= t.a
                casts[index].dx /= t.a
                casts[index].dy /= t.a
            }
        } else {
            scaled.append(nil)
            beginHolder(lets: true)
        }
        command(.pushTransform)
        for value in [t.a, t.b, t.c, t.d, t.tx, t.ty] { number(value) }
        let own = CGAffineTransform(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty)
        transforms.append(own.concatenating(transforms.last ?? .identity))
    }
    package mutating func popTransform() {
        command(.popTransform)
        _ = transforms.popLast()
        if let round = scaled.popLast() ?? nil { casts = round } else { endItem() }
    }
    /// What shows under an outline of straight lines, through glass or a material (`Backdrop`).
    package mutating func glass(_ outline: ListPath, _ backdrop: Backdrop) {
        beginItem()
        defer { endItem() }
        reaches(Self.box(outline))
        command(.glass)
        path(outline)
        for value in backdrop.numbers { number(value) }
    }
    /// What follows is blurred as one until `popBlur`, which writes down how far it reached: the host keeps a picture
    /// of that area.
    package mutating func pushBlur(sigma: Double) {
        beginHolder()
        command(.pushBlur)
        groups.append(Group(at: bytes.count, sigma: sigma))
        for _ in 0..<4 { number(0) }
        number(sigma)
    }
    package mutating func popBlur() {
        defer { endItem() }
        command(.popBlur)
        guard let group = groups.popLast(), !group.area.isNull else { return }
        // (in the coordinates the group was opened in, as far as the blur carries)
        let outer = (transforms.last ?? .identity).inverted()
        let area = group.area.applying(outer).insetBy(dx: -3 * group.sigma, dy: -3 * group.sigma).integral
        write(reach: area, at: group.at)
        // (the groups round it reach as far as the blur carries too)
        reaches(area)
    }
    /// What follows is drawn as one picture and seen through the projection (the transform of a view turned in space)
    /// until `popProjection`, which writes down how far it reached: the host keeps a picture of that area.
    package mutating func pushProjection(_ projection: Projection) {
        beginHolder()
        command(.pushProject)
        groups.append(Group(at: bytes.count, projection: projection, outer: groups.map(\.area)))
        for _ in 0..<4 { number(0) }
        for value in projection.matrix { number(value) }
    }
    package mutating func popProjection() {
        defer { endItem() }
        command(.popProject)
        guard let group = groups.popLast(), let projection = group.projection else { return }
        // (the groups under it reach where the projection puts what it holds, not where it was drawn)
        for index in groups.indices { groups[index].area = group.outer[index] }
        guard !group.area.isNull else { return }
        let outer = (transforms.last ?? .identity).inverted()
        // (a pixel more all round: its edge is antialiased)
        let area = group.area.applying(outer).insetBy(dx: -1, dy: -1).integral
        write(reach: area, at: group.at)
        // (the part of it before the eye, which may reach to infinity: no further than a draw list's numbers go)
        let held = { (v: CGFloat) in min(max(v, -5e6), 5e6) }
        let seen = projection.seenPart(of: area).filter { $0.x.isFinite && $0.y.isFinite }
        guard let left = seen.map(\.x).min(), let right = seen.map(\.x).max(), let top = seen.map(\.y).min(),
            let bottom = seen.map(\.y).max()
        else { return }
        let shown = CGRect(
            x: held(left), y: held(top), width: held(right) - held(left), height: held(bottom) - held(top))
        let reached = shown.applying(transforms.last ?? .identity)
        for index in groups.indices { groups[index].area = groups[index].area.union(reached) }
    }
    /// What follows casts a shadow as one until `popShadow`: its shape (the alpha of all it draws) in a colour, blurred
    /// and moved aside, under it. `popShadow` writes down how far the two reach: the host keeps a picture of that area.
    private mutating func pushShadow(_ c: _RGBA, sigma: Double, dx: Double, dy: Double) {
        // (the most the host blurs: kShadowSigmaLimit)
        let sigma = min(max(sigma, 0), 1000)
        command(.pushShadow)
        groups.append(Group(at: bytes.count, sigma: sigma, offset: CGSize(width: dx, height: dy)))
        for _ in 0..<4 { number(0) }
        for value in [sigma, dx, dy] { number(value) }
        settled(c)
    }
    private mutating func popShadow() {
        command(.popShadow)
        guard let group = groups.popLast(), !group.area.isNull else { return }
        let outer = (transforms.last ?? .identity).inverted()
        let blurred = group.area.applying(outer).insetBy(dx: -3 * group.sigma, dy: -3 * group.sigma)
        let area = blurred.union(blurred.offsetBy(dx: group.offset.width, dy: group.offset.height)).integral
        write(reach: area, at: group.at)
        reaches(area)
    }
    /// The four numbers of a group's reach, written where what opened it left room: no further than a draw list's numbers
    /// may go (a view turned until it meets the eye's plane reaches to infinity).
    private mutating func write(reach area: CGRect, at: Int) {
        let area = area.intersection(CGRect(x: -5e6, y: -5e6, width: 1e7, height: 1e7))
        guard !area.isNull else { return }
        var written: [UInt8] = []
        for value in [area.minX, area.minY, area.width, area.height] {
            withUnsafeBytes(of: Float(value).bitPattern.littleEndian) { written.append(contentsOf: $0) }
        }
        bytes.replaceSubrange(at..<at + written.count, with: written)
    }
    /// Another list's commands, whole: its own pushes and pops are balanced. `reaching`: the box what it draws stays
    /// in, which a blurred group open here must be told (its commands are not read).
    package mutating func append(_ list: [UInt8], reaching area: CGRect? = nil) {
        beginItem()
        defer { endItem() }
        if let area { reaches(area) }
        bytes.append(contentsOf: list)
    }
}

/// A transform of the plane that keeps straight lines straight but not parallel ones: what a view turned in space and seen
/// in perspective is drawn through. Row-major, x' = (m0 x + m1 y + m2) / w, y' = (m3 x + m4 y + m5) / w, with
/// w = m6 x + m7 y + m8.
package struct Projection: Equatable {
    package var matrix: [Double]

    package init(_ matrix: [Double]) {
        precondition(matrix.count == 9)
        self.matrix = matrix
    }
    package static let identity = Projection([1, 0, 0, 0, 1, 0, 0, 0, 1])
    /// A point at or behind the eye (a divisor this small) is not seen.
    package static let nearest = 1e-3

    package init(_ t: CGAffineTransform) {
        self.init([Double(t.a), Double(t.c), Double(t.tx), Double(t.b), Double(t.d), Double(t.ty), 0, 0, 1])
    }
    /// Where the point goes; nil when it is at or behind the eye.
    package func apply(_ p: CGPoint) -> CGPoint? {
        let m = matrix
        let w = m[6] * Double(p.x) + m[7] * Double(p.y) + m[8]
        guard w > Self.nearest else { return nil }
        return CGPoint(
            x: (m[0] * Double(p.x) + m[1] * Double(p.y) + m[2]) / w,
            y: (m[3] * Double(p.x) + m[4] * Double(p.y) + m[5]) / w)
    }
    /// This, and then `next`.
    package func then(_ next: Projection) -> Projection {
        var out = [Double](repeating: 0, count: 9)
        for row in 0..<3 {
            for column in 0..<3 {
                for k in 0..<3 { out[row * 3 + column] += next.matrix[row * 3 + k] * matrix[k * 3 + column] }
            }
        }
        return Projection(out)
    }
    package func inverted() -> Projection? {
        let (a, b, c, d, e, f, g, h, i) = (
            matrix[0], matrix[1], matrix[2], matrix[3], matrix[4], matrix[5], matrix[6], matrix[7], matrix[8]
        )
        let (cofactorA, cofactorB, cofactorC) = (e * i - f * h, -(d * i - f * g), d * h - e * g)
        let determinant = a * cofactorA + b * cofactorB + c * cofactorC
        guard abs(determinant) > 1e-18 else { return nil }
        let k = 1 / determinant
        return Projection([
            cofactorA * k, -(b * i - c * h) * k, (b * f - c * e) * k,
            cofactorB * k, (a * i - c * g) * k, -(a * f - c * d) * k,
            cofactorC * k, -(a * h - b * g) * k, (a * e - b * d) * k,
        ])
    }
    /// The part of the rectangle before the eye (its corners' divisor above `nearest`), as the polygon it is seen as: up to
    /// five corners, turned the same way as the rectangle (as the host draws it, which cuts the plane there as Core
    /// Animation does); none when none of it is before the eye.
    package func seenPart(of rect: CGRect) -> [CGPoint] {
        struct Homogeneous {
            var x, y, w: Double
        }
        let m = matrix
        let corners: [Homogeneous] = [
            (rect.minX, rect.minY), (rect.maxX, rect.minY), (rect.maxX, rect.maxY), (rect.minX, rect.maxY),
        ].map { (px: CGFloat, py: CGFloat) -> Homogeneous in
            let (x, y) = (Double(px), Double(py))
            return Homogeneous(
                x: m[0] * x + m[1] * y + m[2], y: m[3] * x + m[4] * y + m[5], w: m[6] * x + m[7] * y + m[8])
        }
        var kept: [Homogeneous] = []
        for index in corners.indices {
            let (a, b) = (corners[index], corners[(index + 1) % corners.count])
            let (aSeen, bSeen) = (a.w > Self.nearest, b.w > Self.nearest)
            if aSeen { kept.append(a) }
            if aSeen != bSeen {  // (the edge crosses the plane where the divisor is `nearest`)
                let t = (Self.nearest - a.w) / (b.w - a.w)
                kept.append(Homogeneous(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, w: Self.nearest))
            }
        }
        guard kept.count >= 3 else { return [] }
        // (a number that is not one passes through the cuts above as it is)
        guard kept.allSatisfy({ ($0.x / $0.w).isFinite && ($0.y / $0.w).isFinite }) else { return [] }
        return kept.map { CGPoint(x: $0.x / $0.w, y: $0.y / $0.w) }
    }
    /// The box round where the rectangle's corners go; nil when one is at or behind the eye.
    package func bounds(of rect: CGRect) -> CGRect? {
        var box = CGRect.null
        for corner in [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY),
        ] {
            guard let at = apply(corner) else { return nil }
            box = box.union(CGRect(origin: at, size: .zero))
        }
        return box
    }
}

/// Components in sRGB, 0...1.
public struct _RGBA: Hashable, Sendable {
    public var red, green, blue, alpha: Double
    public init(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
    public init(hex: UInt32, alpha: Double = 1) {
        self.init(Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255, alpha)
    }
}
