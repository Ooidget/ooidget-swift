public import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics
public import OoidgetKit

/// Widths of single lines, as the renderer that draws them sets them.
@MainActor protocol TextMeasuring {
    func width(_ text: String, font: Font) -> Double
    /// How wide the substitute face itself sets the words, which are then spaced to `width`.
    func natural(_ text: String, font: Font) -> Double
}

extension TextMeasuring {
    func natural(_ text: String, font: Font) -> Double { width(text, font: font) }

    /// Where the letter after the first `count` stands in a line as it is drawn.
    func offset(after count: Int, in line: String, font: Font) -> Double {
        _SystemFace.offset(
            after: String(line.prefix(count)), in: line, width: width(line, font: font), tabular: font.tabular
        ) {
            natural($0, font: font)
        } ?? 0
    }
}

/// The substitute faces of the Mac's: Inter for its system face, JetBrains Mono for its monospaced one. Apple's may not
/// be shipped; letter shapes and widths differ from a Mac's.
public enum AdapterFonts {
    static let mono = "ooidget-adapter-mono"
    /// Inter's italic, a file of its own; "" (the upright face) where it is not installed.
    private(set) nonisolated(unsafe) static var italic = ""
    /// The application made last, which an `NSHostingView` made as on a Mac measures its text with. (The host makes
    /// an application on the main thread only.) An app that draws with faces of its own adds them to it
    /// (`Application.addFont(file:family:)`) once its window is open.
    public private(set) nonisolated(unsafe) static weak var latest: Application?
    private static let folders = [
        "/usr/share/fonts", "/usr/local/share/fonts", NSHomeDirectory() + "/.local/share/fonts",
    ]

    private static func find(_ name: String) -> String? {
        var all = folders
        // (an app's own copy, beside its program, is looked for first)
        if let program = Bundle.main.executableURL?.resolvingSymlinksInPath() {
            all.insert(program.deletingLastPathComponent().appendingPathComponent("fonts").path, at: 0)
        }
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
        if let file = find("InterVariable-Italic.ttf") {
            let family = "ooidget-adapter-italic"
            try application.addFont(file: file, family: family)
            italic = family
        }
        if body == nil { FileHandle.standardError.write(Data("ooidget adapters: Inter is not installed\n".utf8)) }
        return application
    }
}

/// Of a pass with no window: every word is nothing.
struct Unmeasured: TextMeasuring {
    func width(_ text: String, font: Font) -> Double { 0 }
    func natural(_ text: String, font: Font) -> Double { 0 }
}

/// A host's measures, each asked once.
@MainActor final class HostTextMeasure: TextMeasuring {
    private struct Key: Hashable {
        let text: String
        let font: Font
        var isNatural = false
    }
    private let application: Application
    private var known: [Key: Double] = [:]
    fileprivate var breaks: [TextNode.BreakKey: TextNode.Broken] = [:]
    private var saidUnmeasured = false
    /// Measures kept before they are thrown away and asked again.
    private static let kept = 20_000

    init(_ application: Application) { self.application = application }

    func width(_ text: String, font: Font) -> Double {
        let key = Key(text: text, font: font)
        if let width = known[key] { return width }
        let width = SubstituteFit.width(text, font) { natural($0, font: font) } ?? natural(text, font: font)
        keep(width, key)
        return width
    }

    func natural(_ text: String, font: Font) -> Double {
        let key = Key(text: text, font: font, isNatural: true)
        if let width = known[key] { return width }
        let measured = application.lineWidth(
            text, family: font.mono ? AdapterFonts.mono : font.family ?? "", size: SubstituteFit.size(font),
            weight: font.weight)
        if measured == nil, !saidUnmeasured {
            saidUnmeasured = true
            _Desktop._report("the host measures no text: widths are guessed")
        }
        let width = measured ?? Double(text.count) * font.size / 2
        keep(width, key)
        return width
    }

    private func keep(_ width: Double, _ key: Key) {
        if known.count >= Self.kept { known = [:] }
        known[key] = width
    }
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
struct Span: Hashable {
    var text: String
    var font: Font?
    var bold = false
    var italic = false
    var code = false
    var link: URL?
    var background: Color?
    var tracking: CGFloat?
    var kerning: CGFloat?
    var weight: Int?
    /// `fontWeight(nil)`: what a view round it says of weight is not for it.
    var hasNoWeight = false
    /// Asked for by name, where `bold` is Markdown's: a weight that is said counts over it.
    var isBold: Bool?
    var tabular = false
    var underline: Text.Line?
    var strikethrough: Text.Line?
    var baselineOffset: CGFloat?
    var color: Color?
    var design: Font.Design?
    var width: Font.Width?
    var monospaced: Bool?
}

public struct Text: Primitive, Equatable {
    public enum TruncationMode: Sendable { case head, middle, tail }

    public enum Case: Sendable { case uppercase, lowercase }
    /// A line under or through words, in their colour unless it has its own; `isShown` false takes one away.
    struct Line: Hashable {
        var isShown = true
        var pattern: Text.LineStyle.Pattern = .solid
        var color: Color?
    }

    let spans: [Span]
    let foregroundStyle: AnyShapeStyle?
    @_disfavoredOverload
    public init<S: StringProtocol>(_ string: S) {
        spans = [Span(text: String(string))]
        foregroundStyle = nil
    }
    public init(verbatim string: String) {
        spans = [Span(text: string)]
        foregroundStyle = nil
    }
    // (an AttributedString can be a literal too: one in quotes is a key, with its Markdown)
    @_disfavoredOverload
    public init(_ styled: AttributedString) {
        spans = styled.runs.map { run in
            let intent = run.inlinePresentationIntent ?? []
            return Span(
                text: String(styled[run.range].characters), font: run[AttributeScopes.SwiftUIAttributes.FontKey.self],
                bold: intent.contains(.stronglyEmphasized), italic: intent.contains(.emphasized),
                code: intent.contains(.code), link: run.link,
                background: run[AttributeScopes.SwiftUIAttributes.BackgroundKey.self],
                tracking: run[AttributeScopes.SwiftUIAttributes.TrackingKey.self],
                kerning: run[AttributeScopes.SwiftUIAttributes.KerningKey.self],
                strikethrough: intent.contains(.strikethrough) ? Line() : nil)
        }
        foregroundStyle = nil
    }

    init(spans: [Span], foregroundStyle: AnyShapeStyle? = nil) {
        self.spans = spans
        self.foregroundStyle = foregroundStyle
    }

    /// Room added after every character; where both are set, tracking counts and kerning does not, as in SwiftUI.
    public func tracking(_ tracking: CGFloat) -> Text { changed { $0.tracking = $0.tracking ?? tracking } }
    public func kerning(_ kerning: CGFloat) -> Text { changed { $0.kerning = $0.kerning ?? kerning } }

    // What a text says of itself counts over what is said later, or round it.
    public func font(_ font: Font?) -> Text { changed { $0.font = $0.font ?? font } }
    public func fontWeight(_ weight: Font.Weight?) -> Text {
        changed {
            guard !$0.hasNoWeight else { return }
            $0.weight = $0.weight ?? weight?.value
            $0.hasNoWeight = $0.weight == nil
        }
    }
    public func bold() -> Text { bold(true) }
    public func bold(_ isActive: Bool) -> Text { changed { $0.isBold = $0.isBold ?? isActive } }
    public func italic() -> Text { changed { $0.italic = true } }
    public func italic(_ isActive: Bool) -> Text { isActive ? italic() : self }
    public func monospacedDigit() -> Text { changed { $0.tabular = true } }
    public func underline(_ isActive: Bool = true, color: Color? = nil) -> Text {
        changed { $0.underline = $0.underline ?? Line(isShown: isActive, color: color) }
    }
    public func underline(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern, color: Color? = nil) -> Text {
        changed { $0.underline = $0.underline ?? Line(isShown: isActive, pattern: pattern, color: color) }
    }
    public func strikethrough(_ isActive: Bool = true, color: Color? = nil) -> Text {
        changed { $0.strikethrough = $0.strikethrough ?? Line(isShown: isActive, color: color) }
    }
    public func strikethrough(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern, color: Color? = nil) -> Text {
        changed { $0.strikethrough = $0.strikethrough ?? Line(isShown: isActive, pattern: pattern, color: color) }
    }
    public func baselineOffset(_ offset: CGFloat) -> Text {
        changed { $0.baselineOffset = $0.baselineOffset ?? offset }
    }
    public func fontDesign(_ design: Font.Design?) -> Text { changed { $0.design = design } }
    public func fontWidth(_ width: Font.Width?) -> Text { changed { $0.width = width } }
    public func monospaced(_ isActive: Bool = true) -> Text { changed { $0.monospaced = isActive } }
    public func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> Text { self }
    public func accessibilityTextContentType(_ type: AccessibilityTextContentType) -> Text { self }
    public func speechAdjustedPitch(_ value: Double) -> Text { self }
    public func speechAlwaysIncludesPunctuation(_ value: Bool = true) -> Text { self }
    public func speechAnnouncementsQueued(_ value: Bool = true) -> Text { self }
    public func speechSpellsOutCharacters(_ value: Bool = true) -> Text { self }
    public func textScale(_ scale: Text.Scale, isEnabled: Bool = true) -> Text { self }
    public func typesettingLanguage(_ language: Locale.Language, isEnabled: Bool = true) -> Text { self }
    public func typesettingLanguage(_ language: TypesettingLanguage, isEnabled: Bool = true) -> Text { self }
    public func textVariant<T: TextVariantPreference>(_ variant: T) -> some View { self }
    nonisolated public static func == (a: Text, b: Text) -> Bool { a.spans == b.spans }
    public func foregroundColor(_ color: Color?) -> Text { changed { $0.color = $0.color ?? color } }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> Text {
        Text(spans: spans, foregroundStyle: AnyShapeStyle(style))
    }
    public static func + (a: Text, b: Text) -> Text {
        Text(spans: a.spans + b.spans, foregroundStyle: a.foregroundStyle ?? b.foregroundStyle)
    }

    private func changed(_ change: (inout Span) -> Void) -> Text {
        Text(
            spans: spans.map {
                var span = $0
                change(&span)
                return span
            }, foregroundStyle: foregroundStyle)
    }

    var string: String { spans.map(\.text).joined() }

    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        // (among a menu's contents, words are a choice's name)
        return [
            TextNode(
                spans: spans, environment: environment, mover: context.mover("text"),
                foregroundStyle: foregroundStyle)
        ]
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
    fileprivate struct Broken {
        var lines: [[Piece]]
        var spaced: Set<Int>
        /// What its faces were scaled by to fit.
        var scale = 1.0
    }
    /// A line's place in the text: its top, its height, and its baseline below its top.
    private struct Box {
        var top: Double
        var height: Double
        var baseline: Double
    }
    private var laid: [(width: Double?, height: Double?, broken: Broken)] = []

    /// One run at its original scale. The resolved face includes inherited weight and style.
    fileprivate struct BreakKey: Hashable {
        let span: Span
        let face: Font
        let width: Double?
        let limit: Int?
        let mode: Text.TruncationMode
        let tracking, kerning: CGFloat?
    }

    /// What a change of its colour goes by.
    private let mover: Mover?
    /// The style this text was given itself, over the environment's.
    private let foregroundStyle: AnyShapeStyle?

    private var foreground: AnyShapeStyle? { foregroundStyle ?? environment.foreground }

    init(
        spans: [Span], environment: EnvironmentValues, mover: Mover? = nil,
        foregroundStyle: AnyShapeStyle? = nil
    ) {
        self.spans =
            environment.textCase.map { written in
                spans.map {
                    var span = $0
                    span.text = written == .uppercase ? span.text.uppercased() : span.text.lowercased()
                    return span
                }
            } ?? spans
        self.environment = environment
        self.mover = mover
        self.foregroundStyle = foregroundStyle
    }

    /// What its faces are scaled by while its lines are tried (`minimumScaleFactor`).
    private var scale = 1.0
    /// The face of the first words, by which it stands among other views.
    private var font: Font { spans.first?.font ?? environment.font ?? .standard }
    override var words: String { spans.map(\.text).joined() }

    private func face(_ span: Span) -> Font {
        var face = environment.said(
            of: span.font ?? environment.font ?? .standard, weight: span.weight, hasNoWeight: span.hasNoWeight,
            isBold: span.isBold)
        if span.bold { face.weight = max(face.weight, 700) }
        face.weight = max(face.weight, environment.leastWeight ?? 0)
        if span.code { face.mono = true }
        if span.tabular { face.tabular = true }
        if span.italic { face.slanted = true }
        if let design = span.design {
            face.design = design
            face.mono = design == .monospaced
        }
        if let width = span.width { face.widthValue = width.value }
        if let monospaced = span.monospaced { face.mono = monospaced }
        return scale == 1 ? face : face.scaled(scale)
    }

    /// Whether one colour can move from what it was to what it is.
    private var isOfOneColor: Bool { spans.allSatisfy { $0.color == spans[0].color } }

    private func offset(_ span: Span) -> Double { Double(span.baselineOffset ?? environment.baselineOffset) }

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
        broken(available, nil, measure).lines
    }

    private var least: Double { min(max(Double(environment.minimumScaleFactor), 0.01), 1) }

    private func broken(_ available: Double?, _ height: Double?, _ measure: TextMeasuring) -> Broken {
        // (a height matters only to words that may shrink to it)
        let height = least < 1 ? height : nil
        // (measured and then placed at one width: broken once)
        if let known = laid.first(where: { $0.width == available && $0.height == height }) { return known.broken }
        let broken: Broken
        if least == 1, spans.count == 1, spans[0].text.utf8.count <= 256, let host = measure as? HostTextMeasure {
            let key = BreakKey(
                span: spans[0], face: face(spans[0]), width: available, limit: environment.lineLimit,
                mode: environment.truncationMode, tracking: environment.tracking, kerning: environment.kerning)
            if let cached = host.breaks[key] {
                broken = cached
            } else {
                broken = limited(available, height, measure)
                if host.breaks.count >= 2048 { host.breaks.removeAll(keepingCapacity: true) }
                host.breaks[key] = broken
            }
        } else {
            broken = limited(available, height, measure)
        }
        laid.append((available, height, broken))
        return broken
    }

    private func limited(_ available: Double?, _ height: Double?, _ measure: TextMeasuring) -> Broken {
        let width = available.flatMap { $0.isFinite ? $0 : nil } ?? .infinity
        // (a limit under one line shows one, as SwiftUI does)
        let limit = environment.lineLimit.map { max($0, 1) } ?? .max
        func fits(_ broken: Broken) -> Bool {
            broken.lines.count <= limit && (height.map { Self.height(boxes(broken)) <= $0 + 0.01 } ?? true)
        }
        var (whole, midWord) = wrap(width, measure)
        guard !fits(whole) else { return whole }
        // (no size is small enough for breaks of its own)
        let breaks = spans.reduce(1) { $0 + $1.text.count(where: \.isNewline) }
        if least < 1, breaks <= limit {
            // (the largest size that fits, to a hundredth; none does: cut at the least)
            defer { scale = 1 }
            func tried(_ hundredths: Int) -> (broken: Broken, midWord: Set<Int>) {
                scale = min(max(Double(hundredths) / 100, least), 1)
                var found = wrap(width, measure)
                found.broken.scale = scale
                return found
            }
            let lowest = Int((least * 100).rounded(.up))
            let sizes = lowest..<max(100, lowest + 1)
            // (a smaller line can be the taller, so a height is tried size by size)
            let largest =
                height == nil
                ? lowest + longest(sizes.count - 1) { fits(tried(lowest + $0).broken) }
                : sizes.last { fits(tried($0).broken) } ?? lowest
            (whole, midWord) = tried(largest)
            return cutToLimit(whole, midWord, limit, width, measure)
        }
        return cutToLimit(whole, midWord, limit, width, measure)
    }

    private static func height(_ boxes: [Box]) -> Double { boxes.last.map { $0.top + $0.height } ?? 0 }

    private func cutToLimit(
        _ whole: Broken, _ midWord: Set<Int>, _ limit: Int, _ width: Double, _ measure: TextMeasuring
    ) -> Broken {
        let lines = whole.lines
        guard lines.count > limit else { return whole }
        var last = lines[limit - 1]
        for number in limit..<lines.count {
            // (past a break of the text's own nothing is shown)
            guard midWord.contains(number) || whole.spaced.contains(number - 1) else { break }
            for (index, piece) in lines[number].enumerated() {
                let gap = index == 0 && !midWord.contains(number) ? " " : ""
                append(gap + piece.text, piece.span, to: &last, measure)
            }
        }
        return Broken(
            lines: Array(lines.prefix(limit - 1)) + [cut(last, width, measure, always: true)],
            spaced: whole.spaced.filter { $0 < limit - 1 }, scale: whole.scale)
    }

    /// Where its lines are: each as tall as its tallest words, raised ones with the room they are raised by.
    private func boxes(_ broken: Broken) -> [Box] {
        let plain = broken.scale == 1 ? font : font.scaled(broken.scale)
        var boxes: [Box] = []
        var top = 0.0
        for line in broken.lines {
            var (above, below, pitch) = (0.0, 0.0, 0.0)
            for (face, raised) in line.isEmpty ? [(plain, 0)] : line.map({ ($0.font, offset($0.span)) }) {
                let own = face.line
                above = max(above, own.baseline + max(raised, 0))
                below = max(below, own.height - own.baseline - min(raised, 0))
                pitch = max(pitch, face.pitch ?? 0)
            }
            boxes.append(Box(top: top, height: above + below, baseline: above))
            top += max(above + below, pitch) + Double(environment.lineSpacing)
        }
        return boxes
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let broken = broken(proposal.width, proposal.height, measure)
        // (as a Mac measures: a line broken at a space keeps the space's width, up to what was offered)
        let offered = proposal.width ?? .infinity
        let widest = broken.lines.enumerated().reduce(0) { widest, line in
            let words = width(line.element, measure)
            guard broken.spaced.contains(line.offset) else { return max(widest, words) }
            let space = line.element.last.map { width(" ", $0.span, $0.font, measure) } ?? 0
            return max(widest, words, min(words + space, offered))
        }
        // (up to a Mac's half points; never down: a box narrower than its text by a fraction would wrap it again)
        let rounded = (widest * 2).rounded(.up) / 2
        let height = Self.height(boxes(broken))
        // (placed in the box it asked for, it is the words that were measured)
        if broken.scale < 1 { laid.append((rounded, height, broken)) }
        return CGSize(width: rounded, height: height)
    }

    /// Whether the host draws some of it as pictures, whose colours are their own: a fade in the text's colour misses them.
    private static func hasEmoji(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        // (a gradient runs over the box of all the lines, seen where the words are. A run in a colour of its own has no part
        //  in it: a text that holds one is set in the gradient's first colour)
        guard let style = foreground, style._gradient != nil, canvas.emphasis == nil,
            spans.allSatisfy({ $0.color == nil && $0.link == nil && $0.background == nil })
        else { return placeWords(rect, nil, &canvas) }
        let box = mover?.frame(rect) ?? rect
        guard !canvas.isOutOfSight(box) else { return }
        let paint = canvas.paint(style, in: box, tint: environment.tint)
        // (letters may reach a little out of their line's box)
        let reach = box.insetBy(dx: -font.size / 2, dy: -font.size / 2)
        // (emoji keep their own colours, as on the Mac: they are drawn once more, with the letters all but clear)
        let hasEmoji = Self.hasEmoji(words)
        canvas.masked(
            keeps: !hasEmoji, { $0.painter.fill(.rounded(reach, 0), paint) }, by: { placeWords(rect, .black, &$0) })
        if hasEmoji { placeWords(rect, Color.black.opacity(1 / 255), &canvas) }
    }

    /// Its words, all in `ink` when there is one.
    private func placeWords(_ rect: CGRect, _ ink: Color?, _ canvas: inout PaintCanvas) {
        // (the lines are those of the box it is going to: a text is not wrapped anew on the way)
        let (width, height) = (Double(rect.width), Double(rect.height))
        let rect = mover?.frame(rect) ?? rect
        guard !canvas.isOutOfSight(rect) else { return }
        let broken = broken(width, height, canvas.measure)
        let lines = broken.lines
        let base = ink ?? foreground?._color ?? .primary
        // (one thing, however many lines and runs: none casts a shadow on another)
        canvas.painter.beginItem(
            apart: !lines.joined().contains { $0.span.background != nil || Self.hasEmoji($0.text) })
        defer { canvas.painter.endItem() }
        for (line, place) in zip(lines, boxes(broken)) {
            let free = width - self.width(line, canvas.measure)
            let shift =
                environment.textAlignment == .center ? free / 2 : environment.textAlignment == .trailing ? free : 0
            let baseline = Double(rect.minY) + place.top + place.baseline
            for piece in line {
                let x = Double(rect.minX) + max(shift, 0) + piece.x
                // (runs in another face or size stand on the line's baseline)
                let raised = baseline - offset(piece.span) - piece.font.line.baseline
                let box = CGRect(x: x, y: raised, width: piece.width, height: piece.font.line.height)
                if let background = piece.span.background {
                    canvas.fill(box.insetBy(dx: -2, dy: 0), canvas.rgba(background, tint: environment.tint), radius: 4)
                }
                var color =
                    piece.span.link == nil
                    ? canvas.ink(piece.span.color ?? base, tint: environment.tint)
                    : environment.tint.map { canvas.rgba($0) } ?? canvas.linkInk
                if piece.span.link == nil, piece.span.color == nil || isOfOneColor, ink == nil, let mover {
                    color = mover.color(color)
                }
                canvas.text(
                    piece.text, x: x, top: raised, font: piece.font, italic: piece.font.slanted, width: piece.width,
                    spacing: spacing(piece.span), color)
                drawRules(piece, x: x, baseline: raised + piece.font.line.baseline, color, &canvas)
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

    /// The lines under and through words.
    private func drawRules(_ piece: Piece, x: Double, baseline: Double, _ color: _RGBA, _ canvas: inout PaintCanvas) {
        let size = piece.font.size
        // (on the half points a Mac's screen has; not broken round a letter that reaches into it, as on a Mac)
        func halves(_ v: Double) -> Double { (v * 2).rounded() / 2 }
        let rules = [
            (piece.span.underline ?? environment.underline, 0.115),
            (piece.span.strikethrough ?? environment.strikethrough, -0.293),
        ]
        for (rule, place) in rules {
            guard let rule, rule.isShown else { continue }
            let box = CGRect(
                x: x, y: halves(baseline + place * size), width: piece.width, height: max(halves(size / 13), 0.5))
            canvas.fill(box, rule.color.map { canvas.rgba($0, tint: environment.tint) } ?? color)
        }
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        boxes(broken(Double(size.width), Double(size.height), measure)).first?.baseline ?? font.line.baseline
    }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        guard let last = boxes(broken(Double(size.width), Double(size.height), measure)).last else {
            return font.line.baseline
        }
        return last.top + last.baseline
    }
    override var hasBaseline: Bool { true }
    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        guard edge == .top || edge == .bottom else { return [.standard] }
        return [.text(size: font.size, top: edge == .top, leading: font.leading)]
    }
}
