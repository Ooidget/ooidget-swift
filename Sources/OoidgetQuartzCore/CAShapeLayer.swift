public import Foundation

public struct CAShapeLayerFillRule: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let nonZero = Self(rawValue: "non-zero")
    public static let evenOdd = Self(rawValue: "even-odd")
}

public struct CAShapeLayerLineCap: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let butt = Self(rawValue: "butt")
    public static let round = Self(rawValue: "round")
    public static let square = Self(rawValue: "square")
}

public struct CAShapeLayerLineJoin: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let miter = Self(rawValue: "miter")
    public static let round = Self(rawValue: "round")
    public static let bevel = Self(rawValue: "bevel")
}

/// A path filled and stroked, in the layer's space. Not as Core Animation: the miter limit is the renderer's.
open class CAShapeLayer: CALayer {
    public override init() { super.init() }
    public override init(layer: Any) {
        super.init(layer: layer)
        guard let other = layer as? CAShapeLayer else { return }
        (path, fillColor, fillRule, strokeColor, lineWidth) =
            (other.path, other.fillColor, other.fillRule, other.strokeColor, other.lineWidth)
        (lineCap, lineJoin, miterLimit, lineDashPattern, lineDashPhase, strokeStart, strokeEnd) =
            (
                other.lineCap, other.lineJoin, other.miterLimit, other.lineDashPattern, other.lineDashPhase,
                other.strokeStart, other.strokeEnd
            )
    }

    open var path: CGPath? { didSet { changed() } }
    open var fillColor: CGColor? = CGColor(gray: 0, alpha: 1) { didSet { changed() } }
    open var fillRule = CAShapeLayerFillRule.nonZero { didSet { changed() } }
    open var strokeColor: CGColor? { didSet { changed() } }
    open var lineWidth: CGFloat = 1 { didSet { changed() } }
    open var lineCap = CAShapeLayerLineCap.butt { didSet { changed() } }
    open var lineJoin = CAShapeLayerLineJoin.miter { didSet { changed() } }
    open var miterLimit: CGFloat = 10 { didSet { changed() } }
    open var lineDashPattern: [NSNumber]? { didSet { changed() } }
    open var lineDashPhase: CGFloat = 0 { didSet { changed() } }
    /// How much of the path's length is stroked: from `strokeStart` to `strokeEnd`, 0 to 1.
    open var strokeStart: CGFloat = 0 { didSet { changed() } }
    open var strokeEnd: CGFloat = 1 { didSet { changed() } }

    open override func _shape() -> CGPath? { path ?? super._shape() }

    open override func _drawContent(in ctx: CGContext) {
        guard let path, !path.isEmpty else { return }
        if let fillColor, fillColor.alpha > 0 {
            ctx.setFillColor(fillColor)
            ctx.addPath(path)
            ctx.fillPath(using: fillRule == .evenOdd ? .evenOdd : .winding)
        }
        guard let strokeColor, strokeColor.alpha > 0, lineWidth > 0, strokeEnd > strokeStart else { return }
        ctx.setStrokeColor(strokeColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(lineCap == .round ? .round : lineCap == .square ? .square : .butt)
        ctx.setLineJoin(lineJoin == .round ? .round : lineJoin == .bevel ? .bevel : .miter)
        ctx.setLineDash(phase: lineDashPhase, lengths: (lineDashPattern ?? []).map { CGFloat($0.doubleValue) })
        ctx.addPath(strokeStart > 0 || strokeEnd < 1 ? path.trimmed(from: strokeStart, to: strokeEnd) : path)
        ctx.strokePath()
    }
}

/// Colours along a line, or out from a point, over the layer's bounds (in its unit space: 0 to 1 each way).
open class CAGradientLayer: CALayer {
    public override init() { super.init() }
    public override init(layer: Any) {
        super.init(layer: layer)
        guard let other = layer as? CAGradientLayer else { return }
        (colors, locations, startPoint, endPoint, type) =
            (other.colors, other.locations, other.startPoint, other.endPoint, other.type)
    }

    open var colors: [Any]? { didSet { changed() } }
    open var locations: [NSNumber]? { didSet { changed() } }
    open var startPoint = CGPoint(x: 0.5, y: 0) { didSet { changed() } }
    open var endPoint = CGPoint(x: 0.5, y: 1) { didSet { changed() } }
    open var type = CAGradientLayerType.axial { didSet { changed() } }

    open override func _drawContent(in ctx: CGContext) {
        let colors = (colors ?? []).compactMap { $0 as? CGColor }
        guard !colors.isEmpty else { return }
        let places = locations.map { $0.map { CGFloat($0.doubleValue) } }
        let made =
            places.flatMap { places in
                places.count == colors.count
                    ? places.withUnsafeBufferPointer {
                        CGGradient(colorsSpace: nil, colors: colors, locations: $0.baseAddress)
                    } : nil
            } ?? CGGradient(colorsSpace: nil, colors: colors, locations: nil)
        guard let gradient = made else { return }
        func at(_ unit: CGPoint) -> CGPoint {
            CGPoint(x: bounds.minX + unit.x * bounds.width, y: bounds.minY + unit.y * bounds.height)
        }
        ctx.saveGState()
        ctx.addPath(roundedBounds())
        ctx.clip()
        if type == .radial {
            // (a circle through the end point; the draw list's radial fill is round)
            let (centre, edge) = (at(startPoint), at(endPoint))
            ctx.drawRadialGradient(
                gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                endRadius: max(abs(edge.x - centre.x), abs(edge.y - centre.y)), options: [])
        } else {
            ctx.drawLinearGradient(gradient, start: at(startPoint), end: at(endPoint), options: [])
        }
        ctx.restoreGState()
    }
}

public struct CAGradientLayerType: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let axial = Self(rawValue: "axial")
    public static let radial = Self(rawValue: "radial")
    public static let conic = Self(rawValue: "conic")
}
