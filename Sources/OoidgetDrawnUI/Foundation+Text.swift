public import Foundation
import Synchronization

// What Apple's Foundation has for styled text and Linux's lacks: SwiftUI's attributes, and inline Markdown.

/// What a run of text means: Foundation's type, with Apple's values.
public struct InlinePresentationIntent: OptionSet, Hashable, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let emphasized = InlinePresentationIntent(rawValue: 1)
    public static let stronglyEmphasized = InlinePresentationIntent(rawValue: 2)
    public static let code = InlinePresentationIntent(rawValue: 4)
    public static let strikethrough = InlinePresentationIntent(rawValue: 32)
}

extension AttributedString {
    /// An image that goes with the text, as a sticker or a face of the system's.
    public struct AdaptiveImageGlyph: Hashable, Sendable {
        let contentIdentifier: String
        public init(contentIdentifier: String) { self.contentIdentifier = contentIdentifier }
    }
}

extension AttributeScopes {
    /// The text attributes Core Text has on Apple's systems.
    public struct CoreTextAttributes {
        public struct TextAlignmentAttribute: AttributedStringKey {
            public typealias Value = Int
            public static let name = "CTTextAlignment"
        }
        public struct LineHeightAttribute: AttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "NSLineHeight"
        }
    }
    /// The accessibility attributes of attributed text.
    public struct AccessibilityAttributes {}
    public struct SwiftUIAttributes: AttributeScope {
        public enum FontAttribute: AttributedStringKey, DecodableAttributedStringKey, EncodableAttributedStringKey {
            public typealias Value = Font
            public static let name = "SwiftUI.Font"
            public static func decode(from decoder: Decoder) throws -> Font {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "a font is not decoded"))
            }
            public static func encode(_ value: Font, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode("\(value)")
            }
        }
        public typealias FontKey = FontAttribute
        public enum BackgroundColorAttribute: AttributedStringKey, DecodableAttributedStringKey,
            EncodableAttributedStringKey
        {
            public typealias Value = Color
            public static let name = "SwiftUI.BackgroundColor"
            public static func decode(from decoder: Decoder) throws -> Value {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "a colour is not decoded"))
            }
            public static func encode(_ value: Value, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode("\(value)")
            }
        }
        public typealias BackgroundKey = BackgroundColorAttribute
        public enum ForegroundColorAttribute: AttributedStringKey, DecodableAttributedStringKey,
            EncodableAttributedStringKey
        {
            public typealias Value = Color
            public static let name = "SwiftUI.ForegroundColor"
            public static func decode(from decoder: Decoder) throws -> Value {
                throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "a colour is not decoded"))
            }
            public static func encode(_ value: Value, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode("\(value)")
            }
        }
        public enum TrackingAttribute: AttributedStringKey, DecodableAttributedStringKey, EncodableAttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.Tracking"
            public static func decode(from decoder: Decoder) throws -> CGFloat {
                try decoder.singleValueContainer().decode(CGFloat.self)
            }
            public static func encode(_ value: CGFloat, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode(value)
            }
        }
        public typealias TrackingKey = TrackingAttribute
        public enum KerningAttribute: AttributedStringKey, DecodableAttributedStringKey, EncodableAttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.Kern"
            public static func decode(from decoder: Decoder) throws -> CGFloat {
                try decoder.singleValueContainer().decode(CGFloat.self)
            }
            public static func encode(_ value: CGFloat, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode(value)
            }
        }
        public typealias KerningKey = KerningAttribute
        public enum BaselineOffsetAttribute: AttributedStringKey, DecodableAttributedStringKey,
            EncodableAttributedStringKey
        {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.BaselineOffset"
            public static func decode(from decoder: Decoder) throws -> BaselineOffsetAttribute.Value {
                try decoder.singleValueContainer().decode(CGFloat.self)
            }
            public static func encode(_ value: BaselineOffsetAttribute.Value, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode(value)
            }
        }
        public enum StrikethroughStyleAttribute: AttributedStringKey,
            DecodableAttributedStringKey, EncodableAttributedStringKey
        {
            public typealias Value = Text.LineStyle
            public static let name = "SwiftUI.StrikethroughStyle"
            public static func decode(from decoder: Decoder) throws -> Value {
                throw DecodingError.dataCorrupted(
                    .init(codingPath: [], debugDescription: "a line style is not decoded"))
            }
            public static func encode(_ value: Value, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode(value.pattern.kind)
            }
        }
        public enum UnderlineStyleAttribute: AttributedStringKey,
            DecodableAttributedStringKey, EncodableAttributedStringKey
        {
            public typealias Value = Text.LineStyle
            public static let name = "SwiftUI.UnderlineStyle"
            public static func decode(from decoder: Decoder) throws -> Value {
                throw DecodingError.dataCorrupted(
                    .init(codingPath: [], debugDescription: "a line style is not decoded"))
            }
            public static func encode(_ value: Value, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode(value.pattern.kind)
            }
        }
        public enum AdaptiveImageGlyphAttribute: AttributedStringKey,
            DecodableAttributedStringKey, EncodableAttributedStringKey
        {
            public typealias Value = AttributedString.AdaptiveImageGlyph
            public static let name = "NSAdaptiveImageGlyph"
            public static var inheritedByAddedText: Bool {
                get { false }
                set {}
            }
            public static var runBoundaries: AttributedString.AttributeRunBoundaries? { nil }
            public static func decode(from decoder: Decoder) throws -> AttributedString.AdaptiveImageGlyph {
                throw DecodingError.dataCorrupted(
                    .init(codingPath: [], debugDescription: "an adaptive image glyph is not decoded"))
            }
            public static func encode(_ value: AttributedString.AdaptiveImageGlyph, to encoder: Encoder) throws {
                var single = encoder.singleValueContainer()
                try single.encode(value.contentIdentifier)
            }
        }
        public enum IntentKey: AttributedStringKey {
            public typealias Value = InlinePresentationIntent
            public static let name = "NSInlinePresentationIntent"
        }
        public let inlinePresentationIntent: IntentKey
        public let font: FontAttribute
        public let foregroundColor: ForegroundColorAttribute
        public let backgroundColor: BackgroundColorAttribute
        public let tracking: TrackingAttribute
        public let kern: KerningAttribute
        public let baselineOffset: BaselineOffsetAttribute
        public let strikethroughStyle: StrikethroughStyleAttribute
        public let underlineStyle: UnderlineStyleAttribute
        public let adaptiveImageGlyph: AdaptiveImageGlyphAttribute
        public var accessibility: AccessibilityAttributes {
            fatalError("accessibility attributes are not read here")
        }
        public var alignment: CoreTextAttributes.TextAlignmentAttribute {
            fatalError("alignment is not read here")
        }
        public var lineHeight: CoreTextAttributes.LineHeightAttribute {
            fatalError("line height is not read here")
        }
        public let foundation: FoundationAttributes
    }
    public var swiftUI: SwiftUIAttributes.Type { SwiftUIAttributes.self }
}

extension AttributeDynamicLookup {
    public subscript<T: AttributedStringKey>(
        dynamicMember path: KeyPath<AttributeScopes.SwiftUIAttributes, T>
    ) -> T { self[T.self] }
}

extension AttributedString {
    public struct MarkdownParsingOptions: Sendable {
        public enum InterpretedSyntax: Sendable { case full, inlineOnly, inlineOnlyPreservingWhitespace }
        public var interpretedSyntax: InterpretedSyntax
        public init(interpretedSyntax: InterpretedSyntax = .full) { self.interpretedSyntax = interpretedSyntax }
    }

    /// Inline Markdown only - emphasis, code spans, links, backslash escapes -, whitespace kept, whatever syntax is
    /// asked for.
    public init(markdown: String, options: MarkdownParsingOptions = MarkdownParsingOptions()) throws {
        self = InlineMarkdown.parsed(markdown)
    }
}

private enum InlineMarkdown {
    /// A view asks for the same words again at every frame, and unmatched marks cost the square of their length.
    private static let known = Mutex<[String: AttributedString]>([:])
    private static let kept = 500

    static func parsed(_ markdown: String) -> AttributedString {
        if let before = known.withLock({ $0[markdown] }) { return before }
        let parsed = parse(Array(markdown)[...], intent: [])
        known.withLock {
            if $0.count >= kept { $0 = [:] }
            $0[markdown] = parsed
        }
        return parsed
    }

    static func parse(_ text: ArraySlice<Character>, intent: InlinePresentationIntent) -> AttributedString {
        var result = AttributedString()
        var plain = ""
        var at = text.startIndex
        func flush() {
            guard !plain.isEmpty else { return }
            result += run(plain, intent)
            plain = ""
        }
        while at < text.endIndex {
            if text[at] == "\\", at + 1 < text.endIndex, text[at + 1].isPunctuation {
                plain.append(text[at + 1])
                at += 2
            } else if let (piece, next) = code(text, at, intent) ?? link(text, at, intent)
                ?? address(text, at, intent) ?? emphasis(text, at, intent)
            {
                flush()
                result += piece
                at = next
            } else {
                plain.append(text[at])
                at += 1
            }
        }
        flush()
        return result
    }

    private static func run(_ text: String, _ intent: InlinePresentationIntent) -> AttributedString {
        var piece = AttributedString(text)
        if !intent.isEmpty { piece.inlinePresentationIntent = intent }
        return piece
    }

    private static func find(_ marker: [Character], in text: ArraySlice<Character>, from start: Int) -> Int? {
        var at = start
        while at + marker.count <= text.endIndex {
            if text[at..<at + marker.count].elementsEqual(marker) { return at }
            at += 1
        }
        return nil
    }

    private static func code(
        _ text: ArraySlice<Character>, _ at: Int, _ intent: InlinePresentationIntent
    ) -> (AttributedString, Int)? {
        guard text[at] == "`", let end = find(["`"], in: text, from: at + 1), end > at + 1 else { return nil }
        return (run(String(text[(at + 1)..<end]), intent.union(.code)), end + 1)
    }

    private static func link(
        _ text: ArraySlice<Character>, _ at: Int, _ intent: InlinePresentationIntent
    ) -> (AttributedString, Int)? {
        guard text[at] == "[", let middle = find(["]", "("], in: text, from: at + 1),
            let end = find([")"], in: text, from: middle + 2)
        else { return nil }
        var words = parse(text[(at + 1)..<middle], intent: intent)
        words.link = url(String(text[(middle + 2)..<end]))
        return (words, end + 1)
    }

    /// An address written as it is, up to a space and without the punctuation after it.
    private static func address(
        _ text: ArraySlice<Character>, _ at: Int, _ intent: InlinePresentationIntent
    ) -> (AttributedString, Int)? {
        guard text[at] == "h" || text[at] == "w",
            at == text.startIndex || text[at - 1].isWhitespace || "*_~(".contains(text[at - 1]),
            let scheme = ["http://", "https://", "www."].first(where: { text[at...].starts(with: $0) })
        else { return nil }
        var end = text[at...].firstIndex { $0.isWhitespace || $0 == "<" } ?? text.endIndex
        while end > at {
            let last = text[end - 1]
            let closes = last == ")" && text[at..<end].count { $0 == ")" } > text[at..<end].count { $0 == "(" }
            guard closes || "?!.,:*_~'\"".contains(last) else { break }
            end -= 1
        }
        guard end - at > scheme.count else { return nil }
        let written = String(text[at..<end])
        var words = run(written, intent)
        words.link = url(scheme == "www." ? "http://" + written : written)
        return (words, end)
    }

    /// An address, in whose server a value's mark cannot stand: it is named there (`LocalizedStringKey.name`).
    private static func url(_ address: String) -> URL? {
        URL(string: address)
            ?? URL(
                string: address.unicodeScalars.map { LocalizedStringKey.name(ofMark: $0) ?? String($0) }.joined())
    }

    private static func isOfWord(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "_" }

    private static func emphasis(
        _ text: ArraySlice<Character>, _ at: Int, _ intent: InlinePresentationIntent
    ) -> (AttributedString, Int)? {
        for marker in ["**", "__", "~~", "*", "_"] {
            let mark = Array(marker)
            let isUnderscore = mark[0] == "_"
            guard at + mark.count < text.endIndex, text[at..<at + mark.count].elementsEqual(mark),
                !text[at + mark.count].isWhitespace,
                // (an underscore inside a word is part of it)
                !isUnderscore || at == text.startIndex || !isOfWord(text[at - 1])
            else { continue }
            var close = find(mark, in: text, from: at + mark.count + 1)
            while let end = close {
                let after = end + mark.count
                let isInWord = isUnderscore && after < text.endIndex && isOfWord(text[after])
                if !text[end - 1].isWhitespace, !isInWord { break }
                close = find(mark, in: text, from: end + 1)
            }
            guard let end = close else { continue }
            let added: InlinePresentationIntent =
                mark[0] == "~" ? .strikethrough : mark.count == 2 ? .stronglyEmphasized : .emphasized
            return (parse(text[(at + mark.count)..<end], intent: intent.union(added)), end + mark.count)
        }
        return nil
    }
}
