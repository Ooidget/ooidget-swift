// (`toolbar` takes toolbar content or plain views, as Apple's does: two, told apart by what the closure builds)
// swift-format-ignore-file: AmbiguousTrailingClosureOverload

public import Foundation
import OoidgetAppKit

// The window's toolbar: what it is said with (`ToolbarItem` and its kin) and how macOS 27 lays it out in the title bar.

/// Where in a toolbar an item goes.
public struct ToolbarItemPlacement: Sendable {
    enum Section { case leading, principal, trailing, hidden }
    let section: Section

    public static let automatic = ToolbarItemPlacement(section: .trailing)
    public static let principal = ToolbarItemPlacement(section: .principal)
    public static let status = ToolbarItemPlacement(section: .principal)
    public static let navigation = ToolbarItemPlacement(section: .leading)
    public static let primaryAction = ToolbarItemPlacement(section: .trailing)
    public static let secondaryAction = ToolbarItemPlacement(section: .trailing)
    public static let confirmationAction = ToolbarItemPlacement(section: .trailing)
    public static let cancellationAction = ToolbarItemPlacement(section: .trailing)
    public static let destructiveAction = ToolbarItemPlacement(section: .trailing)
    /// The Touch Bar's, which there is none of here: not drawn.
    public static let keyboard = ToolbarItemPlacement(section: .hidden)
    /// There is no accessory bar under the toolbar: its items are drawn with the trailing ones.
    public static func accessoryBar<ID: Hashable>(id: ID) -> ToolbarItemPlacement { .automatic }
}

/// What a toolbar is made of.
@MainActor @preconcurrency public protocol ToolbarContent {
    associatedtype Body: ToolbarContent
    @ViewBuilder var body: Body { get }
}

extension Never: ToolbarContent {}

/// An item or a gap, as the toolbar lays it out.
struct ToolbarEntry {
    enum Kind {
        case item(Node)
        case spacer(SpacerSizing)
    }
    let kind: Kind
    let placement: ToolbarItemPlacement
    /// Said by a view of the sidebar's: those are laid by the sidebar.
    let ofSidebar: Bool
}

/// Toolbar content this module makes entries of itself, rather than through a body.
protocol ToolbarPrimitive: ToolbarContent where Body == Never {
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry]
}

extension ToolbarPrimitive {
    public var body: Never { fatalError("\(Self.self) is drawn by the adapter and has no body") }
}

extension Context {
    func toolbarEntries<C: ToolbarContent>(_ content: C, ofSidebar: Bool) -> [ToolbarEntry] {
        if let primitive = content as? any ToolbarPrimitive { return primitive.entries(self, ofSidebar: ofSidebar) }
        let own = child("\(C.self)")
        link(content, own)
        return own.child("body").toolbarEntries(content.body, ofSidebar: ofSidebar)
    }
}

/// One item of a toolbar.
public struct ToolbarItem<ID, Content: View>: ToolbarContent, ToolbarPrimitive {
    let placement: ToolbarItemPlacement
    let content: Content
    nonisolated(unsafe) let identity: ID

    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        let nodes = context.resolve(content)
        guard let first = nodes.first else { return [] }
        let node =
            nodes.count == 1 ? first : StackNode(axis: .horizontal, spacing: 8, alignment: .center, children: nodes)
        return [ToolbarEntry(kind: .item(node), placement: placement, ofSidebar: ofSidebar)]
    }
}

extension ToolbarItem where ID == () {
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
        identity = ()
    }
}

extension ToolbarItem where ID == String {
    public init(id: String, placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
        identity = id
    }
    /// Toolbars are not customized here, so what shows by default is all there is to show.
    public init(
        id: String, placement: ToolbarItemPlacement = .automatic, showsByDefault: Bool,
        @ViewBuilder content: () -> Content
    ) {
        self.init(id: id, placement: showsByDefault ? placement : .keyboard, content: content)
    }
}

extension ToolbarItem: Identifiable where ID: Hashable {
    nonisolated public var id: ID { identity }
}
extension ToolbarItem: CustomizableToolbarContent where ID == String {}

/// Several items that share a placement.
public struct ToolbarItemGroup<Content: View>: ToolbarContent, ToolbarPrimitive {
    let placement: ToolbarItemPlacement
    let content: Content
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        context.resolve(content).map {
            ToolbarEntry(kind: .item($0), placement: placement, ofSidebar: ofSidebar)
        }
    }
}

public struct SpacerSizing: Sendable {
    let stretches: Bool
    public static let fixed = SpacerSizing(stretches: false)
    public static let flexible = SpacerSizing(stretches: true)
}

/// A break between toolbar items: a fixed one parts their glass, a flexible one also takes the room left.
public struct ToolbarSpacer: ToolbarContent, CustomizableToolbarContent, ToolbarPrimitive {
    let sizing: SpacerSizing
    let placement: ToolbarItemPlacement
    public init(_ sizing: SpacerSizing = .flexible, placement: ToolbarItemPlacement = .automatic) {
        self.sizing = sizing
        self.placement = placement
    }
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        [ToolbarEntry(kind: .spacer(sizing), placement: placement, ofSidebar: ofSidebar)]
    }
}

/// A control that has glass of its own outside the principal items: what a `Picker` or a `Menu` comes to in a toolbar,
/// however it is drawn.
final class OwnCapsuleNode: Wrapper {}

@resultBuilder @MainActor public struct ToolbarContentBuilder {
    public static func buildExpression<Content: ToolbarContent>(_ content: Content) -> Content { content }
    public static func buildExpression<Content: CustomizableToolbarContent>(_ content: Content) -> Content { content }
    public static func buildBlock<Content: ToolbarContent>(_ content: Content) -> some ToolbarContent { content }
    public static func buildBlock<Content: CustomizableToolbarContent>(_ content: Content)
        -> some CustomizableToolbarContent
    {
        content
    }
    public static func buildIf<Content: ToolbarContent>(_ content: Content?) -> Content? { content }
    public static func buildIf<Content: CustomizableToolbarContent>(_ content: Content?) -> Content? { content }
    public static func buildEither<First: ToolbarContent, Second: ToolbarContent>(first: First)
        -> _ConditionalContent<First, Second>
    { _ConditionalContent(branch: .first(first)) }
    public static func buildEither<First: ToolbarContent, Second: ToolbarContent>(second: Second)
        -> _ConditionalContent<First, Second>
    { _ConditionalContent(branch: .second(second)) }
    public static func buildEither<First: CustomizableToolbarContent, Second: CustomizableToolbarContent>(
        first: First
    ) -> _ConditionalContent<First, Second> {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<First: CustomizableToolbarContent, Second: CustomizableToolbarContent>(
        second: Second
    ) -> _ConditionalContent<First, Second> {
        _ConditionalContent(branch: .second(second))
    }
    @_disfavoredOverload public static func buildBlock<each Content: ToolbarContent>(
        _ content: repeat each Content
    ) -> some ToolbarContent {
        var parts: [any ToolbarContent] = []
        for part in repeat each content { parts.append(part) }
        return TupleToolbarContent(parts: parts)
    }
    @_disfavoredOverload public static func buildBlock<each Content: CustomizableToolbarContent>(
        _ content: repeat each Content
    ) -> some CustomizableToolbarContent {
        var parts: [any ToolbarContent] = []
        for part in repeat each content { parts.append(part) }
        return TupleCustomizableToolbarContent(parts: parts)
    }
    public static func buildLimitedAvailability(_ content: any ToolbarContent) -> some ToolbarContent {
        TupleToolbarContent(parts: [content])
    }
    public static func buildLimitedAvailability(_ content: any CustomizableToolbarContent)
        -> some CustomizableToolbarContent
    {
        TupleCustomizableToolbarContent(parts: [content])
    }
}

extension Optional: ToolbarContent where Wrapped: ToolbarContent {
    public typealias Body = Never
    public var body: Never { fatalError("Optional toolbar content is drawn by the adapter") }
}
extension ForEach: ToolbarContent where Content: ToolbarContent {
    public typealias Body = Never
    public var body: Never { fatalError("ForEach toolbar content is drawn by the adapter") }
}
extension Optional: CustomizableToolbarContent where Wrapped: CustomizableToolbarContent {}
extension Optional: ToolbarPrimitive where Wrapped: ToolbarContent {
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        self.map { context.child("some").toolbarEntries($0, ofSidebar: ofSidebar) } ?? []
    }
}
extension _ConditionalContent: ToolbarContent where First: ToolbarContent, Second: ToolbarContent {
    public typealias Body = Never
    public var body: Never { fatalError("Conditional toolbar content is drawn by the adapter") }
}
extension _ConditionalContent: CustomizableToolbarContent
where First: CustomizableToolbarContent, Second: CustomizableToolbarContent {}
extension _ConditionalContent: ToolbarPrimitive where First: ToolbarContent, Second: ToolbarContent {
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        switch branch {
        case .first(let content): context.child("first").toolbarEntries(content, ofSidebar: ofSidebar)
        case .second(let content): context.child("second").toolbarEntries(content, ofSidebar: ofSidebar)
        }
    }
}
extension Never: CustomizableToolbarContent {}

public struct TupleToolbarContent: ToolbarContent, ToolbarPrimitive {
    let parts: [any ToolbarContent]
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        var entries: [ToolbarEntry] = []
        for (index, part) in parts.enumerated() {
            entries += context.child("\(index)").toolbarEntries(part, ofSidebar: ofSidebar)
        }
        return entries
    }
}

public struct OptionalToolbarContent<Content: ToolbarContent>: ToolbarContent, ToolbarPrimitive {
    let content: Content?
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        content.map { context.child("some").toolbarEntries($0, ofSidebar: ofSidebar) } ?? []
    }
}

public struct ConditionalToolbarContent<First: ToolbarContent, Second: ToolbarContent>: ToolbarContent,
    ToolbarPrimitive
{
    enum Branch {
        case first(First)
        case second(Second)
    }
    let branch: Branch
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        switch branch {
        case .first(let content): context.child("first").toolbarEntries(content, ofSidebar: ofSidebar)
        case .second(let content): context.child("second").toolbarEntries(content, ofSidebar: ofSidebar)
        }
    }
}

extension View {
    public func toolbar<Content: ToolbarContent>(@ToolbarContentBuilder content: () -> Content) -> some View {
        let items = content()
        return toolbarAttached { $0.toolbarEntries(items, ofSidebar: $1) }
    }
    /// Plain views as items, each placed automatically.
    @_disfavoredOverload public func toolbar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let group = ToolbarItemGroup(content: content)
        return toolbarAttached { group.entries($0, ofSidebar: $1) }
    }
    private func toolbarAttached(_ entries: @escaping @MainActor (Context, Bool) -> [ToolbarEntry]) -> some View {
        attached("toolbar") { context in
            let ofSidebar = context.environment.inSidebarColumn
            var inner = context.child("items")
            inner.environment.place = .toolbar
            inner.environment.inForm = false
            inner.environment.iconOnlyLabels = true
            context.pass.toolbar += entries(inner, ofSidebar)
        }
    }
    public func toolbar(removing item: ToolbarDefaultItemKind?) -> some View {
        attached("toolbarRemoving") { context in
            if let item { context.pass.removedToolbarItems.insert(item.kind) }
        }
    }
}

public struct ToolbarDefaultItemKind: Sendable {
    enum Kind { case title, sidebarToggle, search }
    let kind: Kind
    public static let title = ToolbarDefaultItemKind(kind: .title)
    public static let sidebarToggle = ToolbarDefaultItemKind(kind: .sidebarToggle)
    public static let search = ToolbarDefaultItemKind(kind: .search)
}

/// The title bar of a split view as macOS 27 lays it. The sidebar's items (those its views say) and its toggle lie over
/// the sidebar and trail towards its edge; with the sidebar hidden the toggle follows the window's controls. The
/// detail's navigation items begin past the edge, the title after them; the principal items are centred over the detail;
/// the rest are at the trailing edge. Items next to one another share one glass capsule. In a window too narrow for them
/// they draw over one another: there is no overflow menu.
///
/// A sidebar's `.navigation` items lie over the sidebar too, before its others and in one capsule with them. That is
/// unmeasured: no picture or dump has such an item (tango declares none).
///
/// The measures, in points, are those of tango's `tasks/mac/windows`: "R12" is `r12/toolbar.json` (the editor's and
/// Extensions' toolbars read from AppKit, in a window never shown, which has the sidebar's items in the wrong place and
/// no toggle); the pictures are of the app's own windows.
@MainActor struct ToolbarBar {
    static let height = 52.0
    /// A capsule's height, and its top (R12).
    private static let capsule = 36.0
    private static let top = 8.0
    /// Between two capsules, from the sidebar's last to its edge, from the edge to the detail's first and from the last
    /// to the window's side (R12; the sidebar's edge: `editor.jpg`, `extensions.jpg`).
    private static let margin = 8.0
    /// Past the items of a capsule that holds more than one (R12: the Inspector and Viewer pair, 76.5 wide, which is
    /// two of 36 and twice this).
    private static let inset = 2.25
    /// Where the first item begins, past the window's controls, with no sidebar under them (`agents-mode.jpg`).
    private static let leading = 95.5
    /// The least x of the sidebar's items while it is shown. Inferred: no picture has a sidebar too narrow for its items.
    /// In R12, whose sidebar items are not trailed, they begin here, past two fixed spaces of 8 at x 92 and 100.
    private static let sidebarLeading = 108.0
    /// The title's text past the item before it, or past where the detail's first item would be (R12, the title's stack
    /// view, which the text fills; its label's frame is 2 wider each side: 356 after + ends at 344, and 290 beside
    /// Extensions' sidebar of 270).
    private static let titleInset = 12.0
    /// The principal items are centred on the detail less this much at its leading side, so 3 past the detail's
    /// middle. A constant, not a rule: centred between their neighbours or in the window they would be far off. It
    /// holds within 1 point in R12's editor (872.75) and in `agents-mode.jpg` (722.5, no sidebar).
    private static let principalInset = 6.0

    let entries: [ToolbarEntry]
    let toggle: Node?
    let title: String?
    let frame: CGRect
    /// The sidebar's width; nil when it is not shown.
    let sidebar: Double?

    private typealias Capsule = [(node: Node, size: CGSize)]

    private func capsules(_ entries: [ToolbarEntry], merging: Bool, _ measure: TextMeasuring) -> [Capsule] {
        var made: [Capsule] = [[]]
        for entry in entries {
            switch entry.kind {
            case .spacer(let sizing):
                // (in the principal items macOS 27 keeps one capsule across a fixed spacer)
                if sizing.stretches || !merging { made.append([]) }
            case .item(let node):
                let size = node.size(Proposal(width: nil, height: nil), measure)
                if size.width <= 0 { continue }
                // (outside the principal items, a picker or a menu has glass of its own)
                let alone = !merging && node.find(OwnCapsuleNode.self) != nil
                if alone { made.append([]) }
                made[made.count - 1].append((node, size))
                if alone { made.append([]) }
            }
        }
        return made.filter { !$0.isEmpty }
    }

    private func slot(_ size: CGSize) -> Double { max(Self.capsule, Double(size.width)) }

    private func width(_ items: Capsule) -> Double {
        items.reduce(items.count > 1 ? 2 * Self.inset : 0) { $0 + slot($1.size) }
    }

    private func width(_ capsules: [Capsule]) -> Double {
        capsules.reduce(0) { $0 + width($1) } + Self.margin * Double(max(capsules.count - 1, 0))
    }

    /// The capsules from `x` on; returns where the last one ends.
    @discardableResult
    private func draw(_ capsules: [Capsule], at x: Double, _ canvas: inout PaintCanvas) -> Double {
        var left = x
        for items in capsules {
            let box = CGRect(x: left, y: Double(frame.minY) + Self.top, width: width(items), height: Self.capsule)
            let outline = Outline(box, radius: Self.capsule / 2)
            canvas.outside(outline) { $0.shadow(box, radius: outline.radius, alpha: 0.1, blur: 8, y: 1) }
            canvas.backdrop(outline, .glass(.regular, dark: canvas.appearance._isDark, size: box.size))
            var at = left + (items.count > 1 ? Self.inset : 0)
            for (node, size) in items {
                let room = slot(size)
                node.place(
                    CGRect(
                        x: at + (room - Double(size.width)) / 2, y: Double(box.midY - size.height / 2),
                        width: Double(size.width), height: Double(size.height)), &canvas)
                at += room
            }
            left = Double(box.maxX) + Self.margin
        }
        return capsules.isEmpty ? x : left - Self.margin
    }

    private func drawTitle(_ title: String, at x: Double, _ canvas: inout PaintCanvas) -> Double {
        let font = Font(size: 15, weight: 700)
        let box = CGRect(
            x: x, y: Double(frame.minY) + (Self.height - font.line.height) / 2, width: canvas.width(title, font),
            height: font.line.height)
        canvas.text(title, x: x, top: Double(box.minY), font: font, canvas.rgba(.primary))
        canvas.texts.append(title)
        canvas.element("title", title, box)
        return Double(box.maxX)
    }

    /// The sidebar's items and its toggle: trailing towards the sidebar's edge, as far as there is room past the
    /// window's controls; with no sidebar, the toggle alone beside them. Returns where they end, nil with none.
    private func drawSidebarItems(_ canvas: inout PaintCanvas) -> Double? {
        // (its navigation items lead the others, wherever in the column they were said)
        let own = entries.filter(isSidebars)
        let ordered =
            own.filter { $0.placement.section == .leading } + own.filter { $0.placement.section != .leading }
        var shown = capsules(ordered, merging: false, canvas.measure)
        if let toggle { shown.append([(toggle, toggle.size(Proposal(width: nil, height: nil), canvas.measure))]) }
        guard !shown.isEmpty else { return nil }
        let first = Double(frame.minX) + (sidebar == nil ? Self.leading : Self.sidebarLeading)
        let trailed = sidebar.map { Double(frame.minX) + $0 - Self.margin - width(shown) }
        return draw(shown, at: max(first, trailed ?? first), &canvas)
    }

    private func isSidebars(_ entry: ToolbarEntry) -> Bool {
        entry.ofSidebar && (entry.placement.section == .leading || entry.placement.section == .trailing)
    }

    /// The navigation items and the title, past the sidebar's edge. Returns where the next item may begin.
    private func drawLeading(after end: Double?, _ canvas: inout PaintCanvas) -> Double {
        var next =
            sidebar.map { max(Double(frame.minX) + $0, end ?? 0) + Self.margin }
            ?? end.map { $0 + Self.margin } ?? Double(frame.minX) + Self.leading
        // (what the title follows: the last item, or with none past the sidebar's edge the place of one)
        var before = sidebar == nil ? end ?? next : next
        let navigation = capsules(
            entries.filter { !isSidebars($0) && $0.placement.section == .leading }, merging: false, canvas.measure)
        if !navigation.isEmpty {
            before = draw(navigation, at: next, &canvas)
            next = before + Self.margin
        }
        if let title { next = drawTitle(title, at: before + Self.titleInset, &canvas) + Self.margin }
        return next
    }

    func draw(_ canvas: inout PaintCanvas) {
        // (the title bar's material, behind the whole window: the Mac's band runs its full width, the sidebar's and
        // the detail pane's alike - a window whose sidebar shows through the band at its top is no Mac's)
        let over = Double(frame.minX) + (sidebar ?? 0)
        let bar = CGRect(x: frame.minX, y: frame.minY, width: Double(frame.width), height: frame.height)
        canvas.fill(bar, canvas.pick((0xffffff, 1), (0x2a2c2e, 1)))
        canvas.fill(
            CGRect(x: frame.minX, y: frame.maxY - 1, width: Double(frame.width), height: 1), canvas.rgba(.separator))
        var next = drawLeading(after: drawSidebarItems(&canvas), &canvas)

        let own = entries.filter { !isSidebars($0) }
        let principal = capsules(
            own.filter { $0.placement.section == .principal }, merging: true, canvas.measure)
        let rest = own.filter { $0.placement.section == .trailing }
        // (a flexible spacer among the trailing items says which go to the edge; without one they all do)
        let cut = rest.firstIndex { if case .spacer(let sizing) = $0.kind { sizing.stretches } else { false } }
        let before = capsules(cut.map { Array(rest[..<$0]) } ?? [], merging: false, canvas.measure)
        if !before.isEmpty { next = draw(before, at: next, &canvas) + Self.margin }

        let atEdge = capsules(cut.map { Array(rest[($0 + 1)...]) } ?? rest, merging: false, canvas.measure)
        var limit = Double(frame.maxX) - Self.margin
        if !atEdge.isEmpty {
            let start = limit - width(atEdge)
            draw(atEdge, at: start, &canvas)
            limit = start - Self.margin
        }
        if !principal.isEmpty {
            let detail = Double(frame.minX) + (sidebar ?? 0) + Self.principalInset
            let centred = (detail + Double(frame.maxX) - width(principal)) / 2
            // (kept clear of what is on either side, as far as there is room)
            draw(principal, at: max(next, min(centred, limit - width(principal))), &canvas)
        }
    }
}
