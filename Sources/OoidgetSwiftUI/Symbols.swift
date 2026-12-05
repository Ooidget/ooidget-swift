/// SF Symbols may not be shipped, so names are drawn with stand-ins: simple strokes of our own on a 16-unit square. An
/// app may add its own names; a name with none is a crossed box, and is listed in the scene's `missingSymbols`.
@MainActor public enum Symbols {
    /// SVG path data on a 16 x 16 square, stroked.
    public static var paths: [String: String] = [
        "magnifyingglass": "M7 2.5a4.5 4.5 0 1 0 0 9a4.5 4.5 0 1 0 0-9M10.3 10.3L14 14",
        "xmark.circle.fill": "M8 1.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13M5.5 5.5l5 5M10.5 5.5l-5 5",
        "checkmark.circle": "M8 1.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13M5 8.2l2 2L11 6",
        "exclamationmark.triangle": "M8 2L15 14H1ZM8 6.5v3.5M8 11.8v.4",
        "line.3.horizontal.decrease.circle":
            "M8 1.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13M4.5 6h7M5.8 8.5h4.4M7 11h2",
        "eye":
            "M1.5 8C3 5 5.3 3.5 8 3.5S13 5 14.5 8C13 11 10.700 12.5 8 12.5S3 11 1.5 8ZM8 6a2 2 0 1 0 0 4a2 2 0 1 0 0-4",
        "hammer": "M9 2.5l4.5 4.5l-2 2L7 4.5ZM8.7 6.8L3 12.5L4.5 14L10.2 8.3",
        "gift": "M2.5 6h11v3h-11ZM3.5 9v5h9V9M8 6v8M8 6C5 6 4 2.5 6 2.5S8 6 8 6S8 2.5 10 2.5S11 6 8 6",
        "brain":
            "M8 3C6 1.5 3.5 3 4 5C2 5.5 2 9 4 10C3.5 12.5 6.5 14.5 8 13C9.500 14.5 12.5 12.5 12 10C14 9 14 5.5 12 5C12.5 3 10 1.5 8 3V13",
    ]
    static let missing = "M2.5 2.5h11v11h-11ZM2.5 2.5l11 11M13.5 2.5l-11 11"
}
