import Foundation

/// What one edge of a view asks for beside a neighbour: SwiftUI's `ViewSpacing`, which a stack that names no spacing
/// puts between two views by what they are. Apple documents no numbers; these are macOS 27.2's, read off the oracle's
/// stacks. A view with none of its own has the standard distance, and a text, or a symbol, which is drawn like one,
/// asks for less above and below it, by the size of its font.
enum EdgeSpacing: Equatable {
    case standard
    /// A spacer: whatever is beside it is not set apart from it.
    case zero
    /// A text's top or bottom: the distance to another text, and to any other view.
    case text(toText: Double, toOther: Double)

    /// What two views with no preference of their own are apart.
    static let standardDistance = 8.0

    /// The sizes the Mac was asked about, with what a text of each asks below it and above it of a shape.
    private static let texts: [(size: Double, below: Double, above: Double)] = [
        (10, 6.2314, 3.6094), (11, 6.7046, 3.8203), (12, 7.1777, 4.0312), (13, 8.1509, 4.7422),
        (15, 9.0972, 5.1641), (17, 10.5435, 6.0859), (22, 13.4092, 7.6406), (26, 15.8018, 8.9844),
    ]
    /// The same for a symbol (`Image(systemName:)`), which asks for far less, and a point more below than above.
    private static let symbols: [(size: Double, below: Double, above: Double)] = [
        (10, 2, 1), (13, 2.5, 1.5), (17, 3, 2), (30, 4.5, 3.5), (40, 5.5, 4.5),
    ]

    /// A text's edge above its first line (`top`) or below its last, for a font of this size.
    static func text(size: Double, top: Bool, leading: Double) -> EdgeSpacing {
        .text(toText: top ? leading : 0, toOther: asked(texts, size, top))
    }

    /// A symbol's, as a text's with no other text to ask a distance of.
    static func symbol(size: Double, top: Bool) -> EdgeSpacing { .text(toText: 0, toOther: asked(symbols, size, top)) }

    /// What the table has for a size: its own at the sizes it was asked about, and straight lines between them, and
    /// past the ends.
    private static func asked(_ table: [(size: Double, below: Double, above: Double)], _ size: Double, _ top: Bool)
        -> Double
    {
        func value(_ row: (size: Double, below: Double, above: Double)) -> Double { top ? row.above : row.below }
        let last = table.count - 1
        let upper = table.firstIndex { $0.size >= size } ?? last
        let from = min(max(upper - 1, 0), last - 1)
        let (first, second) = (table[from], table[from + 1])
        let along = (size - first.size) / (second.size - first.size)
        return value(first) + (value(second) - value(first)) * along
    }

    /// What lies between a view whose edge is `before` and one whose edge is `after`, the larger of those its parts
    /// ask for.
    static func distance(_ before: [EdgeSpacing], _ after: [EdgeSpacing]) -> Double {
        var most = 0.0
        for first in before {
            for second in after { most = max(most, distance(first, second)) }
        }
        return most
    }

    private static func distance(_ before: EdgeSpacing, _ after: EdgeSpacing) -> Double {
        switch (before, after) {
        case (.zero, _), (_, .zero): return 0
        case (.text, .text(let toText, _)): return toText
        case (.text(_, let toOther), .standard): return toOther
        case (.standard, .text(_, let toOther)): return toOther
        case (.standard, .standard): return standardDistance
        }
    }
}

extension Edge {
    /// The edge a neighbour along an axis is on: the one after a view (`after`) or the one before it.
    static func along(_ axis: Axis, after: Bool) -> Edge {
        switch (axis, after) {
        case (.horizontal, true): return .trailing
        case (.horizontal, false): return .leading
        case (.vertical, true): return .bottom
        case (.vertical, false): return .top
        }
    }
}
