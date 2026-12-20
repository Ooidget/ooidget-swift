import Foundation

public struct AttributedTextSelection: Equatable, Sendable {
    public enum Indices: Equatable, Sendable {
        case insertionPoint(AttributedString.Index)
        case ranges(RangeSet<AttributedString.Index>)
        public static func == (a: Indices, b: Indices) -> Bool {
            switch (a, b) {
            case (.insertionPoint(let x), .insertionPoint(let y)): return x == y
            case (.ranges(let x), .ranges(let y)): return x == y
            default: return false
            }
        }
    }
    var selection: Indices
    var typing: AttributeContainer?

    public init() {
        selection = .ranges(RangeSet())
        typing = nil
    }
    public init(insertionPoint: AttributedString.Index, typingAttributes: AttributeContainer? = nil) {
        selection = .insertionPoint(insertionPoint)
        typing = typingAttributes
    }
    public init(ranges: RangeSet<AttributedString.Index>) {
        selection = .ranges(ranges)
        typing = nil
    }
    public init(range: Range<AttributedString.Index>) {
        selection = .ranges(RangeSet(range))
        typing = nil
    }
    public static func == (a: AttributedTextSelection, b: AttributedTextSelection) -> Bool {
        a.selection == b.selection
    }
    public func indices(in text: AttributedString) -> Indices { selection }
    public func affinity(in text: AttributedString) -> TextSelectionAffinity {
        if case .insertionPoint = selection { return .downstream }
        return .automatic
    }
    public func typingAttributes(in text: AttributedString) -> AttributeContainer {
        typing ?? AttributeContainer()
    }
    public func attributes(in text: AttributedString) -> Attributes<AttributedString> {
        Attributes(text: text, selection: selection)
    }

    public struct Attributes<Text>: Sequence {
        public typealias Element = AttributeContainer
        public typealias Iterator = IndexingIterator<[AttributeContainer]>
        let values: [AttributeContainer]
        init() { values = [] }
        init(text: Text, selection: Indices) { values = [] }
        public func makeIterator() -> Iterator {
            values.makeIterator()
        }
        public subscript<K: AttributedStringKey>(
            type: KeyPath<AttributeDynamicLookup, K>
        ) -> some Sequence<K.Value?> where K.Value: Sendable {
            [K.Value?]()
        }
        public subscript<K: AttributedStringKey>(
            type: K.Type
        ) -> some Sequence<K.Value?> where K.Value: Sendable {
            [K.Value?]()
        }
    }
}
