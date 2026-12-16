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
}

extension AttributeScopes {
    public struct SwiftUIAttributes: AttributeScope {
        public enum FontKey: AttributedStringKey {
            public typealias Value = Font
            public static let name = "SwiftUI.Font"
        }
        public enum BackgroundKey: AttributedStringKey {
            public typealias Value = Color
            public static let name = "SwiftUI.BackgroundColor"
        }
        public enum TrackingKey: AttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.Tracking"
        }
        public enum KerningKey: AttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.Kern"
        }
        public enum IntentKey: AttributedStringKey {
            public typealias Value = InlinePresentationIntent
            public static let name = "NSInlinePresentationIntent"
        }
        public let inlinePresentationIntent: IntentKey
        public let font: FontKey
        public let backgroundColor: BackgroundKey
        public let tracking: TrackingKey
        public let kern: KerningKey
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
            } else if let (piece, next) = code(text, at, intent) ?? link(text, at, intent) ?? emphasis(text, at, intent)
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
        words.link = URL(string: String(text[(middle + 2)..<end]))
        return (words, end + 1)
    }

    private static func emphasis(
        _ text: ArraySlice<Character>, _ at: Int, _ intent: InlinePresentationIntent
    ) -> (AttributedString, Int)? {
        for marker in ["**", "__", "*", "_"] {
            let mark = Array(marker)
            guard at + mark.count < text.endIndex, text[at..<at + mark.count].elementsEqual(mark),
                !text[at + mark.count].isWhitespace,
                // (an underscore inside a word is part of it)
                mark[0] != "_" || at == text.startIndex || !text[at - 1].isLetter,
                let end = find(mark, in: text, from: at + mark.count + 1), !text[end - 1].isWhitespace
            else { continue }
            let added: InlinePresentationIntent = mark.count == 2 ? .stronglyEmphasized : .emphasized
            return (parse(text[(at + mark.count)..<end], intent: intent.union(added)), end + mark.count)
        }
        return nil
    }
}
