public import Foundation
import IOSurface

/// What a layer's look asks of something outside it: its drawing, by Core Animation's delegate.
public protocol CALayerDelegate: AnyObject {
    func draw(_ layer: CALayer, in ctx: CGContext)
    func display(_ layer: CALayer)
    func layoutSublayers(of layer: CALayer)
}

extension CALayerDelegate {
    public func draw(_ layer: CALayer, in ctx: CGContext) {}
    public func display(_ layer: CALayer) {}
    public func layoutSublayers(of layer: CALayer) {}
}

/// What a layer's corners are rounded along: a circular arc, or Apple's continuous curve.
public struct CALayerCornerCurve: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let circular = Self(rawValue: "circular")
    public static let continuous = Self(rawValue: "continuous")
}

/// Which corners `cornerRadius` rounds, in the layer's own space (min is the side y starts from).
public struct CACornerMask: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let layerMinXMinYCorner = CACornerMask(rawValue: 1)
    public static let layerMaxXMinYCorner = CACornerMask(rawValue: 2)
    public static let layerMinXMaxYCorner = CACornerMask(rawValue: 4)
    public static let layerMaxXMaxYCorner = CACornerMask(rawValue: 8)
}

/// How a layer's contents fill its bounds.
public struct CALayerContentsGravity: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let center = Self(rawValue: "center")
    public static let top = Self(rawValue: "top")
    public static let bottom = Self(rawValue: "bottom")
    public static let left = Self(rawValue: "left")
    public static let right = Self(rawValue: "right")
    public static let topLeft = Self(rawValue: "topLeft")
    public static let topRight = Self(rawValue: "topRight")
    public static let bottomLeft = Self(rawValue: "bottomLeft")
    public static let bottomRight = Self(rawValue: "bottomRight")
    public static let resize = Self(rawValue: "resize")
    public static let resizeAspect = Self(rawValue: "resizeAspect")
    public static let resizeAspectFill = Self(rawValue: "resizeAspectFill")
}

/// What an animation is to a layer. Animations run from A4 step 3c-2; until then a layer keeps them and shows its model.
public protocol CAAction {}

/// A box drawn in its superlayer's space, with what it holds: Core Animation's layer, drawn into a context (the window's
/// draw list, or a bitmap) by `render(in:)`. A change marks what shows the layer tree for drawing again.
///
/// Its space is y up (macOS's), unless an ancestor's `isGeometryFlipped` turns it over. Shadows' offsets are y up
/// whatever the geometry, as on the Mac. Not as Core Animation: changes are shown at once (no implicit animations yet),
/// there is no 3D (only the affine part of a transform is drawn).
open class CALayer {
    public init() {}

    /// A layer like `layer` (Core Animation copies a layer for its presentation this way).
    public init(layer: Any) {
        guard let other = layer as? CALayer else { return }
        (bounds, position, anchorPoint, zPosition, affine) =
            (other.bounds, other.position, other.anchorPoint, other.zPosition, other.affine)
        (isHidden, opacity, backgroundColor, borderColor, borderWidth) =
            (other.isHidden, other.opacity, other.backgroundColor, other.borderColor, other.borderWidth)
        (cornerRadius, cornerCurve, maskedCorners, masksToBounds) =
            (other.cornerRadius, other.cornerCurve, other.maskedCorners, other.masksToBounds)
        (shadowColor, shadowOpacity, shadowOffset, shadowRadius, shadowPath) =
            (other.shadowColor, other.shadowOpacity, other.shadowOffset, other.shadowRadius, other.shadowPath)
        (isGeometryFlipped, name, contentsScale) = (other.isGeometryFlipped, other.name, other.contentsScale)
    }

    // MARK: What shows it

    /// Told when the tree this layer is the root of changed: set by what draws it (a layer-backed view, which ignores
    /// what changes while it draws).
    package var _onChange: (() -> Void)?

    /// The tree changed: its root's owner is told.
    package func changed() {
        var root = self
        while let up = root.superlayer { root = up }
        root._onChange?()
    }

    // MARK: Geometry

    open var bounds = CGRect.zero { didSet { changed() } }
    open var position = CGPoint.zero { didSet { changed() } }
    /// Where `position` is in the bounds, from 0 to 1 each way.
    open var anchorPoint = CGPoint(x: 0.5, y: 0.5) { didSet { changed() } }
    open var zPosition: CGFloat = 0 { didSet { changed() } }
    private var affine = CGAffineTransform.identity { didSet { changed() } }

    open func affineTransform() -> CGAffineTransform { affine }
    open func setAffineTransform(_ m: CGAffineTransform) { affine = m }

    /// The bounds placed in the superlayer's space (its transform's box round them). Setting it moves and sizes the
    /// layer, its transform aside.
    open var frame: CGRect {
        get { bounds.applying(placement) }
        set {
            position = CGPoint(
                x: newValue.minX + anchorPoint.x * newValue.width, y: newValue.minY + anchorPoint.y * newValue.height)
            bounds.size = newValue.size
        }
    }

    /// Turns the layer's space over, for what it draws and its sublayers: y down from the bounds' top. As on the Mac
    /// (tasks/mac/r7/observed.md): the layer's own drawing, and a shape layer's path, start at the top left when exactly
    /// one of the layer and its superlayer is flipped, and at the bottom left when neither or both are.
    open var isGeometryFlipped = false { didSet { changed() } }

    /// Whether this layer's space is upside down from the root's container: an odd number of flips from the layer up,
    /// itself included.
    open func contentsAreFlipped() -> Bool {
        var flips = 0
        var up: CALayer? = self
        while let layer = up {
            if layer.isGeometryFlipped { flips += 1 }
            up = layer.superlayer
        }
        return flips % 2 == 1
    }

    /// The layer's unturned space to its superlayer's: its bounds and anchor, its transform, its position.
    package var placement: CGAffineTransform {
        let anchor = CGPoint(
            x: bounds.minX + anchorPoint.x * bounds.width, y: bounds.minY + anchorPoint.y * bounds.height)
        return CGAffineTransform(translationX: -anchor.x, y: -anchor.y)
            .concatenating(affine)
            .concatenating(CGAffineTransform(translationX: position.x, y: position.y))
    }

    /// The turn of the layer's own space, when its geometry is flipped.
    package var ownFlip: CGAffineTransform { isGeometryFlipped ? flip : .identity }

    /// This layer's space (turned, when flipped) to its superlayer's.
    package var toSuperlayer: CGAffineTransform { ownFlip.concatenating(placement) }

    /// Turns y over within the bounds.
    var flip: CGAffineTransform {
        CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: bounds.minY + bounds.maxY)
    }

    /// This layer's space to the root's.
    private func toRoot() -> CGAffineTransform {
        var placed = CGAffineTransform.identity
        var layer = self
        while let up = layer.superlayer {
            placed = placed.concatenating(layer.toSuperlayer)
            layer = up
        }
        return placed
    }

    /// A point from another layer's space to this one's (nil: the root's). Both must share a root.
    open func convert(_ point: CGPoint, from layer: CALayer?) -> CGPoint {
        let fromRoot = (layer?.toRoot() ?? .identity)
        return point.applying(fromRoot).applying(toRoot().inverted())
    }

    open func convert(_ point: CGPoint, to layer: CALayer?) -> CGPoint {
        point.applying(toRoot()).applying((layer?.toRoot() ?? .identity).inverted())
    }

    open func convert(_ rect: CGRect, from layer: CALayer?) -> CGRect {
        rect.applying((layer?.toRoot() ?? .identity).concatenating(toRoot().inverted()))
    }

    open func convert(_ rect: CGRect, to layer: CALayer?) -> CGRect {
        rect.applying(toRoot().concatenating((layer?.toRoot() ?? .identity).inverted()))
    }

    /// Whether a point in this layer's space is in it.
    open func contains(_ p: CGPoint) -> Bool { bounds.contains(p) }

    /// The deepest shown layer under a point in the superlayer's space: the frontmost sublayer first; nil for none.
    open func hitTest(_ p: CGPoint) -> CALayer? {
        guard !isHidden, opacity > 0 else { return nil }
        let inside = p.applying(toSuperlayer.inverted())
        if masksToBounds && !contains(inside) { return nil }
        for sublayer in drawingOrder.reversed() {
            if let hit = sublayer.hitTest(inside) { return hit }
        }
        return contains(inside) ? self : nil
    }

    // MARK: Tree

    public private(set) weak var superlayer: CALayer?
    private var children: [CALayer] = []

    open var sublayers: [CALayer]? {
        get { children.isEmpty ? nil : children }
        set {
            for child in children { child.superlayer = nil }
            children = []
            for child in newValue ?? [] { insertSublayer(child, at: UInt32(children.count)) }
            changed()
        }
    }

    open func addSublayer(_ layer: CALayer) { insertSublayer(layer, at: UInt32(children.count)) }

    open func insertSublayer(_ layer: CALayer, at index: UInt32) {
        guard layer !== self else { return }
        layer.removeFromSuperlayer()
        children.insert(layer, at: min(Int(index), children.count))
        layer.superlayer = self
        changed()
    }

    open func insertSublayer(_ layer: CALayer, below sibling: CALayer?) {
        let index = sibling.flatMap { s in children.firstIndex { $0 === s } } ?? 0
        insertSublayer(layer, at: UInt32(index))
    }

    open func insertSublayer(_ layer: CALayer, above sibling: CALayer?) {
        let index = sibling.flatMap { s in children.firstIndex { $0 === s }.map { $0 + 1 } } ?? children.count
        // (it was the sibling's place before it was taken out, when it was already here)
        let was = children.firstIndex { $0 === layer }
        insertSublayer(layer, at: UInt32(was.map { $0 < index ? index - 1 : index } ?? index))
    }

    open func replaceSublayer(_ old: CALayer, with new: CALayer) {
        guard let index = children.firstIndex(where: { $0 === old }) else { return }
        old.removeFromSuperlayer()
        insertSublayer(new, at: UInt32(index))
    }

    open func removeFromSuperlayer() {
        guard let parent = superlayer else { return }
        parent.children.removeAll { $0 === self }
        superlayer = nil
        parent.changed()
    }

    /// The sublayers as they are drawn: by `zPosition`, ties in their order.
    private var drawingOrder: [CALayer] {
        children.enumerated().sorted { ($0.element.zPosition, $0.offset) < ($1.element.zPosition, $1.offset) }
            .map(\.element)
    }

    // MARK: Look

    open var isHidden = false { didSet { changed() } }
    open var opacity: Float = 1 { didSet { changed() } }
    open var backgroundColor: CGColor? { didSet { changed() } }
    open var borderColor: CGColor? = CGColor(gray: 0, alpha: 1) { didSet { changed() } }
    open var borderWidth: CGFloat = 0 { didSet { changed() } }
    open var cornerRadius: CGFloat = 0 { didSet { changed() } }
    open var cornerCurve = CALayerCornerCurve.circular { didSet { changed() } }
    open var maskedCorners: CACornerMask = [
        .layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner,
    ]
    { didSet { changed() } }
    /// Clips what the layer holds (its content and sublayers, not its border) to its rounded bounds.
    open var masksToBounds = false { didSet { changed() } }
    /// What the layer and its sublayers are clipped to: the mask's shape (a shape layer's path, else its rounded
    /// bounds), placed in this layer's space. Its alpha is not followed: it is a clip.
    open var mask: CALayer? { didSet { changed() } }
    open var isOpaque = false
    open var name: String?
    open weak var delegate: (any CALayerDelegate)?
    open var style: [AnyHashable: Any]?
    open var actions: [String: any CAAction]?
    open var needsDisplayOnBoundsChange = false
    open var contentsScale: CGFloat = 1 { didSet { changed() } }
    /// A `CGImage` or an `IOSurface`, drawn in the bounds (`_drawContents`).
    open var contents: Any? {
        didSet {
            if !(contents is IOSurface) { _surfaceImage = nil }
            changed()
        }
    }
    /// The picture last made of an `IOSurface` in `contents`, and of which change of it.
    package var _surfaceImage: (id: UInt32, seed: UInt32, image: CGImage)?
    open var contentsGravity = CALayerContentsGravity.resize { didSet { changed() } }
    open var contentsRect = CGRect(x: 0, y: 0, width: 1, height: 1) { didSet { changed() } }

    open var shadowColor: CGColor? = CGColor(gray: 0, alpha: 1) { didSet { changed() } }
    open var shadowOpacity: Float = 0 { didSet { changed() } }
    /// In a y-up space whatever the geometry, as on the Mac: (0, -3) falls below.
    open var shadowOffset = CGSize(width: 0, height: -3) { didSet { changed() } }
    open var shadowRadius: CGFloat = 3 { didSet { changed() } }
    open var shadowPath: CGPath? { didSet { changed() } }

    // MARK: Display and layout

    private var marked = false
    private var layoutMarked = false

    open func setNeedsDisplay() {
        marked = true
        changed()
    }
    open func setNeedsDisplay(_ r: CGRect) { setNeedsDisplay() }
    open func needsDisplay() -> Bool { marked }
    open func displayIfNeeded() { if marked { display() } }
    /// Core Animation's: the delegate's `display`, else the drawing kept for the next frame (drawn every frame here).
    open func display() {
        marked = false
        delegate?.display(self)
        changed()
    }
    /// What the layer draws over its background: the delegate's drawing, by default.
    open func draw(in ctx: CGContext) { delegate?.draw(self, in: ctx) }

    open func setNeedsLayout() {
        layoutMarked = true
        changed()
    }
    open func needsLayout() -> Bool { layoutMarked }
    open func layoutIfNeeded() {
        if layoutMarked { layoutSublayers() }
        for child in children { child.layoutIfNeeded() }
    }
    open func layoutSublayers() {
        layoutMarked = false
        delegate?.layoutSublayers(of: self)
    }

    // MARK: Animations (kept; run from step 3c-2)

    private var animations: [(key: String, animation: any CAAction)] = []

    open func add(_ anim: any CAAction, forKey key: String?) {
        let key = key ?? UUID().uuidString
        animations.removeAll { $0.key == key }
        animations.append((key, anim))
    }
    open func animation(forKey key: String) -> (any CAAction)? { animations.first { $0.key == key }?.animation }
    open func removeAnimation(forKey key: String) { animations.removeAll { $0.key == key } }
    open func removeAllAnimations() { animations = [] }
    open func animationKeys() -> [String]? { animations.isEmpty ? nil : animations.map(\.key) }
    /// The layer as shown now: its model, while nothing animates.
    open func presentation() -> Self? { self }
    open func model() -> Self { self }

    // MARK: Drawing

    /// The layer and what it holds, in its own space at `ctx`'s current transform. As Core Animation's, the layer's
    /// own `isGeometryFlipped` is not applied (those of the layers in it are).
    open func render(in ctx: CGContext) {
        ctx.saveGState()
        // (undoes the turn `_render` makes for the layer's own flag, which turns the whole picture over: contents too)
        if isGeometryFlipped {
            ctx.concatenate(flip)
            ctx._mirrorScreen()
        }
        _render(in: ctx, own: nil)
        ctx.restoreGState()
    }

    /// The layer's rounded bounds, as an outline in its space: the corners `maskedCorners` names rounded (min y is the
    /// side y starts from in the layer's space).
    package func roundedBounds(inset: CGFloat = 0) -> CGPath {
        let box = bounds.insetBy(dx: inset, dy: inset)
        let half = min(box.width, box.height) / 2
        let radius = min(max(0, cornerRadius - inset), half)
        guard radius > 0, maskedCorners.rawValue & 15 != 0 else { return CGPath(rect: box, transform: nil) }
        let continuous = drawsContinuousCorners
        if !continuous && maskedCorners.rawValue & 15 == 15 {
            return CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        }
        let made = CGMutablePath()
        let (x0, y0, x1, y1) = (box.minX, box.minY, box.maxX, box.maxY)
        // (clockwise where y goes down, each corner with the ways from it back along the edge it is reached by, and on
        //  along the next)
        let right = CGPoint(x: 1, y: 0)
        let left = CGPoint(x: -1, y: 0)
        let down = CGPoint(x: 0, y: 1)
        let up = CGPoint(x: 0, y: -1)
        let corners: [Corner] = [
            Corner(mask: .layerMaxXMinYCorner, at: CGPoint(x: x1, y: y0), back: left, on: down),
            Corner(mask: .layerMaxXMaxYCorner, at: CGPoint(x: x1, y: y1), back: up, on: left),
            Corner(mask: .layerMinXMaxYCorner, at: CGPoint(x: x0, y: y1), back: right, on: up),
            Corner(mask: .layerMinXMinYCorner, at: CGPoint(x: x0, y: y0), back: down, on: right),
        ]
        let curve = continuous ? Self.continuousCorner : Self.circularCorner
        for (index, corner) in corners.enumerated() {
            let r = maskedCorners.contains(corner.mask) ? radius : 0
            let points = curve.map { corner.point($0, radius: r) }
            if index == 0 { made.move(to: points[0]) } else { made.addLine(to: points[0]) }
            guard r > 0 else { continue }
            for piece in stride(from: 1, to: points.count, by: 3) {
                made.addCurve(to: points[piece + 2], control1: points[piece], control2: points[piece + 1])
            }
        }
        made.closeSubpath()
        return made
    }

    /// Whether the corners take the continuous curve: it leaves an edge further out than the radius (1.5287 times it),
    /// and with no room for that in half the shorter side the corners are circular. Where Apple switches, or how it
    /// blends the two, is not measured. Asked of the bounds alone, so that the border (inset) has the fill's curve.
    private var drawsContinuousCorners: Bool {
        let half = min(bounds.width, bounds.height) / 2
        return cornerCurve == .continuous && min(cornerRadius, half) * Self.continuousCorner[0].x <= half
    }

    /// A corner of a box, and the unit ways from it along the two edges that meet there.
    private struct Corner {
        var mask: CACornerMask
        var at, back, on: CGPoint

        /// `p`: `x` radii back from the corner and `y` radii on from it.
        func point(_ p: CGPoint, radius: CGFloat) -> CGPoint {
            let x = p.x * back.x + p.y * on.x
            let y = p.x * back.y + p.y * on.y
            return CGPoint(x: at.x + radius * x, y: at.y + radius * y)
        }
    }

    /// A corner of radius 1 as cubics, from the edge it is reached by (`x`: along it from the corner) to the next
    /// (`y`): the start, then two control points and an end for each piece.
    private static let circularCorner: [CGPoint] = [
        CGPoint(x: 1, y: 0), CGPoint(x: 0.4477152502, y: 0), CGPoint(x: 0, y: 0.4477152502), CGPoint(x: 0, y: 1),
    ]
    /// Apple's continuous corner, as `UIBezierPath`'s rounded rect is known to draw it.
    private static let continuousCorner: [CGPoint] = [
        CGPoint(x: 1.52866483, y: 0),
        CGPoint(x: 1.08849323, y: 0), CGPoint(x: 0.86840689, y: 0), CGPoint(x: 0.63149399, y: 0.07491100),
        CGPoint(x: 0.37282392, y: 0.16905899), CGPoint(x: 0.16905899, y: 0.37282392),
        CGPoint(x: 0.07491100, y: 0.63149399),
        CGPoint(x: 0, y: 0.86840689), CGPoint(x: 0, y: 1.08849323), CGPoint(x: 0, y: 1.52866483),
    ]

    /// The shape the layer casts a shadow with, and a mask clips with: its rounded bounds where it has something there.
    open func _shape() -> CGPath? { backgroundColor != nil || borderWidth > 0 ? roundedBounds() : nil }

    /// What a kind of layer draws over its background and the delegate's drawing (a shape, words, a gradient).
    open func _drawContent(in ctx: CGContext) {}

    /// `own`: what an owner draws as the layer's content (a layer-backed view's `draw(_:)`), in the layer's space.
    ///
    /// A shadow is cast by what the layer draws (its background, its drawing, its sublayers, its border: each by its
    /// own alpha), or by `shadowPath`; it is clipped by the mask, and none is cast when `masksToBounds` is on, as in Core
    /// Animation. Pieces that overlap each cast theirs, where Core Animation casts one from the whole.
    package func _render(in ctx: CGContext, own: ((CGContext) -> Void)?) {
        guard !isHidden, opacity > 0 else { return }
        ctx.saveGState()
        ctx.concatenate(ownFlip)
        let grouped = opacity < 1
        if grouped {
            ctx.setAlpha(CGFloat(ctx._alpha * Double(opacity)))
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        if let mask {
            // (placed as a sublayer would be, in this layer's space)
            let shape = mask._shape() ?? mask.roundedBounds()
            ctx.addPath(shape.copy(using: mask.toSuperlayer))
            ctx.clip(using: (mask as? CAShapeLayer)?.fillRule == .evenOdd ? .evenOdd : .winding)
        }
        if shadowOpacity > 0, !masksToBounds, let color = shadowColor {
            let shadow = color.copy(alpha: color.alpha * CGFloat(shadowOpacity))
            // (`shadowRadius` is a Gaussian's standard deviation, as measured on the Mac: tasks/mac/r7/observed.md;
            //  Core Graphics' blur is two of them)
            let blur = shadowRadius * 2
            if let shadowPath {
                ctx.saveGState()
                ctx.setShadow(offset: shadowOffset, blur: blur, color: shadow)
                ctx.castShadow(of: shadowPath)
                ctx.restoreGState()
            } else {
                ctx.setShadow(offset: shadowOffset, blur: blur, color: shadow)
            }
        }
        if let color = backgroundColor {
            ctx.setFillColor(color)
            ctx.addPath(roundedBounds())
            ctx.fillPath()
        }
        ctx.saveGState()
        if masksToBounds {
            ctx.addPath(roundedBounds())
            ctx.clip()
        }
        draw(in: ctx)
        if let own {
            ctx.saveGState()
            own(ctx)
            ctx.restoreGState()
        }
        _drawContents(in: ctx)
        _drawContent(in: ctx)
        for sublayer in drawingOrder {
            ctx.saveGState()
            ctx.concatenate(sublayer.placement)
            sublayer._render(in: ctx, own: nil)
            ctx.restoreGState()
        }
        ctx.restoreGState()
        if borderWidth > 0, let color = borderColor {
            ctx.setStrokeColor(color)
            ctx.setLineWidth(borderWidth)
            ctx.setLineDash(phase: 0, lengths: [])
            ctx.addPath(roundedBounds(inset: borderWidth / 2))
            ctx.strokePath()
        }
        if grouped { ctx.endTransparencyLayer() }
        ctx.restoreGState()
    }
}

extension CGPath {
    /// The path through a transform.
    package func copy(using transform: CGAffineTransform) -> CGPath {
        let made = CGMutablePath()
        made.addPath(self, transform: transform)
        return made
    }
}

extension CGContext {
    /// The state's shadow, cast by a shape in this context's space; the shape itself is not drawn.
    package func castShadow(of shape: CGPath) {
        castShadow(mapped(ListPath(cgPath: shape)))
        drawn()
    }
}
