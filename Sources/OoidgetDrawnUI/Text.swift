public import Foundation
import OoidgetAppKit
public import OoidgetKit

/// Widths of single lines, as the renderer that draws them sets them.
@MainActor protocol TextMeasuring {
    func width(_ text: String, font: Font) -> Double
}

/// The substitute faces of the Mac's: Inter for its system face, JetBrains Mono for its monospaced one. Apple's may not
/// be shipped; letter shapes and widths differ from a Mac's.
public enum AdapterFonts {
    static let mono = "ooidget-adapter-mono"
    /// The application made last, which an `NSHostingView` made as on a Mac measures its text with. (The host makes
    /// an application on the main thread only.)
    private(set) nonisolated(unsafe) static weak var latest: Application?
    private static let folders = [
        "/usr/share/fonts", "/usr/local/share/fonts", NSHomeDirectory() + "/.local/share/fonts",
    ]

    private static func find(_ name: String) -> String? {
        var all = folders
        if let named = ProcessInfo.processInfo.environment["OOIDGET_ADAPTER_FONTS"] { all.insert(named, at: 0) }
        for folder in all {
            guard let files = FileManager.default.enumerator(atPath: folder) else { continue }
            while let file = files.nextObject() as? String {
                if (file as NSString).lastPathComponent == name { return folder + "/" + file }
            }
        }
        return nil
    }

    /// An application whose windows are set in the substitutes. A face that is not installed leaves the host's own,
    /// said on standard error.
    public static func application(name: String) throws -> Application {
        let body = find("InterVariable.ttf")
        let application = try Application(name: name, uiFont: body)
        latest = application
        if let file = find("JetBrainsMono-Regular.ttf") { try application.addFont(file: file, family: mono) }
        if body == nil { FileHandle.standardError.write(Data("ooidget adapters: Inter is not installed\n".utf8)) }
        return application
    }
}

/// A host's measures, each asked once.
@MainActor final class HostTextMeasure: TextMeasuring {
    private struct Key: Hashable {
        let text: String
        let font: Font
    }
    private let application: Application
    private var known: [Key: Double] = [:]
    private var saidUnmeasured = false
    /// Measures kept before they are thrown away and asked again.
    private static let kept = 20_000

    init(_ application: Application) { self.application = application }

    func width(_ text: String, font: Font) -> Double {
        let key = Key(text: text, font: font)
        if let width = known[key] { return width }
        let measured = application.lineWidth(
            text, family: font.mono ? AdapterFonts.mono : "", size: SubstituteFit.size(font), weight: font.weight)
        if measured == nil, !saidUnmeasured {
            saidUnmeasured = true
            _Desktop._report("the host measures no text: widths are guessed")
        }
        let width = measured ?? Double(text.count) * font.size / 2
        if known.count >= Self.kept { known = [:] }
        known[key] = width
        return width
    }
}

/// Where each letter to draw starts, from the start of spaced words. A letter follows the one before by that one's
/// advance in the pair, which keeps the face's kerning and asks only for short measures, as often the same as not;
/// ligatures come apart. For left-to-right words only.
@MainActor func spacedLetters(
    _ string: String, font: Font, spacing: Double, _ measure: TextMeasuring
) -> [(String, Double)] {
    var letters: [(String, Double)] = []
    var previous = ""
    var x = 0.0
    for character in string {
        let letter = String(character)
        if !previous.isEmpty {
            x += measure.width(previous + letter, font: font) - measure.width(letter, font: font) + spacing
        }
        previous = letter
        if !character.isWhitespace { letters.append((letter, x)) }
    }
    return letters
}

extension String {
    /// Whether any of it is written right to left (Hebrew, Arabic and their like, or a mark that says so).
    fileprivate var hasRightToLeft: Bool {
        unicodeScalars.contains {
            switch $0.value {
            case 0x0590...0x08FF, 0x200F, 0x202B, 0x202E, 0x2067, 0xFB1D...0xFDFF, 0xFE70...0xFEFF, 0x10800...0x10FFF,
                0x1E800...0x1EFFF:
                true
            default: false
            }
        }
    }
}

/// A stretch of text set one way.
struct Span: Equatable {
    var text: String
    var font: Font?
    var bold = false
    var italic = false
    var code = false
    var link: URL?
    var background: Color?
    var tracking: CGFloat?
    var kerning: CGFloat?
}

public struct Text: Primitive {
    public enum TruncationMode: Sendable { case head, middle, tail }

    let spans: [Span]
    public init<S: StringProtocol>(_ string: S) { spans = [Span(text: String(string))] }
    public init(verbatim string: String) { spans = [Span(text: string)] }
    public init(_ styled: AttributedString) {
        spans = styled.runs.map { run in
            let intent = run.inlinePresentationIntent ?? []
            return Span(
                text: String(styled[run.range].characters), font: run[AttributeScopes.SwiftUIAttributes.FontKey.self],
                bold: intent.contains(.stronglyEmphasized), italic: intent.contains(.emphasized),
                code: intent.contains(.code), link: run.link,
                background: run[AttributeScopes.SwiftUIAttributes.BackgroundKey.self],
                tracking: run[AttributeScopes.SwiftUIAttributes.TrackingKey.self],
                kerning: run[AttributeScopes.SwiftUIAttributes.KerningKey.self])
        }
    }

    private init(spans: [Span]) { self.spans = spans }

    /// Room added after every character; where both are set, tracking counts and kerning does not, as in SwiftUI.
    public func tracking(_ tracking: CGFloat) -> Text { spaced { $0.tracking = $0.tracking ?? tracking } }
    public func kerning(_ kerning: CGFloat) -> Text { spaced { $0.kerning = $0.kerning ?? kerning } }

    private func spaced(_ change: (inout Span) -> Void) -> Text {
        Text(
            spans: spans.map {
                var span = $0
                change(&span)
                return span
            })
    }

    var string: String { spans.map(\.text).joined() }

    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        // (among a menu's contents, words are a choice's name)
        return [TextNode(spans: spans, environment: environment, mover: context.mover("text"))]
    }
}

final class TextNode: Node {
    /// A run of a line: its text, its face and where it starts.
    struct Piece {
        var text: String
        var span: Span
        var font: Font
        var x: Double
        var width: Double
    }
    let spans: [Span]
    private let environment: EnvironmentValues
    /// Words broken into lines, and the numbers of the lines that end at a space the next one was broken at.
    private struct Broken {
        var lines: [[Piece]]
        var spaced: Set<Int>
    }
    private var laid: [(width: Double?, broken: Broken)] = []

    /// What a change of its colour goes by.
    private let mover: Mover?

    init(spans: [Span], environment: EnvironmentValues, mover: Mover? = nil) {
        self.spans = spans
        self.environment = environment
        self.mover = mover
    }

    private var font: Font { environment.font ?? .standard }
    override var words: String { spans.map(\.text).joined() }

    private func face(_ span: Span) -> Font {
        var face = span.font ?? font
        if span.bold { face.weight = max(face.weight, 700) }
        face.weight = max(face.weight, environment.leastWeight ?? 0)
        if span.code { face.mono = true }
        return face
    }

    private func width(_ pieces: [Piece], _ measure: TextMeasuring) -> Double {
        pieces.last.map { $0.x + $0.width } ?? 0
    }

    /// The room after each character of a run: its own tracking or the view's, else its own kerning or the view's.
    /// None for a run with right-to-left words: letters set one by one would come out in the reverse order.
    private func spacing(_ span: Span) -> Double {
        guard !span.text.hasRightToLeft else { return 0 }
        return Double(span.tracking ?? environment.tracking ?? span.kerning ?? environment.kerning ?? 0)
    }

    /// Words as wide as they are set: the spacing follows every character, the last one too.
    private func width(_ text: String, _ span: Span, _ font: Font, _ measure: TextMeasuring) -> Double {
        max(0, measure.width(text, font: font) + spacing(span) * Double(text.count))
    }

    private func append(_ text: String, _ span: Span, to line: inout [Piece], _ measure: TextMeasuring) {
        let face = face(span)
        if var last = line.last, last.span == span {
            // (the word's own width added: measuring the whole line again for each word is quadratic, and every
            //  line measured is one more kept by the cache)
            last.text += text
            last.width += width(text, span, face, measure)
            line[line.count - 1] = last
        } else {
            let wide = width(text, span, face, measure)
            line.append(Piece(text: text, span: span, font: face, x: width(line, measure), width: wide))
        }
    }

    /// Words with the spaces before them, and breaks, each with its span.
    private var tokens: [(String, Span)] {
        spans.flatMap { span -> [(String, Span)] in
            var tokens: [(String, Span)] = []
            var word = ""
            for character in span.text {
                // ("\r\n" is one Character: a line break of any kind is one)
                if character.isNewline || (character == " " && !word.allSatisfy({ $0 == " " })) {
                    tokens.append((word, span))
                    word = ""
                }
                if character.isNewline { tokens.append(("\n", span)) } else { word.append(character) }
            }
            if !word.isEmpty { tokens.append((word, span)) }
            return tokens
        }
    }

    /// The lines, and the numbers of those that go on from the one before with no space between: a word broken, or
    /// two runs that touch.
    private func wrap(_ available: Double, _ measure: TextMeasuring) -> (broken: Broken, midWord: Set<Int>) {
        var lines: [[Piece]] = [[]]
        var spaced: Set<Int> = []
        var midWord: Set<Int> = []
        for (token, span) in tokens {
            if token == "\n" {
                lines.append([])
                continue
            }
            var line = lines[lines.count - 1]
            var trial = line
            append(token, span, to: &trial, measure)
            if !line.isEmpty, width(trial, measure) > available + 0.5 {
                lines.append([])
                line = []
                trial = []
                if token.hasPrefix(" ") { spaced.insert(lines.count - 2) } else { midWord.insert(lines.count - 1) }
                append(String(token.drop { $0 == " " }), span, to: &trial, measure)
            }
            // (a word wider than a line is broken where it must be)
            while line.isEmpty, width(trial, measure) > available + 0.5, let whole = trial.first?.text, whole.count > 1
            {
                let kept = longest(whole.count - 1) {
                    width(String(whole.prefix($0)), span, face(span), measure) <= available
                }
                var head: [Piece] = []
                append(String(whole.prefix(max(kept, 1))), span, to: &head, measure)
                lines[lines.count - 1] = head
                midWord.insert(lines.count)
                lines.append([])
                trial = []
                append(String(whole.dropFirst(max(kept, 1))), span, to: &trial, measure)
            }
            lines[lines.count - 1] = trial
        }
        return (Broken(lines: lines, spaced: spaced), midWord)
    }

    /// The largest count up to `most` that fits, by halving.
    private func longest(_ most: Int, _ fits: (Int) -> Bool) -> Int {
        var low = 0
        var high = most
        while low < high {
            let middle = (low + high + 1) / 2
            if fits(middle) { low = middle } else { high = middle - 1 }
        }
        return low
    }

    private func cut(_ line: [Piece], _ available: Double, _ measure: TextMeasuring, always: Bool) -> [Piece] {
        guard always || width(line, measure) > available + 0.5, let first = line.first else { return line }
        let characters = Array(line.map(\.text).joined())
        let mode = environment.truncationMode
        func shortened(_ kept: Int) -> String {
            switch mode {
            case .tail: String(characters.prefix(kept)) + "…"
            case .head: "…" + String(characters.suffix(kept))
            case .middle: String(characters.prefix((kept + 1) / 2)) + "…" + String(characters.suffix(kept / 2))
            }
        }
        // (a cut line is set in its first run's face, and spaced by what all of it holds)
        var span = first.span
        span.text = String(characters)
        let kept = longest(characters.count) { width(shortened($0), span, first.font, measure) <= available }
        var result: [Piece] = []
        append(shortened(kept), span, to: &result, measure)
        return result
    }

    /// The lines at a width: broken at spaces, no more than the limit, the last one cut with an ellipsis.
    func lines(_ available: Double?, _ measure: TextMeasuring) -> [[Piece]] {
        broken(available, measure).lines
    }

    private func broken(_ available: Double?, _ measure: TextMeasuring) -> Broken {
        // (measured and then placed at one width: broken once)
        if let known = laid.first(where: { $0.width == available }) { return known.broken }
        let broken = limited(available, measure)
        laid.append((available, broken))
        return broken
    }

    private func limited(_ available: Double?, _ measure: TextMeasuring) -> Broken {
        let width = available.flatMap { $0.isFinite ? $0 : nil } ?? .infinity
        let (whole, midWord) = wrap(width, measure)
        let lines = whole.lines
        // (a limit under one line shows one, as SwiftUI does)
        guard let limit = environment.lineLimit.map({ max($0, 1) }), lines.count > limit else { return whole }
        var last = lines[limit - 1]
        for number in limit..<lines.count {
            for (index, piece) in lines[number].enumerated() {
                let gap = index == 0 && !midWord.contains(number) ? " " : ""
                append(gap + piece.text, piece.span, to: &last, measure)
            }
        }
        return Broken(
            lines: Array(lines.prefix(limit - 1)) + [cut(last, width, measure, always: true)],
            spaced: whole.spaced.filter { $0 < limit - 1 })
    }

    private var lineHeight: Double { font.line.height + Double(environment.lineSpacing) }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let broken = broken(proposal.width, measure)
        // (as a Mac measures: a line broken at a space keeps the space's width, up to what was offered)
        let offered = proposal.width ?? .infinity
        let widest = broken.lines.enumerated().reduce(0) { widest, line in
            let words = width(line.element, measure)
            guard broken.spaced.contains(line.offset) else { return max(widest, words) }
            let space = line.element.last.map { width(" ", $0.span, font, measure) } ?? 0
            return max(widest, words, min(words + space, offered))
        }
        // (up to a Mac's half points; never down: a box narrower than its text by a fraction would wrap it again)
        let rounded = (widest * 2).rounded(.up) / 2
        return CGSize(
            width: rounded, height: lineHeight * Double(broken.lines.count) - Double(environment.lineSpacing))
    }

    /// Whether the host draws some of it as pictures, whose colours are their own: a fade in the text's colour misses them.
    private static func hasEmoji(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        // (the lines are those of the box it is going to: a text is not wrapped anew on the way)
        let width = Double(rect.width)
        let rect = mover?.frame(rect) ?? rect
        guard !canvas.isOutOfSight(rect) else { return }
        let lines = lines(width, canvas.measure)
        let base = environment.foreground?._color ?? .primary
        // (one thing, however many lines and runs: none casts a shadow on another)
        canvas.painter.beginItem(
            apart: !lines.joined().contains { $0.span.background != nil || Self.hasEmoji($0.text) })
        defer { canvas.painter.endItem() }
        for (index, line) in lines.enumerated() {
            let free = width - self.width(line, canvas.measure)
            let shift =
                environment.textAlignment == .center ? free / 2 : environment.textAlignment == .trailing ? free : 0
            let top = Double(rect.minY) + lineHeight * Double(index)
            for piece in line {
                let x = Double(rect.minX) + max(shift, 0) + piece.x
                // (runs in another face or size stand on the line's baseline)
                let raised = top + font.line.baseline - piece.font.line.baseline
                let box = CGRect(x: x, y: raised, width: piece.width, height: piece.font.line.height)
                if let background = piece.span.background {
                    canvas.fill(box.insetBy(dx: -2, dy: 0), canvas.rgba(background, tint: environment.tint), radius: 4)
                }
                var color = canvas.ink(piece.span.link == nil ? base : .accentColor, tint: environment.tint)
                if piece.span.link == nil, let mover { color = mover.color(color) }
                canvas.text(
                    piece.text, x: x, top: raised, font: piece.font, italic: piece.span.italic,
                    spacing: spacing(piece.span), color)
                if let url = piece.span.link {
                    let open = environment.openURL
                    canvas.region("link \(url.absoluteString) \(Int(x)) \(Int(raised))", box) {
                        $0.press = { open(url) }
                    }
                    canvas.element("link", piece.text, box)
                }
            }
        }
        canvas.texts.append(words)
        canvas.box("text", words, rect)
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { font.line.baseline }
    override var hasBaseline: Bool { true }
    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        guard edge == .top || edge == .bottom else { return [.standard] }
        return [.text(size: font.size, top: edge == .top, leading: font.leading)]
    }
}
