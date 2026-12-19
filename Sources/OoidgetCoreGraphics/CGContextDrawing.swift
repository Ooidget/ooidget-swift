public import Foundation
import Synchronization

// What Core Graphics' context draws beyond outlines: fill rules, dashes, alpha, shadows, transparency layers, gradients,
// and text for Quartz Core's text layers.

/// How a gradient is drawn past its ends. The draw list always extends a gradient's end colours, as both options ask.
public struct CGGradientDrawingOptions: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let drawsBeforeStartLocation = CGGradientDrawingOptions(rawValue: 1)
    public static let drawsAfterEndLocation = CGGradientDrawingOptions(rawValue: 2)
}

/// Colours at places from 0 to 1.
public final class CGGradient: @unchecked Sendable {
    package let stops: [(Double, _RGBA)]

    /// Nil when the colours are not `CGColor`s, or there are none. `locations`, when given, has one place for each colour;
    /// without, the colours are spread evenly.
    public init?(colorsSpace space: CGColorSpace?, colors: CFArray, locations: UnsafePointer<CGFloat>?) {
        let colors = colors.compactMap { $0 as? CGColor }
        guard !colors.isEmpty else { return nil }
        stops = colors.enumerated().map { index, color in
            let place =
                locations.map { Double($0[index]) }
                ?? (colors.count == 1 ? 0 : Double(index) / Double(colors.count - 1))
            return (place, color._rgba)
        }
    }
}

/// How finely images are resampled. Kept, not used: the draw list samples them its own way.
public enum CGInterpolationQuality: Int32, Sendable {
    case `default` = 0
    case none, low, medium, high
}

extension CGContext {
    public func fillPath(using rule: CGPathFillRule = .winding) {
        var outline = path
        outline.evenOdd = rule == .evenOdd
        fill(outline)
        beginPath()
    }

    public func clip(using rule: CGPathFillRule = .winding) {
        var outline = path
        outline.evenOdd = rule == .evenOdd
        clip(to: outline)
        beginPath()
    }

    public func fillEllipse(in rect: CGRect) {
        fill(ListPath.rounded(rect, x: Double(rect.width) / 2, y: Double(rect.height) / 2))
    }

    public func strokeEllipse(in rect: CGRect) {
        stroke(
            ListPath.rounded(rect, x: Double(rect.width) / 2, y: Double(rect.height) / 2), width: state.lineWidth,
            cap: state.cap, join: state.join)
    }

    /// A line between each pair of points.
    public func strokeLineSegments(between points: [CGPoint]) {
        var outline = ListPath()
        for index in stride(from: 0, to: points.count - 1, by: 2) {
            let (a, b) = (points[index], points[index + 1])
            outline.verbs += [.move(Double(a.x), Double(a.y)), .line(Double(b.x), Double(b.y))]
        }
        stroke(outline, width: state.lineWidth, cap: state.cap, join: state.join)
    }

    /// Lines are drawn as dashes of these lengths from now on, `phase` into the pattern; none: whole again.
    public func setLineDash(phase: CGFloat, lengths: [CGFloat]) {
        state.dash = lengths.contains { $0 > 0 } ? (phase, lengths) : nil
    }

    public func setAlpha(_ alpha: CGFloat) { state.alpha = min(max(Double(alpha), 0), 1) }

    /// What is drawn from now on casts a shadow: `offset` in the base space (y up), `blur` wide; no colour: none.
    public func setShadow(offset: CGSize, blur: CGFloat, color: CGColor?) {
        guard let color, color.alpha > 0, offset.width.isFinite, offset.height.isFinite, blur.isFinite else {
            state.shadow = nil
            return
        }
        state.shadow = (offset, max(blur, 0), color._rgba)
    }

    /// A shadow in black at a third, as Core Graphics' default.
    public func setShadow(offset: CGSize, blur: CGFloat) {
        setShadow(offset: offset, blur: blur, color: CGColor(gray: 0, alpha: 1.0 / 3))
    }

    /// What is drawn until `endTransparencyLayer` is drawn as one: its alpha and shadow apply to the whole.
    public func beginTransparencyLayer(auxiliaryInfo: CFDictionary?) {
        layers.append(depth)
        saveGState()
        let start = painter.bytes.count
        painter.pushOpacity(state.alpha)
        openGroups.append((start..<painter.bytes.count, Painter.popOpacityCommand))
        state.groups = openGroups.count
        state.alpha = 1
        // (the layer's own shadow is not drawn: the draw list has no shadow of a group. Within, none is cast)
        state.shadow = nil
    }

    public func beginTransparencyLayer(in rect: CGRect, auxiliaryInfo: CFDictionary?) {
        beginTransparencyLayer(auxiliaryInfo: auxiliaryInfo)
    }

    /// Ends the innermost transparency layer: states saved in it and not restored are restored, then the one it began
    /// with, which closes it. With none open, nothing.
    public func endTransparencyLayer() {
        guard let began = layers.popLast(), depth > began else { return }
        restore(toDepth: began + 1)
        restoreGState()
        drawn()
    }

    /// The gradient along the line from `start` to `end`, through the clip (and nowhere else).
    public func drawLinearGradient(
        _ gradient: CGGradient, start: CGPoint, end: CGPoint, options: CGGradientDrawingOptions
    ) {
        let (from, to) = (devicePoint(start), devicePoint(end))
        let everywhere = ListPath.rounded(CGRect(x: -1e6, y: -1e6, width: 2e6, height: 2e6), 0)
        painter.fill(everywhere, from: from, to: to, stops: gradient.stops.map { ($0.0, $0.1.times(state.alpha)) })
        reachesEverywhere()
        drawn()
    }

    /// The gradient between two circles. Drawn as the draw list's radial fill: from the end circle's centre out to its
    /// radius; the start circle is not followed.
    public func drawRadialGradient(
        _ gradient: CGGradient, startCenter: CGPoint, startRadius: CGFloat, endCenter: CGPoint, endRadius: CGFloat,
        options: CGGradientDrawingOptions
    ) {
        let m = device
        let scale = abs(m.a * m.d - m.b * m.c).squareRoot()
        let everywhere = ListPath.rounded(CGRect(x: -1e6, y: -1e6, width: 2e6, height: 2e6), 0)
        painter.fill(
            everywhere, centre: devicePoint(endCenter), radius: Double(endRadius) * scale,
            stops: gradient.stops.map { ($0.0, $0.1.times(state.alpha)) })
        reachesEverywhere()
        drawn()
    }

    /// A line of text from a point on its baseline, in this context's space, set upright whichever way y goes: `fitted` to a
    /// width, or as wide as the face makes it.
    package func drawText(
        _ text: String, at point: CGPoint, size: Double, weight: Int, family: String, italic: Bool,
        fitted: (width: Double, tabular: Bool)? = nil, _ color: _RGBA
    ) {
        guard !text.isEmpty, color.alpha * state.alpha > 0 else { return }
        var m = device
        // (turned over here, rotated or not: the words are turned again about their baseline, so they read upright)
        if m.a * m.d - m.b * m.c < 0 {
            m = (m.a, m.b, -m.c, -m.d, m.c * 2 * Double(point.y) + m.tx, m.d * 2 * Double(point.y) + m.ty)
        }
        painter.pushTransform(m)
        if let fitted {
            painter.text(
                text, x: Double(point.x), baseline: Double(point.y), size: size, weight: weight, family: family,
                italic: italic, width: fitted.width, tracking: 0, tabular: fitted.tabular, color.times(state.alpha))
        } else {
            painter.text(
                text, x: Double(point.x), baseline: Double(point.y), size: size, weight: weight, family: family,
                italic: italic, color.times(state.alpha))
        }
        painter.popTransform()
        let width =
            fitted?.width ?? _CGText.width(text, family: family, size: size, weight: weight, italic: italic) ?? size
            * 0.6
            * Double(text.count)
        let box = ListPath.rounded(
            CGRect(
                x: Double(point.x) - size, y: Double(point.y) - size * 1.5, width: width + 2 * size, height: size * 3),
            0)
        reaches(mapped(box), pad: 0)
        drawn()
    }

    /// Whether y goes down where this context is shown (or in its bitmap, as it is read from the top): the transform
    /// keeps the list's turn (y down), rotated or not.
    package var _yGoesDown: Bool { (device.a * device.d - device.b * device.c > 0) != state.mirrored }

    /// From here until the state is restored, what is drawn is the screen turned top for bottom: what keeps itself
    /// upright on screen (a layer's contents and text) turns with it.
    package func _mirrorScreen() { state.mirrored.toggle() }

    /// What fills and lines are multiplied by now (`setAlpha`).
    package var _alpha: Double { state.alpha }

    /// `_backdrop`, once the outline is in the draw list's space. (The bend and blur are not scaled by the context's
    /// transform: what draws popovers has none.)
    func _show(_ outline: ListPath, _ backdrop: Backdrop) {
        painter.glass(outline, backdrop)
        // (a bitmap redraws what is reached)
        reaches(outline, pad: 1)
        drawn()
    }

    /// A picture in a rect, upright where y goes up (the transform turns the space over; one that does not shows it
    /// upside down, as Core Graphics' does). The window or bitmap that shows the list is given the picture's file under the
    /// name this uses: `_CGPictures`.
    public func draw(_ image: CGImage, in rect: CGRect) { draw(image, in: rect, alpha: 1) }

    package func draw(_ image: CGImage, in rect: CGRect, alpha: CGFloat) {
        guard rect.width > 0, rect.height > 0, state.alpha * Double(alpha) > 0 else { return }
        let image = image.applying(painter.openColourEffects)
        let name = _CGPictures.register(image)
        pictureNames.insert(name)
        newPictures.insert(name)
        if _CGPictures.isLive(name) { heldPictures.append(image) }
        castShadow(mapped(ListPath.rounded(rect, 0)), alpha: 1)
        painter.pushTransform(device)
        // (Core Graphics puts a picture's first row at the larger y of the rect, in whatever space it is given; the list
        //  draws it at the smaller: the picture is turned over about the rect's middle, always)
        painter.pushTransform((1, 0, 0, -1, 0, Double(rect.minY + rect.maxY)))
        painter.image(name, in: rect, alpha: state.alpha * Double(alpha))
        painter.popTransform()
        painter.popTransform()
        reaches(mapped(ListPath.rounded(rect, 0)), pad: 1)
        drawn()
    }

    private func devicePoint(_ p: CGPoint) -> CGPoint {
        let m = device
        return CGPoint(x: m.a * Double(p.x) + m.c * Double(p.y) + m.tx, y: m.b * Double(p.x) + m.d * Double(p.y) + m.ty)
    }

    private func reachesEverywhere() {
        if let bitmap { pending = CGRect(x: 0, y: 0, width: bitmap.width, height: bitmap.height) }
    }
}

extension _RGBA {
    /// The colour with its alpha multiplied.
    package func times(_ factor: Double) -> _RGBA { _RGBA(red, green, blue, alpha * factor) }
}

extension ListPath {
    package init(cgPath: CGPath) {
        self.init()
        var from = CGPoint.zero
        for element in cgPath.elements {
            switch element {
            case .move(let p):
                verbs.append(.move(Double(p.x), Double(p.y)))
                from = p
            case .line(let p):
                verbs.append(.line(Double(p.x), Double(p.y)))
                from = p
            case .quad(let c, let p):
                let c1 = CGPoint(x: from.x + (c.x - from.x) * 2 / 3, y: from.y + (c.y - from.y) * 2 / 3)
                let c2 = CGPoint(x: p.x + (c.x - p.x) * 2 / 3, y: p.y + (c.y - p.y) * 2 / 3)
                verbs.append(.cubic(Double(c1.x), Double(c1.y), Double(c2.x), Double(c2.y), Double(p.x), Double(p.y)))
                from = p
            case .curve(let c1, let c2, let p):
                verbs.append(.cubic(Double(c1.x), Double(c1.y), Double(c2.x), Double(c2.y), Double(p.x), Double(p.y)))
                from = p
            case .close:
                verbs.append(.close)
            }
        }
    }

    package var cgPath: CGPath {
        let made = CGMutablePath()
        for verb in verbs {
            switch verb {
            case .move(let x, let y): made.move(to: CGPoint(x: x, y: y))
            case .line(let x, let y): made.addLine(to: CGPoint(x: x, y: y))
            case .cubic(let a, let b, let c, let d, let e, let f):
                made.addCurve(to: CGPoint(x: e, y: f), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
            case .close: made.closeSubpath()
            }
        }
        return made
    }
}

/// Text as the host sets it, for what lays out words without a window (Quartz Core's text layers): installed by
/// whoever links the host (`OoidgetKit`), as the bitmap renderer is. Without it, nothing is measured.
public enum _CGText {
    public typealias Width =
        @Sendable (_ text: String, _ family: String, _ size: Double, _ weight: Int, _ italic: Bool) -> Double?
    /// A face's line: its baseline below the line's top, and the line's height.
    public typealias Line =
        @Sendable (_ family: String, _ size: Double, _ weight: Int, _ italic: Bool) -> (
            baseline: Double, height: Double
        )?

    private static let installed = Mutex<(width: Width?, line: Line?)>((nil, nil))

    public static func install(width: Width?, line: Line?) {
        installed.withLock { $0 = (width, line) }
        forget()
    }

    /// The faces there are have changed (a font was added): what was measured may have been set in another.
    public static func forget() {
        known.withLock {
            $0.widths = [:]
            $0.generation += 1
        }
    }

    private struct Measured: Hashable {
        let text: String
        let family: String
        let size: Double
        let weight: Int
        let italic: Bool
    }
    /// Widths already asked of the host: what is drawn at every frame measures the same words at every frame.
    private static let known = Mutex<(widths: [Measured: Double], generation: Int)>(([:], 0))
    private static let kept = 20_000
    /// Longer strings are measured each time, so that what is kept stays small.
    private static let longest = 256

    public static func width(_ text: String, family: String, size: Double, weight: Int, italic: Bool) -> Double? {
        let key = Measured(text: text, family: family, size: size, weight: weight, italic: italic)
        let (cached, generation) = known.withLock { ($0.widths[key], $0.generation) }
        if let cached { return cached }
        guard let width = installed.withLock({ $0.width })?(text, family, size, weight, italic) else { return nil }
        guard text.utf8.count <= longest else { return width }
        known.withLock {
            // (measured before the faces changed: not kept)
            guard $0.generation == generation else { return }
            if $0.widths.count >= kept { $0.widths = [:] }
            $0.widths[key] = width
        }
        return width
    }

    public static func line(family: String, size: Double, weight: Int, italic: Bool) -> (
        baseline: Double, height: Double
    )? {
        installed.withLock { $0.line }?(family, size, weight, italic)
    }
}

extension CGContext {
    /// Not erased: a draw list only covers what is under it, so a rect is not made clear (the one thing of Core Graphics
    /// that a list cannot say).
    public func clear(_ rect: CGRect) {}
}

/// A source of bytes for a picture made from them.
public final class CGDataProvider: @unchecked Sendable {
    public let data: Data
    public init?(data: CFData) { self.data = data as Data }
}

extension CGColorSpace {
    /// The space as a property list for another picture to be made in it: not given here.
    public func copyPropertyList() -> AnyObject? { nil }
}

extension CGImage {
    /// A picture of pixels given as they are laid out (`bitmapInfo` says how); nil where the bytes are too few.
    public convenience init?(
        width: Int, height: Int, bitsPerComponent: Int, bitsPerPixel: Int, bytesPerRow: Int, space: CGColorSpace,
        bitmapInfo: CGBitmapInfo, provider: CGDataProvider, decode: UnsafePointer<CGFloat>?, shouldInterpolate: Bool,
        intent: CGColorRenderingIntent
    ) {
        guard bitsPerComponent == 8, bitsPerPixel == 32, width > 0, height > 0, bytesPerRow >= width * 4,
            case (let size, let overflow) = bytesPerRow.multipliedReportingOverflow(by: height), !overflow,
            provider.data.count >= size
        else { return nil }
        self.init(
            width: width, height: height, bytesPerRow: bytesPerRow, bitmapInfo: bitmapInfo, colorSpace: space,
            pixels: [UInt8](provider.data.prefix(bytesPerRow * height)))
    }
}
public enum CGColorRenderingIntent: Int32, Sendable {
    case defaultIntent = 0
    case absoluteColorimetric, relativeColorimetric, perceptual, saturation
}
