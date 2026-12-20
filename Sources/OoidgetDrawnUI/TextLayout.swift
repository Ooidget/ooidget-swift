import Foundation
import OoidgetAppKit

/// A line under or through text, as a top-level name (the API surface Apple's SwiftUI module exposes).
public typealias LineStyle = Text.LineStyle

/// An attribute an app gives words of its own, kept on a run of text.
public protocol TextAttribute: Hashable {}

extension Text {
    /// How a line under or through words is drawn.
    public struct LineStyle: Hashable, Sendable {
        /// The pattern of a line's marks.
        public struct Pattern: Hashable, Sendable {
            let kind: Int
            public static let solid = Pattern(kind: 0)
            public static let dot = Pattern(kind: 1)
            public static let dash = Pattern(kind: 2)
            public static let dashDot = Pattern(kind: 3)
            public static let dashDotDot = Pattern(kind: 4)
        }
        public var pattern: Pattern
        public var color: Color?
        public init(pattern: Pattern = .solid, color: Color? = nil) {
            self.pattern = pattern
            self.color = color
        }
        public static let single = LineStyle(pattern: .solid, color: nil)
    }
}

extension Text {
    public func customAttribute<T: TextAttribute>(_ value: T) -> Text { self }

    /// A text laid out line by line: what a text renderer is given to draw.
    public struct Layout: RandomAccessCollection, Equatable {
        public var isTruncated = false
        var lines: [Line] = []
        init(lines: [Line] = [], isTruncated: Bool = false) {
            self.lines = lines
            self.isTruncated = isTruncated
        }
        init(text: String, width: CGFloat, height: CGFloat, ascent: CGFloat = 12, descent: CGFloat = 3) {
            let size = Font(size: 13).size
            let lineHeight = ascent + descent
            let count = Swift.max(1, Int((height / Swift.max(lineHeight, 1)).rounded(.up)))
            lines = (0..<count).map { index in
                let words = String(text.prefix(Int(Swift.max(1, width / Swift.max(size / 2, 1)))))
                let run = Run(
                    text: words,
                    bounds: TypographicBounds(
                        origin: CGPoint(x: 0, y: ascent), width: width,
                        ascent: ascent, descent: descent))
                return Line(runs: [run], origin: CGPoint(x: 0, y: Double(index) * Double(lineHeight)))
            }
        }
        public var startIndex: Int { 0 }
        public var endIndex: Int { lines.count }
        public subscript(index: Int) -> Line { lines[index] }
        public static func == (a: Layout, b: Layout) -> Bool {
            a.isTruncated == b.isTruncated && a.lines == b.lines
        }

        /// Where in the text a character stands.
        public struct CharacterIndex: Comparable, Hashable, Strideable, Sendable {
            var value: Int
            public static func < (a: CharacterIndex, b: CharacterIndex) -> Bool { a.value < b.value }
            public func advanced(by n: Int) -> CharacterIndex { CharacterIndex(value: value + n) }
            public func distance(to other: CharacterIndex) -> Int { other.value - value }
            public typealias Stride = Int
        }

        /// The box a run or line takes, with its baseline.
        public struct TypographicBounds: Equatable, Sendable {
            public var origin = CGPoint.zero
            public var width: CGFloat = 0
            public var ascent: CGFloat = 0
            public var descent: CGFloat = 0
            public var leading: CGFloat = 0
            public init() {}
            init(
                origin: CGPoint = .zero, width: CGFloat = 0, ascent: CGFloat = 0, descent: CGFloat = 0,
                leading: CGFloat = 0
            ) {
                self.origin = origin
                self.width = width
                self.ascent = ascent
                self.descent = descent
                self.leading = leading
            }
            public var rect: CGRect {
                CGRect(x: origin.x, y: origin.y - ascent, width: width, height: ascent + descent)
            }
        }

        /// Options for drawing a layout.
        public struct DrawingOptions: OptionSet, Sendable {
            public let rawValue: UInt32
            public init(rawValue: UInt32) { self.rawValue = rawValue }
            public static var disablesSubpixelQuantization: DrawingOptions { DrawingOptions(rawValue: 1 << 0) }
        }

        /// One line of the layout: its runs, side by side.
        public struct Line: RandomAccessCollection, Equatable {
            var runs: [Run]
            public var origin: CGPoint
            init(runs: [Run] = [], origin: CGPoint = .zero) {
                self.runs = runs
                self.origin = origin
            }
            public var startIndex: Int { 0 }
            public var endIndex: Int { runs.count }
            public subscript(index: Int) -> Run { runs[index] }
            public var typographicBounds: TypographicBounds {
                var bounds = TypographicBounds()
                bounds.origin = origin
                for run in runs {
                    let own = run.typographicBounds
                    bounds.width = Swift.max(bounds.width, own.width)
                    bounds.ascent = Swift.max(bounds.ascent, own.ascent)
                    bounds.descent = Swift.max(bounds.descent, own.descent)
                    bounds.leading = Swift.max(bounds.leading, own.leading)
                }
                return bounds
            }
            public static func == (a: Line, b: Line) -> Bool { a.origin == b.origin && a.runs == b.runs }
        }

        /// Words set one way, as a line holds them.
        public struct Run: RandomAccessCollection, Equatable {
            let text: String
            let bounds: TypographicBounds
            let direction: LayoutDirection
            let attributes: [ObjectIdentifier: AnyHashable]
            init(
                text: String = "", bounds: TypographicBounds = TypographicBounds(),
                direction: LayoutDirection = .leftToRight, attributes: [ObjectIdentifier: AnyHashable] = [:]
            ) {
                self.text = text
                self.bounds = bounds
                self.direction = direction
                self.attributes = attributes
            }
            public var startIndex: Int { 0 }
            public var endIndex: Int { text.count }
            public subscript(index: Int) -> RunSlice { self[index..<index + 1] }
            public subscript(bounds: Range<Int>) -> RunSlice { RunSlice(run: self, indices: bounds) }
            public subscript<T: TextAttribute>(key: T.Type) -> T? { attributes[ObjectIdentifier(key)]?.base as? T }
            public var layoutDirection: LayoutDirection { direction }
            public var typographicBounds: TypographicBounds { bounds }
            public var characterIndices: [CharacterIndex] {
                (startIndex..<endIndex).map { CharacterIndex(value: $0) }
            }
            public static func == (a: Run, b: Run) -> Bool {
                a.text == b.text && a.bounds == b.bounds && a.direction == b.direction
                    && a.attributes.mapValues(\.hashValue) == b.attributes.mapValues(\.hashValue)
            }
        }

        /// Some characters of a run.
        public struct RunSlice: RandomAccessCollection, Equatable {
            public var run: Run
            public var indices: Range<Int>
            public init(run: Run, indices: Range<Int>) {
                self.run = run
                self.indices = indices
            }
            public var startIndex: Int { indices.lowerBound }
            public var endIndex: Int { indices.upperBound }
            public subscript(index: Int) -> RunSlice { self[index..<index + 1] }
            public subscript(bounds: Range<Int>) -> RunSlice {
                get { RunSlice(run: run, indices: bounds) }
                set { indices = newValue.indices }
            }
            public subscript<T: TextAttribute>(key: T.Type) -> T? { run[key] }
            public var typographicBounds: TypographicBounds {
                let whole = run.typographicBounds
                var bounds = whole
                let share = run.text.isEmpty ? 0 : CGFloat(indices.count) / CGFloat(run.text.count)
                bounds.width = whole.width * share
                return bounds
            }
            public var characterIndices: [CharacterIndex] { indices.map { CharacterIndex(value: $0) } }
            public static func == (a: RunSlice, b: RunSlice) -> Bool {
                a.run == b.run && a.indices == b.indices
            }
        }
    }

    /// The preference a text renderer's anchor leaves: where the text was put and its layout.
    public struct LayoutKey: PreferenceKey {
        public struct AnchoredLayout: Equatable {
            public var origin: Anchor<CGPoint>
            public var layout: Text.Layout
        }
        public typealias Value = [AnchoredLayout]
        public static var defaultValue: [AnchoredLayout] { [] }
        public static func reduce(value: inout [AnchoredLayout], nextValue: () -> [AnchoredLayout]) {
            value += nextValue()
        }
    }
}

extension Text.LineStyle {
    public init?(nsUnderlineStyle: NSUnderlineStyle) {
        switch nsUnderlineStyle {
        case .single: self = .single
        case .thick: self = .init(pattern: Text.LineStyle.Pattern(kind: 6), color: nil)
        case .double: self = .init(pattern: Text.LineStyle.Pattern(kind: 5), color: nil)
        case .patternDot: self = .init(pattern: .dot, color: nil)
        case .patternDash: self = .init(pattern: .dash, color: nil)
        case .patternDashDot: self = .init(pattern: .dashDot, color: nil)
        case .patternDashDotDot: self = .init(pattern: .dashDotDot, color: nil)
        default: return nil
        }
    }
}

extension NSUnderlineStyle {
    public init(_ lineStyle: Text.LineStyle) {
        switch lineStyle.pattern.kind {
        case 0: self = .single
        case 1: self = .patternDot
        case 2: self = .patternDash
        case 3: self = .patternDashDot
        case 4: self = .patternDashDotDot
        case 5: self = .double
        case 6: self = .thick
        default: self = []
        }
    }
}
