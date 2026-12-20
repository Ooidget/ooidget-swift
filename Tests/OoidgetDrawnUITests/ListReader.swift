import Foundation

/// A draw list read back (host/patches/01's format): what the tests compare.
enum Drawn: Equatable, CustomStringConvertible {
    case pushTransform([Float])
    case popTransform
    case pushOpacity(Float)
    case popOpacity
    case clip(Shape)
    case unclip
    case fill(Shape, Paint)
    case stroke(Shape, width: Float, cap: UInt8, join: UInt8, Paint)
    case shadow(Shape, sigma: Float, dx: Float, dy: Float, colour: UInt32)
    case text(x: Float, baseline: Float, size: Float, colour: UInt32, family: String, words: String)
    case backdrop(Shape, sigma: Float)
    /// A glass or material: `Backdrop.numbers`.
    case glass(Shape, [Float])
    case pushBlur(CGRect, sigma: Float)
    case popBlur
    /// What follows is seen through the 3 x 3 matrix, row-major; the area is all it can reach.
    case pushProject(CGRect, matrix: [Float])
    case popProject
    /// What follows casts the shadow of all it draws; the area is all the two can reach.
    case pushShadow(CGRect, sigma: Float, dx: Float, dy: Float, colour: UInt32)
    case popShadow
    /// What follows is one picture, put by the host's blend mode onto what is under it.
    case pushGroup(CGRect, mode: UInt8)
    case popGroup

    struct Shape: Equatable {
        var evenOdd: Bool
        /// Each verb: its kind (0 move, 1 line, 2 quad, 3 cubic, 4 close) and points.
        var verbs: [(UInt8, [Float])]
        static func == (a: Shape, b: Shape) -> Bool {
            a.evenOdd == b.evenOdd && a.verbs.count == b.verbs.count
                && zip(a.verbs, b.verbs).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        }
        /// The box round every point.
        var box: CGRect {
            let points = verbs.flatMap { verb in
                stride(from: 0, to: verb.1.count, by: 2).map { (verb.1[$0], verb.1[$0 + 1]) }
            }
            let xs = points.map(\.0)
            let ys = points.map(\.1)
            guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return .null }
            return CGRect(x: CGFloat(x0), y: CGFloat(y0), width: CGFloat(x1 - x0), height: CGFloat(y1 - y0))
        }
        var moves: Int { verbs.filter { $0.0 == 0 }.count }
    }

    enum Paint: Equatable {
        case solid(UInt32)
        case linear(from: CGPoint, to: CGPoint, stops: Int)
        case radial(centre: CGPoint, radius: Float, stops: Int)
        case elliptical(centre: CGPoint, radii: CGSize, stops: Int)
        case sweep(centre: CGPoint, in: CGSize, start: Float, span: Float, stops: Int)
        case pixels(CGRect, columns: Int, rows: Int, [UInt32])
    }

    var description: String {
        switch self {
        case .pushTransform(let m): "pushTransform \(m)"
        case .popTransform: "popTransform"
        case .pushOpacity(let alpha): "pushOpacity \(alpha)"
        case .popOpacity: "popOpacity"
        case .clip(let s): "clip \(s.box)"
        case .unclip: "unclip"
        case .fill(let s, let p): "fill \(s.box) \(p)"
        case .stroke(let s, let w, _, _, _): "stroke \(s.box) \(w)"
        case .shadow(let s, let sigma, let dx, let dy, let colour): "shadow \(s.box) \(sigma) \(dx) \(dy) \(colour)"
        case .text(let x, let baseline, let size, _, _, let words): "text \(words) at \(x) \(baseline) size \(size)"
        case .backdrop(let s, let sigma): "backdrop \(s.box) \(sigma)"
        case .glass(let s, let numbers): "glass \(s.box) \(numbers)"
        case .pushBlur(let area, let sigma): "pushBlur \(area) \(sigma)"
        case .popBlur: "popBlur"
        case .pushProject(let area, let matrix): "pushProject \(area) \(matrix)"
        case .popProject: "popProject"
        case .pushShadow(let area, let sigma, let dx, let dy, let colour):
            "pushShadow \(area) \(sigma) \(dx) \(dy) \(colour)"
        case .popShadow: "popShadow"
        case .pushGroup(let area, let mode): "pushGroup \(area) \(mode)"
        case .popGroup: "popGroup"
        }
    }

    /// What a text set to a width was drawn with.
    struct Fit: Equatable {
        var words: String
        var width: Float
        var tracking: Float
        var isTabular: Bool
    }

    static func fits(_ bytes: [UInt8]) -> [Fit] {
        var fits: [Fit] = []
        _ = read(bytes, &fits)
        return fits
    }
    static func read(_ bytes: [UInt8]) -> [Drawn] {
        var fits: [Fit] = []
        return read(bytes, &fits)
    }
    private static func read(_ bytes: [UInt8], _ fits: inout [Fit]) -> [Drawn] {
        var at = 0
        func byte() -> UInt8 {
            defer { at += 1 }
            return bytes[at]
        }
        func u32() -> UInt32 {
            defer { at += 4 }
            return (0..<4).reduce(UInt32(0)) { $0 | UInt32(bytes[at + $1]) << (8 * $1) }
        }
        func u16() -> UInt16 {
            defer { at += 2 }
            return UInt16(bytes[at]) | UInt16(bytes[at + 1]) << 8
        }
        func number() -> Float { Float(bitPattern: u32()) }
        func string() -> String {
            let count = Int(u32())
            defer { at += count }
            return String(decoding: bytes[at..<at + count], as: UTF8.self)
        }
        func shape() -> Shape {
            let evenOdd = byte() != 0
            let count = Int(u32())
            let points: [UInt8: Int] = [0: 2, 1: 2, 2: 4, 3: 6, 4: 0]
            return Shape(
                evenOdd: evenOdd,
                verbs: (0..<count).map { _ in
                    let kind = byte()
                    return (kind, (0..<points[kind]!).map { _ in number() })
                })
        }
        func paint() -> Paint {
            switch byte() {
            case 0: return .solid(u32())
            case 1:
                let (x0, y0, x1, y1) = (number(), number(), number(), number())
                let count = Int(byte())
                for _ in 0..<count { _ = (number(), u32()) }
                return .linear(
                    from: CGPoint(x: CGFloat(x0), y: CGFloat(y0)), to: CGPoint(x: CGFloat(x1), y: CGFloat(y1)),
                    stops: count)
            case 3:
                let (x, y, rx, ry) = (number(), number(), number(), number())
                let count = Int(byte())
                for _ in 0..<count { _ = (number(), u32()) }
                return .elliptical(
                    centre: CGPoint(x: CGFloat(x), y: CGFloat(y)),
                    radii: CGSize(width: CGFloat(rx), height: CGFloat(ry)),
                    stops: count)
            case 4:
                let (x, y, start, span) = (number(), number(), number(), number())
                let size = CGSize(width: CGFloat(number()), height: CGFloat(number()))
                let count = Int(byte())
                for _ in 0..<count { _ = (number(), u32()) }
                return .sweep(
                    centre: CGPoint(x: CGFloat(x), y: CGFloat(y)), in: size, start: start, span: span, stops: count)
            case 5:
                let (x, y, w, h) = (number(), number(), number(), number())
                let (columns, rows) = (Int(u16()), Int(u16()))
                return .pixels(
                    CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h)), columns: columns,
                    rows: rows, (0..<columns * rows).map { _ in u32() })
            default:
                let (x, y, r) = (number(), number(), number())
                let count = Int(byte())
                for _ in 0..<count { _ = (number(), u32()) }
                return .radial(centre: CGPoint(x: CGFloat(x), y: CGFloat(y)), radius: r, stops: count)
            }
        }
        var found: [Drawn] = []
        while at < bytes.count {
            switch byte() {
            case 1: found.append(.pushTransform((0..<6).map { _ in number() }))
            case 2: found.append(.popTransform)
            case 3: found.append(.pushOpacity(number()))
            case 4: found.append(.popOpacity)
            case 5: found.append(.clip(shape()))
            case 6: found.append(.unclip)
            case 7: found.append(.fill(shape(), paint()))
            case 8:
                let s = shape()
                let width = number()
                let (cap, join) = (byte(), byte())
                found.append(.stroke(s, width: width, cap: cap, join: join, paint()))
            case 9:
                let s = shape()
                found.append(.shadow(s, sigma: number(), dx: number(), dy: number(), colour: u32()))
            case 10:
                let (x, baseline, size) = (number(), number(), number())
                _ = (u16(), byte())
                let colour = u32()
                let family = string()
                found.append(
                    .text(x: x, baseline: baseline, size: size, colour: colour, family: family, words: string()))
            case 12: found.append(.backdrop(shape(), sigma: number()))
            case 13: found.append(.glass(shape(), (0..<13).map { _ in number() }))
            case 14:
                let (x, y, w, h) = (number(), number(), number(), number())
                let area = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
                found.append(.pushBlur(area, sigma: number()))
            case 15: found.append(.popBlur)
            case 16:
                let (x, y, w, h) = (number(), number(), number(), number())
                let area = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
                found.append(.pushProject(area, matrix: (0..<9).map { _ in number() }))
            case 17: found.append(.popProject)
            case 18:
                let (x, y, w, h) = (number(), number(), number(), number())
                let area = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
                found.append(.pushShadow(area, sigma: number(), dx: number(), dy: number(), colour: u32()))
            case 19: found.append(.popShadow)
            case 20:
                let (x, baseline, size) = (number(), number(), number())
                _ = u16()
                let style = byte()
                let colour = u32()
                let (width, tracking) = (number(), number())
                let family = string()
                let words = string()
                found.append(
                    .text(x: x, baseline: baseline, size: size, colour: colour, family: family, words: words))
                fits.append(Fit(words: words, width: width, tracking: tracking, isTabular: style & 2 != 0))
            case 21:
                let mode = byte()
                let (x, y, w, h) = (number(), number(), number(), number())
                let area = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
                found.append(.pushGroup(area, mode: mode))
            case 22: found.append(.popGroup)
            default: fatalError("not a command")
            }
        }
        return found
    }
}

extension Array where Element == Drawn {
    var fills: [(CGRect, Drawn.Paint)] {
        compactMap { if case .fill(let s, let p) = $0 { (s.box, p) } else { nil } }
    }
    var strokes: [(Drawn.Shape, Float)] {
        compactMap { if case .stroke(let s, let w, _, _, _) = $0 { (s, w) } else { nil } }
    }
    var texts: [(x: Float, baseline: Float, words: String)] {
        compactMap { if case .text(let x, let b, _, _, _, let w) = $0 { (x, b, w) } else { nil } }
    }
}
