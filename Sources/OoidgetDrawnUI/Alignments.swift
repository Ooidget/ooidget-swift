public import Foundation

// The lines views are put on: leading, center, a text's baseline, or one of an app's own (`AlignmentID`), and what
// `alignmentGuide` says of them. The rules are macOS 27.2's: tango's oracle, the `h1_guide_*` and `h1_passed_*` cases.

/// A line of an app's own for views to be aligned on.
public protocol AlignmentID {
    /// Where it is in a view that does not say.
    static func defaultValue(in context: ViewDimensions) -> CGFloat
}

/// One line, across one axis.
struct GuideKey: Equatable, Hashable, @unchecked Sendable {
    enum Kind {
        /// So far along the view: 0 its start, 1 its end.
        case fraction(Double)
        case firstBaseline, lastBaseline
        case own(any AlignmentID.Type)
    }
    let axis: Axis
    let kind: Kind

    static func == (a: GuideKey, b: GuideKey) -> Bool {
        guard a.axis == b.axis else { return false }
        switch (a.kind, b.kind) {
        case (.fraction(let one), .fraction(let other)): return one == other
        case (.firstBaseline, .firstBaseline), (.lastBaseline, .lastBaseline): return true
        case (.own(let one), .own(let other)): return one == other
        default: return false
        }
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(axis)
        switch kind {
        case .fraction(let value):
            hasher.combine(0)
            hasher.combine(value)
        case .firstBaseline: hasher.combine(1)
        case .lastBaseline: hasher.combine(2)
        case .own(let type):
            hasher.combine(3)
            hasher.combine(ObjectIdentifier(type))
        }
    }

    var fraction: Double? { if case .fraction(let fraction) = kind { fraction } else { nil } }

    /// What a container says of the line when views in it do: nothing of the usual ones, which are its own edges and
    /// middle; the first or the last baseline; the mean of an app's own.
    func combined(_ said: [Double]) -> Double? {
        guard !said.isEmpty else { return nil }
        switch kind {
        case .fraction: return nil
        case .firstBaseline: return said.min()
        case .lastBaseline: return said.max()
        case .own: return said.reduce(0, +) / Double(said.count)
        }
    }
}

public struct HorizontalAlignment: Equatable, Sendable {
    let guideKey: GuideKey
    public var key: AlignmentKey { AlignmentKey(guide: guideKey) }
    init(key: GuideKey) { guideKey = key }
    public init(_ id: any AlignmentID.Type) { guideKey = GuideKey(axis: .horizontal, kind: .own(id)) }
    public static let leading = HorizontalAlignment(key: GuideKey(axis: .horizontal, kind: .fraction(0)))
    public static let center = HorizontalAlignment(key: GuideKey(axis: .horizontal, kind: .fraction(0.5)))
    public static let trailing = HorizontalAlignment(key: GuideKey(axis: .horizontal, kind: .fraction(1)))
    public static let listRowSeparatorLeading = HorizontalAlignment(
        key: GuideKey(axis: .horizontal, kind: .fraction(0)))
    public static let listRowSeparatorTrailing = HorizontalAlignment(
        key: GuideKey(axis: .horizontal, kind: .fraction(1)))
    public func combineExplicit<T: Sequence>(_ values: T) -> CGFloat? where T.Element == CGFloat? {
        let said = values.compactMap { $0 }
        return said.isEmpty ? nil : said.reduce(0, +) / CGFloat(said.count)
    }
}

public struct VerticalAlignment: Equatable, Sendable {
    let guideKey: GuideKey
    public var key: AlignmentKey { AlignmentKey(guide: guideKey) }
    init(key: GuideKey) { guideKey = key }
    public init(_ id: any AlignmentID.Type) { guideKey = GuideKey(axis: .vertical, kind: .own(id)) }
    public static let top = VerticalAlignment(key: GuideKey(axis: .vertical, kind: .fraction(0)))
    public static let center = VerticalAlignment(key: GuideKey(axis: .vertical, kind: .fraction(0.5)))
    public static let bottom = VerticalAlignment(key: GuideKey(axis: .vertical, kind: .fraction(1)))
    public static let firstTextBaseline = VerticalAlignment(key: GuideKey(axis: .vertical, kind: .firstBaseline))
    public static let lastTextBaseline = VerticalAlignment(key: GuideKey(axis: .vertical, kind: .lastBaseline))
}

public struct Alignment: Equatable, Sendable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {
        self.horizontal = horizontal
        self.vertical = vertical
    }
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)
    public static let centerFirstTextBaseline = Alignment(horizontal: .center, vertical: .firstTextBaseline)
    public static let centerLastTextBaseline = Alignment(horizontal: .center, vertical: .lastTextBaseline)
    public static let leadingFirstTextBaseline = Alignment(horizontal: .leading, vertical: .firstTextBaseline)
    public static let leadingLastTextBaseline = Alignment(horizontal: .leading, vertical: .lastTextBaseline)
    public static let trailingFirstTextBaseline = Alignment(horizontal: .trailing, vertical: .firstTextBaseline)
    public static let trailingLastTextBaseline = Alignment(horizontal: .trailing, vertical: .lastTextBaseline)

    /// Where in the free space a part goes: 0 at the start, 1 at the end.
    var unit: (x: Double, y: Double) { (horizontal.guideKey.fraction ?? 0.5, vertical.guideKey.fraction ?? 0.5) }
}

/// A view's size, and where its lines are at that size.
public struct ViewDimensions: Equatable, @unchecked Sendable {
    public let width, height: CGFloat
    /// The view: none for a container's bare size.
    private let node: Node?
    private let measure: (any TextMeasuring)?

    init(_ size: CGSize, of node: Node? = nil, _ measure: (any TextMeasuring)? = nil) {
        (width, height) = (size.width, size.height)
        self.node = node
        self.measure = measure
    }

    public static func == (a: ViewDimensions, b: ViewDimensions) -> Bool {
        a.width == b.width && a.height == b.height && a.node === b.node
    }

    /// The view's `guide`, from its leading edge or its top.
    public subscript(guide: HorizontalAlignment) -> CGFloat { value(guide.guideKey) }
    public subscript(guide: VerticalAlignment) -> CGFloat { value(guide.guideKey) }
    /// The same where the view, or one in it, says it with `alignmentGuide`; else nil.
    public subscript(explicit guide: HorizontalAlignment) -> CGFloat? { said(guide.guideKey) }
    public subscript(explicit guide: VerticalAlignment) -> CGFloat? { said(guide.guideKey) }

    private var size: CGSize { CGSize(width: width, height: height) }

    private func said(_ key: GuideKey) -> CGFloat? {
        guard let node, let measure else { return nil }
        // (a layout is made on the main actor, and these are asked within it)
        return MainActor.assumeIsolated {
            // (text says where its baselines are)
            if key.isBaseline, node.hasBaseline { return CGFloat(node.line(key, size, measure)) }
            return node.hasGuides ? node.said(key, size, measure).map { CGFloat($0) } : nil
        }
    }

    private func value(_ key: GuideKey) -> CGFloat {
        guard let node, let measure else { return usual(key) }
        return MainActor.assumeIsolated { CGFloat(node.line(key, size, measure)) }
    }

    /// Where the line is in a view that says nothing of it and has no text.
    func usual(_ key: GuideKey) -> CGFloat {
        switch key.kind {
        case .fraction(let fraction): CGFloat(size.along(key.axis) * fraction)
        case .firstBaseline, .lastBaseline: height
        case .own(let id): id.defaultValue(in: self)
        }
    }
}

extension GuideKey {
    var isBaseline: Bool {
        self == VerticalAlignment.firstTextBaseline.guideKey || self == VerticalAlignment.lastTextBaseline.guideKey
    }
}

extension Node {
    /// Where the node's line is at a size: as it says, or where such a line usually is.
    final func line(_ key: GuideKey, _ size: CGSize, _ measure: any TextMeasuring) -> Double {
        if let known = knownLines.first(where: { $0.size == size && $0.key == key }) { return known.at }
        let at = hasGuides ? said(key, size, measure) ?? unsaid(key, size, measure) : unsaid(key, size, measure)
        knownLines.append((key, size, at))
        return at
    }
    private func unsaid(_ key: GuideKey, _ size: CGSize, _ measure: any TextMeasuring) -> Double {
        switch key.kind {
        case .firstBaseline: firstBaseline(size, measure)
        case .lastBaseline: hasBaseline ? lastBaseline(size, measure) : Double(size.height)
        case .fraction, .own: Double(ViewDimensions(size, of: self, measure).usual(key))
        }
    }

    /// `guide`, once for each line and size: frames in frames would ask the same again and again.
    final func said(_ key: GuideKey, _ size: CGSize, _ measure: any TextMeasuring) -> Double? {
        if let known = knownGuides.first(where: { $0.size == size && $0.key == key }) { return known.at }
        let at = guide(key, size, measure)
        knownGuides.append((key, size, at))
        return at
    }

    /// What `parts`, put in `frames`, say of a line, as one.
    static func combined(
        _ key: GuideKey, _ parts: [Node], in frames: [CGRect], _ measure: any TextMeasuring
    ) -> Double? {
        // (asked of every guide there is: those that stay within a container need no looking for)
        if key.fraction != nil { return nil }
        let said = zip(parts, frames).compactMap { part, frame -> Double? in
            let own =
                key.isBaseline && part.hasBaseline
                ? part.line(key, frame.size, measure) : part.hasGuides ? part.said(key, frame.size, measure) : nil
            return own.map { $0 + Double(key.axis == .horizontal ? frame.minX : frame.minY) }
        }
        return key.combined(said)
    }

    /// Whether the line is where the parts' sizes alone put it.
    static func isPlain(_ key: GuideKey, _ parts: [Node]) -> Bool {
        key.fraction != nil && !parts.contains { $0.hasGuides }
    }

    /// Parts of these sizes put on one line: how far each is from the start of what they take together, and how much
    /// that is.
    static func aligned(
        _ parts: [Node], _ sizes: [CGSize], on key: GuideKey, _ measure: any TextMeasuring
    ) -> (shifts: [Double], length: Double) {
        let lengths = sizes.map { $0.along(key.axis) }
        guard lengths.allSatisfy(\.isFinite) else {
            return ([Double](repeating: 0, count: parts.count), lengths.max() ?? 0)
        }
        let lines = zip(parts, sizes).map { $0.line(key, $1, measure) }
        let line = lines.max() ?? 0
        let after = zip(lengths, lines).map { $0 - $1 }.max() ?? 0
        return (lines.map { line - $0 }, line + after)
    }

    /// How far each is from the start of `room`, which may be more than they take: together they are then where the
    /// line is in it, at its start, middle or end.
    static func aligned(
        _ parts: [Node], _ sizes: [CGSize], on key: GuideKey, in room: Double, _ measure: any TextMeasuring
    ) -> [Double] {
        let (shifts, length) = aligned(parts, sizes, on: key, measure)
        let spare = room.isFinite && length.isFinite ? (room - length) * (key.fraction ?? 0) : 0
        return shifts.map { $0 + spare }
    }
}

/// `alignmentGuide`: where one line of the content is.
final class GuideNode: Wrapper {
    private let key: GuideKey
    private let compute: (ViewDimensions) -> CGFloat
    init(_ content: Node, _ key: GuideKey, _ compute: @escaping (ViewDimensions) -> CGFloat) {
        self.key = key
        self.compute = compute
        super.init(content)
    }

    private func own(_ size: CGSize, _ measure: any TextMeasuring) -> Double {
        Double(compute(ViewDimensions(size, of: content, measure)))
    }
    override var hasGuides: Bool { true }
    override func guide(_ asked: GuideKey, _ size: CGSize, _ measure: any TextMeasuring) -> Double? {
        if asked == key { return own(size, measure) }
        return content.hasGuides ? content.said(asked, size, measure) : nil
    }
    private var isFirst: Bool { key == VerticalAlignment.firstTextBaseline.guideKey }
    private var isLast: Bool { key == VerticalAlignment.lastTextBaseline.guideKey }
    override var hasBaseline: Bool { isFirst || isLast || content.hasBaseline }
    override func baseline(_ size: CGSize, _ measure: any TextMeasuring) -> Double {
        isFirst ? own(size, measure) : content.firstBaseline(size, measure)
    }
    override func lastBaseline(_ size: CGSize, _ measure: any TextMeasuring) -> Double {
        isLast ? own(size, measure) : content.line(VerticalAlignment.lastTextBaseline.guideKey, size, measure)
    }
}

extension View {
    /// Puts the view's `guide` where `computeValue` says, from its leading edge.
    public func alignmentGuide(
        _ guide: HorizontalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat
    ) -> some View {
        wrapped { node, _ in GuideNode(node, guide.guideKey, computeValue) }
    }
    /// Puts the view's `guide` where `computeValue` says, from its top.
    public func alignmentGuide(
        _ guide: VerticalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat
    ) -> some View {
        wrapped { node, _ in GuideNode(node, guide.guideKey, computeValue) }
    }
}
