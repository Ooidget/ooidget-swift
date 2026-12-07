import Foundation
import OoidgetAppKit

/// SVG path data as an outline: M, L, H, V, C, S, Q, T, A and Z, absolute and relative.
enum SVGPath {
    private struct Reader {
        var rest: Substring
        // (SVG's separators: any white space, tabs and carriage returns of a file among them, and commas)
        mutating func skip() { rest = rest.drop { $0.isWhitespace || $0 == "," } }
        mutating func command() -> Character? {
            skip()
            guard let first = rest.first, first.isLetter else { return nil }
            rest = rest.dropFirst()
            return first
        }
        mutating func number() -> Double? {
            skip()
            var end = rest.startIndex
            var dotted = false
            if end < rest.endIndex, rest[end] == "-" || rest[end] == "+" { end = rest.index(after: end) }
            while end < rest.endIndex, rest[end].isNumber || (rest[end] == "." && !dotted) {
                dotted = dotted || rest[end] == "."
                end = rest.index(after: end)
            }
            end = pastExponent(end)
            guard let value = Double(rest[..<end]) else { return nil }
            rest = rest[end...]
            return value
        }
        /// Where a number's exponent ends, if one starts at `start`: SVG allows it, and a tiny number printed by a
        /// program has one.
        private func pastExponent(_ start: Substring.Index) -> Substring.Index {
            guard start < rest.endIndex, rest[start] == "e" || rest[start] == "E" else { return start }
            var end = rest.index(after: start)
            if end < rest.endIndex, rest[end] == "-" || rest[end] == "+" { end = rest.index(after: end) }
            return rest[end...].firstIndex { !$0.isNumber } ?? rest.endIndex
        }
        /// An arc's flag: one digit, which may run into what follows (`a1 1 0 00-1 1`).
        mutating func flag() -> Double? {
            skip()
            guard let first = rest.first, first == "0" || first == "1" else { return nil }
            rest = rest.dropFirst()
            return first == "1" ? 1 : 0
        }
        mutating func numbers(_ count: Int, arc: Bool = false) -> [Double]? {
            var all: [Double] = []
            for index in 0..<count {
                guard let value = arc && (index == 3 || index == 4) ? flag() : number() else { return nil }
                all.append(value)
            }
            return all
        }
    }

    private static let counts: [Character: Int] = [
        "M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4, "T": 2, "A": 7, "Z": 0,
    ]

    /// The outline as it is drawn: where the pen is, and where its subpath began.
    private struct Pen {
        let scale: Double
        let origin: CGPoint
        var path = ListPath()
        private var at = (x: 0.0, y: 0.0)
        private var start = (x: 0.0, y: 0.0)
        /// The last curve's far control point, which `S` and `T` mirror.
        private var cubicControl: (Double, Double)?
        private var quadControl: (Double, Double)?

        init(scale: Double, origin: CGPoint) {
            self.scale = scale
            self.origin = origin
        }

        private func place(_ p: (Double, Double)) -> (Double, Double) {
            (Double(origin.x) + p.0 * scale, Double(origin.y) + p.1 * scale)
        }

        private mutating func line(to end: (Double, Double)) {
            let p = place(end)
            path.verbs.append(.line(p.0, p.1))
            at = end
        }

        private mutating func cubic(_ a: (Double, Double), _ b: (Double, Double), _ end: (Double, Double)) {
            let (p, q, r) = (place(a), place(b), place(end))
            path.verbs.append(.cubic(p.0, p.1, q.0, q.1, r.0, r.1))
            at = end
        }

        /// One command with its numbers.
        mutating func draw(_ command: Character, _ n: [Double], relative: Bool) {
            let base = relative ? at : (x: 0.0, y: 0.0)
            func point(_ index: Int) -> (Double, Double) { (base.x + n[index], base.y + n[index + 1]) }
            let (lastCubic, lastQuad) = (cubicControl, quadControl)
            (cubicControl, quadControl) = (nil, nil)
            func mirrored(_ control: (Double, Double)?) -> (Double, Double) {
                control.map { (2 * at.x - $0.0, 2 * at.y - $0.1) } ?? at
            }
            func quad(_ control: (Double, Double), _ end: (Double, Double)) {
                let from = at
                cubic(
                    (from.x + 2 * (control.0 - from.x) / 3, from.y + 2 * (control.1 - from.y) / 3),
                    (end.0 + 2 * (control.0 - end.0) / 3, end.1 + 2 * (control.1 - end.1) / 3), end)
                quadControl = control
            }
            switch command {
            case "S":
                let (first, second, end) = (mirrored(lastCubic), point(0), point(2))
                cubic(first, second, end)
                cubicControl = second
            case "Q": quad(point(0), point(2))
            case "T": quad(mirrored(lastQuad), point(0))
            case "M":
                at = point(0)
                start = at
                let p = place(at)
                path.verbs.append(.move(p.0, p.1))
            case "L": line(to: point(0))
            case "H": line(to: (base.x + n[0], at.y))
            case "V": line(to: (at.x, base.y + n[0]))
            case "C":
                let second = point(2)
                cubic(point(0), second, point(4))
                cubicControl = second
            case "A":
                let end = point(5)
                for c in SVGPath.arc(from: at, to: end, radius: abs(n[0]), large: n[3] != 0, sweep: n[4] != 0) {
                    cubic((c.0, c.1), (c.2, c.3), (c.4, c.5))
                }
                at = end
            default:
                path.verbs.append(.close)
                at = start
            }
        }
    }

    /// The outline of the data; what could not be read is said, as a symbol that is half drawn must not pass for whole.
    @MainActor static func parse(_ data: String, scale: Double, origin: CGPoint) -> ListPath {
        let (path, rest) = parsed(data, scale: scale, origin: origin)
        if !rest.isEmpty { _Desktop._report("SVG path data is not read from: \(rest.prefix(24))") }
        return path
    }

    /// The outline, and the data from where it stopped (empty when all was read).
    static func parsed(_ data: String, scale: Double, origin: CGPoint) -> (path: ListPath, rest: Substring) {
        var reader = Reader(rest: data[...])
        var pen = Pen(scale: scale, origin: origin)
        var last: Character?
        while true {
            reader.skip()
            if reader.rest.isEmpty { break }
            let start = reader.rest
            guard let letter = reader.command() ?? last, let count = counts[Character(letter.uppercased())],
                let numbers = reader.numbers(count, arc: letter == "a" || letter == "A")
            else {
                reader.rest = start
                break
            }
            let command = Character(letter.uppercased())
            let relative = letter.isLowercase
            pen.draw(command, numbers, relative: relative)
            // (more pairs after a move are lines; nothing repeats a close)
            last = command == "M" ? (relative ? "l" : "L") : command == "Z" ? nil : letter
        }
        reader.skip()
        return (pen.path, reader.rest)
    }

    /// A circular arc as cubics (symbols have no ellipses).
    private static func arc(
        from a: (Double, Double), to b: (Double, Double), radius: Double, large: Bool, sweep: Bool
    ) -> [(Double, Double, Double, Double, Double, Double)] {
        let dx = (b.0 - a.0) / 2
        let dy = (b.1 - a.1) / 2
        let half = (dx * dx + dy * dy).squareRoot()
        guard half > 0 else { return [] }
        let r = max(radius, half)
        let off = ((r * r - half * half).squareRoot() / half) * (large != sweep ? 1 : -1)
        let cx = a.0 + dx - dy * off
        let cy = a.1 + dy + dx * off
        let start = atan2(a.1 - cy, a.0 - cx)
        var turn = atan2(b.1 - cy, b.0 - cx) - start
        if sweep, turn <= 0 { turn += 2 * .pi }
        if !sweep, turn >= 0 { turn -= 2 * .pi }
        let pieces = max(1, Int((abs(turn) / (.pi / 2)).rounded(.up)))
        let step = turn / Double(pieces)
        let k = 4.0 / 3 * tan(step / 4) * r
        return (0..<pieces).map { index in
            let from = start + step * Double(index)
            let to = from + step
            return (
                cx + r * cos(from) - k * sin(from), cy + r * sin(from) + k * cos(from),
                cx + r * cos(to) + k * sin(to), cy + r * sin(to) - k * cos(to),
                cx + r * cos(to), cy + r * sin(to)
            )
        }
    }
}
