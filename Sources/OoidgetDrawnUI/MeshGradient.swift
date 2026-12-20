import Foundation
import OoidgetCoreGraphics
import Synchronization

/// Colours at the points of a grid that may be bent, blended between; the points are in shares of the box's sides.
public struct MeshGradient: ShapeStyle, Equatable {
    public typealias Resolved = Never
    public struct BezierPoint: Equatable, Sendable {
        public var position: SIMD2<Float>
        public var leadingControlPoint: SIMD2<Float>
        public var topControlPoint: SIMD2<Float>
        public var trailingControlPoint: SIMD2<Float>
        public var bottomControlPoint: SIMD2<Float>
        public init(
            position: SIMD2<Float>, leadingControlPoint: SIMD2<Float>, topControlPoint: SIMD2<Float>,
            trailingControlPoint: SIMD2<Float>, bottomControlPoint: SIMD2<Float>
        ) {
            self.position = position
            self.leadingControlPoint = leadingControlPoint
            self.topControlPoint = topControlPoint
            self.trailingControlPoint = trailingControlPoint
            self.bottomControlPoint = bottomControlPoint
        }
    }
    public enum Locations: Equatable, Sendable {
        case points([SIMD2<Float>])
        case bezierPoints([MeshGradient.BezierPoint])
        var pointValues: [SIMD2<Float>] {
            switch self {
            case .points(let points): points
            case .bezierPoints(let points): points.map(\.position)
            }
        }
    }
    public enum Colors: Equatable, Sendable {
        case colors([Color])
        case resolvedColors([Color.Resolved])
        var colorValues: [Color] {
            switch self {
            case .colors(let colors): colors
            case .resolvedColors(let colors):
                colors.map {
                    Color(
                        red: Double($0.red), green: Double($0.green), blue: Double($0.blue), opacity: Double($0.opacity)
                    )
                }
            }
        }
    }
    public var width: Int
    public var height: Int
    public var locations: Locations
    public var colors: Colors
    public var background: Color
    public var smoothsColors: Bool
    public var colorSpace: Gradient.ColorSpace
    var points: [SIMD2<Float>] { locations.pointValues }
    var colorList: [Color] { colors.colorValues }

    public init(
        width: Int, height: Int, points: [SIMD2<Float>], colors: [Color], background: Color = .clear,
        smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.locations = .points(points)
        self.colors = .colors(colors)
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }
    public init(
        width: Int, height: Int, points: [SIMD2<Float>], resolvedColors: [Color.Resolved],
        background: Color = .clear, smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.locations = .points(points)
        self.colors = .resolvedColors(resolvedColors)
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }
    public init(
        width: Int, height: Int, bezierPoints: [MeshGradient.BezierPoint], colors: [Color],
        background: Color = .clear, smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.locations = .bezierPoints(bezierPoints)
        self.colors = .colors(colors)
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }
    public init(
        width: Int, height: Int, bezierPoints: [MeshGradient.BezierPoint], resolvedColors: [Color.Resolved],
        background: Color = .clear, smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.locations = .bezierPoints(bezierPoints)
        self.colors = .resolvedColors(resolvedColors)
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }
    public init(
        width: Int, height: Int, locations: MeshGradient.Locations, colors: MeshGradient.Colors,
        background: Color = .clear, smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.locations = locations
        self.colors = colors
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }
    public static func == (a: MeshGradient, b: MeshGradient) -> Bool {
        a.width == b.width && a.height == b.height && a.locations == b.locations && a.colors == b.colors
            && a.background == b.background && a.smoothsColors == b.smoothsColors
    }
    public var _color: Color { colorList.first ?? .clear }
    public var _gradient: _Gradient? { _Gradient(stops: [], form: .mesh(self)) }
}

/// A mesh gradient worked out to pixels: the host paints with those. (How the Mac bends the lines between points and blends
/// along them is fitted to its pictures, tango tasks/linux/oracle `h2_mesh` and `h2_gradient_mesh_*`: the colours of a
/// grid of two by two are its smoothstep.)
struct MeshPicture: Sendable {
    let columns, rows: Int
    let colours: [_RGBA]

    private struct Key: Hashable {
        let width, height, columns, rows: Int
        let points: [SIMD2<Float>]
        let colours: [_RGBA]
        let ground: _RGBA
        let smooth, perceptual: Bool
    }
    private static let kept = Mutex<[Key: MeshPicture]>([:])
    /// The most pixels a side: the colours between two points change slowly.
    private static let most = 128.0
    /// How many pieces each side of a patch is cut into.
    private static let pieces = 12

    static func of(_ mesh: MeshGradient, colours: [_RGBA], ground: _RGBA, size: CGSize) -> MeshPicture {
        func pixels(_ side: CGFloat) -> Int { Int(min(max(side.isFinite ? Double(side) : most, 2), most).rounded(.up)) }
        let key = Key(
            width: mesh.width, height: mesh.height, columns: pixels(size.width), rows: pixels(size.height),
            points: mesh.points, colours: colours, ground: ground, smooth: mesh.smoothsColors,
            perceptual: mesh.colorSpace.isPerceptual)
        if let known = kept.withLock({ $0[key] }) { return known }
        let made = drawn(key)
        kept.withLock {
            if $0.count >= 8 { $0.removeAll() }
            $0[key] = made
        }
        return made
    }

    private static func drawn(_ key: Key) -> MeshPicture {
        let ground = parts(key.ground, key.perceptual)
        var pixels = [SIMD4<Double>](repeating: ground, count: key.columns * key.rows)
        let count = key.width.multipliedReportingOverflow(by: key.height)
        // (a grid that its points or colours do not fill draws nothing but its ground)
        if key.width > 1, key.height > 1, !count.overflow, key.points.count == count.partialValue,
            key.colours.count == count.partialValue
        {
            let places = key.points.map { SIMD4(Double($0.x), Double($0.y), 0, 0) }
            let inks = key.colours.map { parts($0, key.perceptual) }
            let (across, down) = ((key.width - 1) * pieces, (key.height - 1) * pieces)
            var corners: [(at: SIMD2<Double>, ink: SIMD4<Double>)] = []
            for row in 0...down {
                for column in 0...across {
                    let (u, v) = (Double(column) / Double(pieces), Double(row) / Double(pieces))
                    let place = surface(places, key, u, v, .bent)
                    corners.append(
                        (
                            SIMD2(place.x * Double(key.columns - 1), place.y * Double(key.rows - 1)),
                            surface(inks, key, u, v, key.smooth ? .smooth : .straight)
                        ))
                }
            }
            for row in 0..<down {
                for column in 0..<across {
                    let at = row * (across + 1) + column
                    let (a, b, c, d) = (
                        corners[at], corners[at + 1], corners[at + across + 1], corners[at + across + 2]
                    )
                    fill((a, b, d), over: ground, &pixels, key)
                    fill((a, d, c), over: ground, &pixels, key)
                }
            }
        }
        return MeshPicture(
            columns: key.columns, rows: key.rows, colours: pixels.map { colour($0, key.perceptual) })
    }

    /// A colour's numbers as they are blended, its alpha counted in them.
    private static func parts(_ c: _RGBA, _ perceptual: Bool) -> SIMD4<Double> {
        if perceptual {
            let made = ColorMix.components(c)
            return SIMD4(made[0], made[1], made[2], made[3])
        }
        return SIMD4(c.red * c.alpha, c.green * c.alpha, c.blue * c.alpha, c.alpha)
    }
    private static func colour(_ p: SIMD4<Double>, _ perceptual: Bool) -> _RGBA {
        if perceptual { return ColorMix.color([p.x, p.y, p.z, p.w]) }
        guard p.w > 0 else { return _RGBA(0, 0, 0, 0) }
        func part(_ v: Double) -> Double { min(max(v / p.w, 0), 1) }
        return _RGBA(part(p.x), part(p.y), part(p.z), min(p.w, 1))
    }

    private enum Curve { case straight, bent, smooth }
    private static func surface(_ values: [SIMD4<Double>], _ key: Key, _ u: Double, _ v: Double, _ curve: Curve)
        -> SIMD4<Double>
    {
        let along = (0..<key.height).map { row in
            curved(Array(values[row * key.width..<(row + 1) * key.width]), u, curve)
        }
        return curved(along, v, curve)
    }
    /// The curve through the values, at a place where each is one further than the last.
    private static func curved(_ values: [SIMD4<Double>], _ place: Double, _ curve: Curve) -> SIMD4<Double> {
        let first = min(Int(place), values.count - 2)
        let t = place - Double(first)
        let (from, to) = (values[first], values[first + 1])
        if curve == .straight { return from + (to - from) * t }
        // (bent: at a point the lesser of the slopes on its sides, at an end the line's own. Smooth: their harmonic mean,
        //  and none at an end. Neither passes the values)
        func slope(_ at: Int) -> SIMD4<Double> {
            if at == 0 || at == values.count - 1 {
                guard curve == .bent else { return .zero }
                return at == 0 ? values[1] - values[0] : values[at] - values[at - 1]
            }
            let (before, after) = (values[at] - values[at - 1], values[at + 1] - values[at])
            var made = SIMD4<Double>.zero
            for part in 0..<4 where before[part] * after[part] > 0 {
                made[part] =
                    curve == .bent
                    ? (abs(before[part]) < abs(after[part]) ? before[part] : after[part])
                    : 2 * before[part] * after[part] / (before[part] + after[part])
            }
            return made
        }
        let (t2, t3) = (t * t, t * t * t)
        let ends = from * (2 * t3 - 3 * t2 + 1) + to * (3 * t2 - 2 * t3)
        return ends + slope(first) * (t3 - 2 * t2 + t) + slope(first + 1) * (t3 - t2)
    }

    private typealias Corner = (at: SIMD2<Double>, ink: SIMD4<Double>)
    /// The pixels whose centres a triangle covers.
    private static func fill(
        _ t: (Corner, Corner, Corner), over ground: SIMD4<Double>, _ pixels: inout [SIMD4<Double>], _ key: Key
    ) {
        let (a, b, c) = (t.0.at, t.1.at, t.2.at)
        let area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
        guard area.isFinite, abs(area) > 1e-9 else { return }
        func span(_ low: Double, _ high: Double, _ most: Int) -> ClosedRange<Int>? {
            let from = Int(min(max((low - 1e-6).rounded(.up), 0), Double(most)))
            let to = Int(min(max((high + 1e-6).rounded(.down), -1), Double(most - 1)))
            return from <= to ? from...to : nil
        }
        guard let rows = span(min(a.y, b.y, c.y), max(a.y, b.y, c.y), key.rows),
            let columns = span(min(a.x, b.x, c.x), max(a.x, b.x, c.x), key.columns)
        else { return }
        for y in rows {
            for x in columns {
                let p = SIMD2(Double(x), Double(y))
                let second = ((p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)) / area
                let third = ((b.x - a.x) * (p.y - a.y) - (p.x - a.x) * (b.y - a.y)) / area
                guard second >= -1e-6, third >= -1e-6, second + third <= 1 + 1e-6 else { continue }
                let ink = t.0.ink * (1 - second - third) + t.1.ink * second + t.2.ink * third
                pixels[y * key.columns + x] = ink + ground * (1 - min(max(ink.w, 0), 1))
            }
        }
    }
}
