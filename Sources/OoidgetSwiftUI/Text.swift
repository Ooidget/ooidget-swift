/// Widths of single lines, as the renderer that draws them sets them.
@MainActor public protocol TextMeasuring {
    func width(_ text: String, size: Double, weight: Int) -> Double
}

/// A face's line and its baseline, in ems: the usual proportions of an interface face, until the host says its own.
enum LineMetrics {
    static let height = 1.25
    static let baseline = 0.98
}

public struct Text: Primitive {
    public enum TruncationMode: Sendable { case head, middle, tail }

    let string: String
    public init<S: StringProtocol>(_ string: S) { self.string = String(string) }
    public init(verbatim string: String) { self.string = string }

    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        let font = environment.font ?? .body
        return [
            TextNode(
                string: string, font: font, color: environment.foreground?._color ?? .label,
                lineLimit: environment.lineLimit, truncation: environment.truncationMode)
        ]
    }
}

final class TextNode: Node {
    let string: String
    let font: Font
    let color: Color
    let lineLimit: Int?
    let truncation: Text.TruncationMode

    init(string: String, font: Font, color: Color, lineLimit: Int?, truncation: Text.TruncationMode) {
        self.string = string
        self.font = font
        self.color = color
        self.lineLimit = lineLimit
        self.truncation = truncation
    }

    private var lineHeight: Double { (font.size * LineMetrics.height).rounded(.up) }

    private func width(_ text: String, _ measure: TextMeasuring) -> Double {
        measure.width(text, size: font.size, weight: font.weight)
    }

    /// The lines at a width: broken at spaces, no more than the limit, the last one cut with an ellipsis.
    func lines(_ available: Double?, _ measure: TextMeasuring) -> [String] {
        let paragraphs = string.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let available, available.isFinite else { return Array(paragraphs.prefix(lineLimit ?? .max)) }
        var lines = paragraphs.flatMap { wrap($0, available, measure) }
        // (a limit under one line shows one, as SwiftUI does)
        if let lineLimit = lineLimit.map({ max($0, 1) }), lines.count > lineLimit {
            let rest = lines[(lineLimit - 1)...].joined(separator: " ")
            lines = Array(lines.prefix(lineLimit - 1)) + [rest]
        }
        return lines.map { cut($0, available, measure) }
    }

    private func wrap(_ paragraph: String, _ available: Double, _ measure: TextMeasuring) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
            let longer = line.isEmpty ? String(word) : line + " " + word
            if !line.isEmpty, width(longer, measure) > available + 0.01 {
                lines.append(line)
                line = String(word)
            } else {
                line = longer
            }
        }
        return lines + [line]
    }

    private func cut(_ line: String, _ available: Double, _ measure: TextMeasuring) -> String {
        guard width(line, measure) > available + 0.01 else { return line }
        let characters = Array(line)
        func shortened(_ kept: Int) -> String {
            switch truncation {
            case .tail: String(characters.prefix(kept)) + "…"
            case .head: "…" + String(characters.suffix(kept))
            case .middle: String(characters.prefix((kept + 1) / 2)) + "…" + String(characters.suffix(kept / 2))
            }
        }
        // (the most characters that fit, by halving)
        var low = 0
        var high = characters.count
        while low < high {
            let middle = (low + high + 1) / 2
            if width(shortened(middle), measure) <= available { low = middle } else { high = middle - 1 }
        }
        return shortened(low)
    }

    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let lines = lines(proposal.width, measure)
        // (rounded up: a box narrower than its text by a fraction would wrap it again)
        let widest = lines.reduce(0) { max($0, width($1, measure)) }.rounded(.up)
        return CGSize(width: widest, height: lineHeight * Double(lines.count))
    }

    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        for (index, line) in lines(Double(rect.width), scene.measure).enumerated() {
            let box = CGRect(
                x: Double(rect.minX), y: Double(rect.minY) + lineHeight * Double(index), width: Double(rect.width),
                height: lineHeight)
            scene.text(line, box, font: font, color: color)
        }
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { font.size * LineMetrics.baseline }
}
