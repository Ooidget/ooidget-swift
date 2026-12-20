public import Foundation

// What a list looks like, and what a row says of itself to the list it is in.

/// The kinds of list macOS draws.
public enum ListStyleKind: Sendable { case automatic, plain, inset, sidebar, bordered }
public protocol ListStyle { var _kind: ListStyleKind { get } }
public struct DefaultListStyle: ListStyle {
    public init() {}
    public var _kind: ListStyleKind { .automatic }
}
public struct PlainListStyle: ListStyle {
    public init() {}
    public var _kind: ListStyleKind { .plain }
}
public struct InsetListStyle: ListStyle {
    public init() {}
    public var _kind: ListStyleKind { .inset }
}
public struct SidebarListStyle: ListStyle {
    public init() {}
    public var _kind: ListStyleKind { .sidebar }
}
public struct BorderedListStyle: ListStyle {
    public init() {}
    public var _kind: ListStyleKind { .bordered }
}
extension ListStyle where Self == DefaultListStyle { public static var automatic: DefaultListStyle { .init() } }
extension ListStyle where Self == PlainListStyle { public static var plain: PlainListStyle { .init() } }
extension ListStyle where Self == InsetListStyle { public static var inset: InsetListStyle { .init() } }
extension ListStyle where Self == SidebarListStyle { public static var sidebar: SidebarListStyle { .init() } }
extension ListStyle where Self == BorderedListStyle { public static var bordered: BorderedListStyle { .init() } }

/// The measures of a list, in points, as macOS 27 draws each style (tango tasks/linux/oracle, `h5_rows_*`, `h5_row_*`).
struct ListMetrics {
    /// From the list's sides to a row's selection.
    let margin: Double
    /// From the list's leading side to a row's content, and from the content to the trailing side.
    let lead, trail: Double
    /// Above the first row, and above a first header.
    var top, topOfHeader: Double
    /// The least a header takes, and what is left under the first one.
    let header, underFirstHeader: Double
    /// How far a header's words stand before the rows'.
    let headerOutdent: Double
    /// Above a section with a header, and above one without.
    let between, betweenHeaderless: Double
    let rowHeight: Double
    let radius: Double
    var hasLines: Bool
    /// How dark what is chosen is where the list has not the keys.
    var chosen = 0.137
    /// Whether the lines between rows go on to the list's side.
    let linesReachSide: Bool
    let showsFooters: Bool
    let bottom: Double
    /// How far the rows of an outline are set in, for the triangles; from a triangle's middle to the row's content; and a
    /// level's step.
    let outline, triangle, level: Double
    let border: Double

    static let rowPadding = 4.0

    static let inset = ListMetrics(
        margin: 10, lead: 16, trail: 16, top: 10, topOfHeader: 0, header: 28, underFirstHeader: 10, headerOutdent: 0,
        between: 20, betweenHeaderless: 20, rowHeight: 24, radius: 8, hasLines: true, linesReachSide: false,
        showsFooters: true, bottom: 10, outline: 9, triangle: 7, level: 13, border: 0)
    static let plain = ListMetrics(
        margin: 0, lead: 8, trail: 9, top: 0, topOfHeader: 0, header: 28, underFirstHeader: 0, headerOutdent: 0,
        between: 0, betweenHeaderless: 0, rowHeight: 24, radius: 0, hasLines: true, linesReachSide: true,
        showsFooters: true, bottom: 0, outline: 18, triangle: 18.5, level: 13, border: 0)
    static let bordered = ListMetrics(
        margin: 1, lead: 7, trail: 7, top: 1, topOfHeader: 1, header: 28, underFirstHeader: 0, headerOutdent: 0,
        between: 20, betweenHeaderless: 20, rowHeight: 24, radius: 0, hasLines: true, linesReachSide: false,
        showsFooters: true, bottom: 1, outline: 9, triangle: 7, level: 13, border: 1)
    static let sidebar = ListMetrics(
        margin: 10, lead: 16, trail: 16, top: 10, topOfHeader: 13, header: 19, underFirstHeader: 0, headerOutdent: 2,
        between: 13, betweenHeaderless: 13, rowHeight: 32, radius: 8, hasLines: false, chosen: 0.095,
        linesReachSide: false,
        showsFooters: false, bottom: 10, outline: 9, triangle: 7, level: 12, border: 0)

    /// A table's rows: as an inset list's with no lines, nearer the header where there is more than one column.
    static func table(columns: Int) -> ListMetrics {
        var metrics = inset
        metrics.hasLines = false
        if columns > 1 { metrics.top = 5 }
        return metrics
    }

    static func of(_ environment: EnvironmentValues) -> ListMetrics {
        switch environment.listStyle {
        case .plain: plain
        case .inset: inset
        case .bordered: bordered
        case .sidebar: sidebar
        case .automatic: environment.place == .sidebar ? sidebar : inset
        }
    }
}

/// What a row says to its list. Of two modifiers that say the same, the one nearer the row counts.
struct RowTraits {
    var insets: EdgeInsets?
    var background: Node?
    var topLine = Visibility.automatic
    var bottomLine = Visibility.automatic
    var topTint: Color?
    var bottomTint: Color?
    /// How deep in an outline, and the group it is the header of.
    var level = 0
    var group: DisclosureHeaderNode?
    var move: RowMove?
}

/// A row that its `ForEach` lets be dragged among those it made.
struct RowMove {
    let site: String
    let index: Int
    let action: (IndexSet, Int) -> Void
}

final class RowTraitNode: Wrapper {
    let change: (inout RowTraits) -> Void
    init(_ content: Node, _ change: @escaping (inout RowTraits) -> Void) {
        self.change = change
        super.init(content)
    }
}

extension Node {
    /// What the modifiers around this row say, from the outermost in.
    var rowTraits: RowTraits {
        var traits = RowTraits()
        var node: Node = self
        while true {
            (node as? RowTraitNode)?.change(&traits)
            if let header = node as? DisclosureHeaderNode { traits.group = header }
            guard let inner = (node as? Wrapper)?.content else { return traits }
            node = inner
        }
    }
}

extension View {
    private func row(_ change: @escaping @MainActor (inout RowTraits, Context) -> Void) -> some View {
        wrapped { node, context in
            var said = RowTraits()
            change(&said, context)
            return RowTraitNode(node) {
                if let insets = said.insets { $0.insets = insets }
                if let background = said.background { $0.background = background }
                if said.topLine != .automatic { $0.topLine = said.topLine }
                if said.bottomLine != .automatic { $0.bottomLine = said.bottomLine }
                if let tint = said.topTint { $0.topTint = tint }
                if let tint = said.bottomTint { $0.bottomTint = tint }
            }
        }
    }
    public func listStyle<S: ListStyle>(_ style: S) -> some View {
        environment(changing: { $0.listStyle = style._kind })
    }
    public func listRowInsets(_ insets: EdgeInsets?) -> some View { row { said, _ in said.insets = insets } }
    public func listRowBackground<V: View>(_ view: V?) -> some View {
        row { said, context in
            said.background = view.map { context.child("rowBackground").with { $0.place = .plain }.single($0) }
        }
    }
    public func listRowSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View {
        row { said, _ in
            if edges.contains(.top) { said.topLine = visibility }
            if edges.contains(.bottom) { said.bottomLine = visibility }
        }
    }
    public func listRowSeparatorTint(_ color: Color?, edges: VerticalEdge.Set = .all) -> some View {
        row { said, _ in
            if edges.contains(.top) { said.topTint = color }
            if edges.contains(.bottom) { said.bottomTint = color }
        }
    }
    public func alternatingRowBackgrounds(_ behavior: AlternatingRowBackgroundBehavior = .enabled) -> some View {
        environment(changing: { $0.alternatingRows = behavior == .automatic ? nil : behavior == .enabled })
    }
    /// Words at the trailing end of a list's row.
    public func badge(_ label: Text?) -> some View {
        wrapped { node, context in
            let place = context.environment.place
            guard let label, place == .list || place == .sidebar else { return node }
            var own = context.child("badge")
            own.environment.font = Font(size: 11, weight: 500)
            own.environment.foreground = AnyShapeStyle(Color.secondary)
            own.environment.lineLimit = 1
            return BadgeNode(node, own.single(label))
        }
    }
    public func badge<S: StringProtocol>(_ label: S?) -> some View { badge(label.map { Text($0) }) }
    public func badge(_ key: LocalizedStringKey?) -> some View { badge(key.map { Text($0) }) }
    @_disfavoredOverload public func badge(_ resource: LocalizedStringResource?) -> some View {
        badge(resource.map { Text($0) })
    }
    /// (none is shown for nought)
    public func badge(_ count: Int) -> some View { badge(count == 0 ? nil : Text("\(count)")) }

    /// What the Delete key does to what is chosen in a list here.
    public func onDeleteCommand(perform action: (@MainActor () -> Void)?) -> some View {
        environment(changing: { $0.deleteCommand = action })
    }
    /// A menu for what is chosen, or for the row under the pointer, and what a double click on a row does.
    public func contextMenu<I: Hashable, M: View>(
        forSelectionType type: I.Type = I.self, @ViewBuilder menu: @escaping (Set<I>) -> M,
        primaryAction: ((Set<I>) -> Void)? = nil
    ) -> some View {
        func own(_ tags: [AnyHashable]) -> Set<I> { Set<I>(tags.compactMap { $0.base as? I }) }
        var primary: (@MainActor ([AnyHashable]) -> Void)?
        if let primaryAction { primary = { tags in primaryAction(own(tags)) } }
        let made = SelectionMenu(items: { context, tags in context.items(menu(own(tags))) }, primary: primary)
        return environment(changing: { $0.selectionMenu = made })
    }
}

/// What `contextMenu(forSelectionType:)` gives the lists under it.
struct SelectionMenu {
    let items: @MainActor (Context, [AnyHashable]) -> [MenuItem]
    let primary: (@MainActor ([AnyHashable]) -> Void)?
}

public struct AlternatingRowBackgroundBehavior: Hashable, Sendable {
    let name: String
    public static let automatic = AlternatingRowBackgroundBehavior(name: "automatic")
    public static let enabled = AlternatingRowBackgroundBehavior(name: "enabled")
    public static let disabled = AlternatingRowBackgroundBehavior(name: "disabled")
}

extension VerticalEdge {
    public struct Set: OptionSet, Sendable {
        public typealias Element = VerticalEdge.Set
        public typealias ArrayLiteralElement = VerticalEdge.Set.Element
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1)
        public static let bottom = Set(rawValue: 2)
        public static let all: Set = [.top, .bottom]
    }
}

/// A row's content with its badge at the row's end.
final class BadgeNode: Wrapper {
    private let badge: Node
    init(_ content: Node, _ badge: Node) {
        self.badge = badge
        super.init(content)
    }
    override var children: [Node] { [content, badge] }
    /// From the badge to the content's end, the least between the two, and the height a badge makes a row.
    private static let end = 4.5, gap = 8.0, height = 17.0
    private func badgeSize(_ measure: TextMeasuring) -> CGSize {
        badge.size(Proposal(width: nil, height: nil), measure)
    }
    private func inner(_ width: Double?, _ measure: TextMeasuring) -> CGSize {
        let taken = Double(badgeSize(measure).width) + Self.end + Self.gap
        return content.size(Proposal(width: width.map { max(0, $0 - taken) }, height: nil), measure)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let inner = inner(width, measure)
        return CGSize(
            width: width ?? Double(inner.width + badgeSize(measure).width) + Self.end + Self.gap,
            height: max(Double(inner.height), Self.height))
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let (size, own) = (inner(Double(rect.width), canvas.measure), badgeSize(canvas.measure))
        content.place(CGRect(origin: CGPoint(x: rect.minX, y: rect.midY - size.height / 2), size: size), &canvas)
        badge.place(
            CGRect(
                origin: CGPoint(x: Double(rect.maxX - own.width) - Self.end, y: Double(rect.midY - own.height / 2)),
                size: own), &canvas)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = inner(Double(size.width), measure)
        return Double(size.height - inner.height) / 2 + content.baseline(inner, measure)
    }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = inner(Double(size.width), measure)
        return Double(size.height - inner.height) / 2 + content.lastBaseline(inner, measure)
    }
    override var hasGuides: Bool { false }
}
