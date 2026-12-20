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

extension AttributedString {
    public mutating func transform<E: Error>(
        updating selection: inout AttributedTextSelection,
        body: (inout AttributedString) throws(E) -> Void
    ) throws(E) {
        try body(&self)
    }

    public mutating func transformAttributes<E: Error>(
        in selection: inout AttributedTextSelection,
        body: (inout AttributeContainer) throws(E) -> Void
    ) throws(E) {
        switch selection.indices(in: self) {
        case .ranges(let ranges):
            for range in ranges.ranges {
                let runs = self[range].runs.map { ($0.range, $0.attributes) }
                for (runRange, attributes) in runs {
                    var container = attributes
                    try body(&container)
                    self[runRange].setAttributes(container)
                }
            }
        case .insertionPoint:
            var container = selection.typing ?? AttributeContainer()
            try body(&container)
            selection.typing = container
        }
    }

    public mutating func replaceSelection(
        _ selection: inout AttributedTextSelection, with newContent: some AttributedStringProtocol
    ) {
        var replacement = AttributedString()
        replacement.append(newContent)
        switch selection.indices(in: self) {
        case .ranges(let ranges):
            replaceSelection(ranges: ranges, with: replacement, selection: &selection)
        case .insertionPoint(let index):
            replaceSubrange(index..<index, with: replacement)
            let after = self.index(index, offsetByCharacters: replacement.characters.count)
            selection = AttributedTextSelection(insertionPoint: after, typingAttributes: selection.typing)
        }
    }

    public mutating func replaceSelection(
        _ selection: inout AttributedTextSelection, withCharacters newContent: some Collection<Character>
    ) {
        let replacement = AttributedString(String(newContent))
        switch selection.indices(in: self) {
        case .ranges(let ranges):
            replaceSelection(ranges: ranges, with: replacement, selection: &selection)
        case .insertionPoint(let index):
            replaceSubrange(index..<index, with: replacement)
            let after = self.index(index, offsetByCharacters: replacement.characters.count)
            selection = AttributedTextSelection(insertionPoint: after, typingAttributes: selection.typing)
        }
    }

    public subscript(selection: AttributedTextSelection) -> DiscontiguousAttributedSubstring {
        switch selection.indices(in: self) {
        case .ranges(let ranges):
            return self[ranges]
        case .insertionPoint:
            return self[RangeSet<AttributedString.Index>()]
        }
    }

    private mutating func replaceSelection(
        ranges: RangeSet<AttributedString.Index>, with replacement: AttributedString,
        selection: inout AttributedTextSelection
    ) {
        var insertion = self.startIndex
        for range in ranges.ranges.sorted(by: { $0.lowerBound > $1.lowerBound }) {
            let start = range.lowerBound
            replaceSubrange(range, with: replacement)
            insertion = self.index(start, offsetByCharacters: replacement.characters.count)
        }
        if !ranges.isEmpty {
            selection = AttributedTextSelection(insertionPoint: insertion)
        }
    }
}
