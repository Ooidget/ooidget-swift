public import Foundation

/// A run of a form's or a list's rows under a header and over a footer.
final class SectionNode: Node {
    let header: Node?
    let rows: [Node]
    let footer: Node?
    /// Whether it opens and closes: closed, its header is still there to open it.
    var isExpandable = false
    /// The `scrollTo`s that ask for this section.
    var scrollRequests: [Int] = []
    init(header: Node?, rows: [Node], footer: Node?) {
        self.header = header
        self.rows = rows
        self.footer = footer
    }
    override var children: [Node] { [header].compactMap { $0 } + rows + [footer].compactMap { $0 } }

    /// A container's content as sections: loose rows between two sections make one of their own.
    static func split(_ nodes: [Node]) -> [SectionNode] {
        var sections: [SectionNode] = []
        var loose: [Node] = []
        func flush() {
            if !loose.isEmpty { sections.append(SectionNode(header: nil, rows: loose, footer: nil)) }
            loose = []
        }
        for node in nodes {
            if let section = node as? SectionNode {
                flush()
                // (a section nothing came of shows nothing, header and all)
                if !section.rows.isEmpty || section.isExpandable { sections.append(section) }
            } else {
                loose.append(node)
            }
        }
        flush()
        return sections
    }
}

@MainActor public struct Section<Parent, Content, Footer> {
    let header: Parent
    let content: Content
    let footer: Footer
    var isExpandable = false
    var expansion: Binding<Bool>?
    init(header: Parent, content: Content, footer: Footer, expansion: Binding<Bool>? = nil) {
        self.header = header
        self.content = content
        self.footer = footer
        self.expansion = expansion
    }
}
extension Section {
    public init(
        @ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent, @ViewBuilder footer: () -> Footer
    ) {
        self.init(header: header(), content: content(), footer: footer())
    }
}
extension Section: View where Parent: View, Content: View, Footer: View {
    public var body: Never { fatalError("Section is drawn by the adapter and has no body") }
}
extension Section: Primitive where Parent: View, Content: View, Footer: View {
    func nodes(_ context: Context) -> [Node] {
        if context.environment.collectsItems { return menuNodes(context) }
        let place = context.environment.place
        var head = context.child("header")
        // (a form's header is lighter than `.headline` on a Mac)
        // (in a form of columns the header and the footer are rows like any other)
        let inColumns = context.environment.formColumns
        if !inColumns { head.environment.font = Font(size: place == .form ? 13 : 11, weight: 600) }
        if place != .form, !inColumns { head.environment.foreground = AnyShapeStyle(Color.secondary) }
        head.environment.place = .plain
        head.environment.stackAxis = nil
        var foot = context.child("footer")
        // (a list's footer is set as its header is)
        if !inColumns { foot.environment.font = place == .form ? .subheadline : Font(size: 11, weight: 600) }
        if !inColumns { foot.environment.foreground = AnyShapeStyle(Color.secondary) }
        foot.environment.place = .plain
        let headers: [Node]
        if let expansion {
            headers = head.resolve(_DisclosureHeader(header: header, isExpanded: expansion))
        } else {
            headers = head.resolve(header)
        }
        let footers = foot.resolve(footer)
        let rows = expansion?.wrappedValue == false ? [] : context.child("rows").resolve(content)
        let section = SectionNode(header: headers.first, rows: rows, footer: footers.first)
        section.isExpandable = isExpandable || expansion != nil
        return [section]
    }

    /// A section among a menu's contents: set apart, under its header.
    private func menuNodes(_ context: Context) -> [Node] {
        let words = context.child("header").with { $0.collectsItems = false }.resolve(header).map(\.words)
            .joined(separator: " ")
        let head = words.isEmpty ? [] : [ItemNode(MenuItem(title: words, isHeader: true))]
        return [ItemNode(MenuItem())] + head + context.child("rows").resolve(content) + [ItemNode(MenuItem())]
    }
}

extension Section where Parent == EmptyView {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(header: EmptyView(), content: content(), footer: footer())
    }
}
extension Section where Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {
        self.init(header: header(), content: content(), footer: EmptyView())
    }
    public init(isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {
        self.init(header: header(), content: content(), footer: EmptyView(), expansion: isExpanded)
        isExpandable = true
    }
}
extension Section where Parent == EmptyView, Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content) {
        self.init(header: EmptyView(), content: content(), footer: EmptyView())
    }
}
extension Section where Parent == Text, Footer == EmptyView {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(header: Text(titleKey), content: content(), footer: EmptyView())
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init(header: Text(titleResource), content: content(), footer: EmptyView())
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(header: Text(title), content: content(), footer: EmptyView())
    }
    public init(_ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(header: Text(titleKey), content: content(), footer: EmptyView(), expansion: isExpanded)
        isExpandable = true
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(header: Text(titleResource), content: content(), footer: EmptyView(), expansion: isExpanded)
        isExpandable = true
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(header: Text(title), content: content(), footer: EmptyView(), expansion: isExpanded)
        isExpandable = true
    }
}
extension Section where Parent: View, Content: View, Footer == EmptyView {
    public init(header: Parent, @ViewBuilder content: () -> Content) {
        self.init(header: header, content: content(), footer: EmptyView())
    }
    public init(@ViewBuilder header: () -> Parent, @ViewBuilder content: () -> Content) {
        self.init(header: header(), content: content(), footer: EmptyView())
    }
}
extension Section where Parent == EmptyView, Content: View, Footer: View {
    public init(footer: Footer, @ViewBuilder content: () -> Content) {
        self.init(header: EmptyView(), content: content(), footer: footer)
    }
    public init(@ViewBuilder footer: () -> Footer, @ViewBuilder content: () -> Content) {
        self.init(header: EmptyView(), content: content(), footer: footer())
    }
}
extension Section where Parent: View, Content: View, Footer: View {
    public init(header: Parent, footer: Footer, @ViewBuilder content: () -> Content) {
        self.init(header: header, content: content(), footer: footer)
    }
    public init(
        @ViewBuilder header: () -> Parent, @ViewBuilder footer: () -> Footer, @ViewBuilder content: () -> Content
    ) {
        self.init(header: header(), content: content(), footer: footer())
    }
}

extension Section: TableRowContent
where Parent: TableRowContent, Content: TableRowContent, Footer: TableRowContent {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableRowBody = Never
    public init<V, H>(@TableRowBuilder<V> content: () -> Content, @ContentBuilder header: () -> H)
    where
        Parent == TableHeaderRowContent<V, H>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue,
        H: View
    {
        self.init(header: TableHeaderRowContent(header: header), content: content(), footer: EmptyTableRowContent<V>())
    }
    public init<V>(_ titleKey: LocalizedStringKey, @TableRowBuilder<V> content: () -> Content)
    where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(
            header: TableHeaderRowContent(header: { Text(titleKey) }), content: content(),
            footer: EmptyTableRowContent<V>())
    }
    @_disfavoredOverload public init<V>(
        _ titleResource: LocalizedStringResource, @TableRowBuilder<V> content: () -> Content
    )
    where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(
            header: TableHeaderRowContent(header: { Text(titleResource) }), content: content(),
            footer: EmptyTableRowContent<V>())
    }
    @_disfavoredOverload public init<V, S>(_ title: S, @TableRowBuilder<V> content: () -> Content)
    where
        Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue,
        S: StringProtocol
    {
        self.init(
            header: TableHeaderRowContent(header: { Text(title) }), content: content(),
            footer: EmptyTableRowContent<V>())
    }
    @_disfavoredOverload public init<V>(@TableRowBuilder<V> content: () -> Content)
    where Parent == EmptyTableRowContent<V>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(header: EmptyTableRowContent<V>(), content: content(), footer: EmptyTableRowContent<V>())
    }
    public var _rowValue: Content.TableRowValue? { _allRowValues.first }
    public var _allRowValues: [Content.TableRowValue] {
        let head = header._allRowValues.compactMap { $0 as? Content.TableRowValue }
        let foot = footer._allRowValues.compactMap { $0 as? Content.TableRowValue }
        return head + content._allRowValues + foot
    }
}

extension Section where Parent: TableRowContent, Content: TableRowContent {
    public init<V, H>(
        isExpanded: Binding<Bool>, @TableRowBuilder<V> content: () -> Content, @ContentBuilder header: () -> H
    )
    where
        Parent == TableHeaderRowContent<V, H>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue,
        H: View
    {
        self.init(
            header: TableHeaderRowContent(header: header), content: content(),
            footer: EmptyTableRowContent<V>(), expansion: isExpanded)
        isExpandable = true
    }
    public init<V>(
        _ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @TableRowBuilder<V> content: () -> Content
    ) where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(
            header: TableHeaderRowContent(header: { Text(titleKey) }), content: content(),
            footer: EmptyTableRowContent<V>(), expansion: isExpanded)
        isExpandable = true
    }
    @_disfavoredOverload public init<V>(
        _ titleResource: LocalizedStringResource, isExpanded: Binding<Bool>,
        @TableRowBuilder<V> content: () -> Content
    ) where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(
            header: TableHeaderRowContent(header: { Text(titleResource) }), content: content(),
            footer: EmptyTableRowContent<V>(), expansion: isExpanded)
        isExpandable = true
    }
    @_disfavoredOverload public init<V, S>(
        _ title: S, isExpanded: Binding<Bool>, @TableRowBuilder<V> content: () -> Content
    )
    where
        Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue,
        S: StringProtocol
    {
        self.init(
            header: TableHeaderRowContent(header: { Text(title) }), content: content(),
            footer: EmptyTableRowContent<V>(), expansion: isExpanded)
        isExpandable = true
    }
}

@MainActor public protocol FormStyle {
    associatedtype Body: View = EmptyView
    typealias Configuration = FormStyleConfiguration
    var _grouped: Bool { get }
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}
extension FormStyle where Body == EmptyView {
    public func makeBody(configuration: Configuration) -> EmptyView { EmptyView() }
}
public struct GroupedFormStyle: FormStyle {
    public init() {}
    public var _grouped: Bool { true }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct ColumnsFormStyle: FormStyle {
    public init() {}
    public var _grouped: Bool { false }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
/// On a Mac, columns.
public struct AutomaticFormStyle: FormStyle {
    public init() {}
    public var _grouped: Bool { false }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension FormStyle where Self == ColumnsFormStyle { public static var columns: ColumnsFormStyle { .init() } }
extension FormStyle where Self == AutomaticFormStyle { public static var automatic: AutomaticFormStyle { .init() } }
extension FormStyle where Self == GroupedFormStyle {
    public static var grouped: GroupedFormStyle { .init() }
}

/// A form: grouped, its sections' rows in rounded boxes, scrolled; else in two columns, the titles and the controls.
public struct Form<Content: View>: Primitive {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public init(_ configuration: FormStyleConfiguration) where Content == FormStyleConfiguration.Content {
        content = configuration.content
    }
    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("form")
        guard context.environment.groupedForms else {
            inner.environment.formColumns = true
            inner.environment.stackAxis = .vertical
            return [FormColumnsNode(SectionNode.split(inner.resolve(content)).flatMap(\.children))]
        }
        inner.environment.place = .form
        inner.environment.inForm = true
        inner.environment.stackAxis = .vertical
        inner.environment.scrolling = ScrollBehavior()
        let container = ContainerSize(Proposal(width: nil, height: nil))
        inner.environment.container = container
        let sections = SectionNode.split(inner.resolve(content))
        return [
            ScrollNode(
                id: context.path, axis: .vertical, context: context, container: container, GroupedNode(sections))
        ]
    }
}

/// A grouped form, in the measures macOS 27 draws one.
final class GroupedNode: Node {
    let sections: [SectionNode]
    init(_ sections: [SectionNode]) { self.sections = sections }
    override var children: [Node] { sections }

    private static let margin = 20.0, inset = 10.0, rowPadding = 10.0, headerGap = 10.0, footerGap = 10.0
    private static let rowHeight = 36.0, separator = 1.0
    /// The space above a section: more above one with a header.
    private static func between(_ section: SectionNode) -> Double { section.header == nil ? 10 : 30 }

    private struct Block {
        var node: Node
        var frame: CGRect
    }
    private struct Layout {
        var boxes: [(frame: CGRect, separators: [Double])] = []
        var blocks: [Block] = []
        var targets: [(requests: [Int], frame: CGRect)] = []
        var height = 0.0
    }

    private func layout(_ width: Double, _ measure: TextMeasuring) -> Layout {
        var layout = Layout()
        var y = Self.margin
        let outer = width - 2 * Self.margin
        let inner = outer - 2 * Self.inset
        func add(_ node: Node, _ width: Double, x: Double) -> Double {
            let size = node.size(Proposal(width: width, height: nil), measure)
            layout.blocks.append(
                Block(node: node, frame: CGRect(x: x, y: y, width: width, height: Double(size.height))))
            return Double(size.height)
        }
        for (index, section) in sections.enumerated() {
            if index > 0 { y += Self.between(section) }
            let start = y
            if let header = section.header { y += add(header, inner, x: Self.margin + Self.inset) }
            if section.header != nil, !section.rows.isEmpty { y += Self.headerGap }
            let top = y
            var separators: [Double] = []
            for (number, row) in section.rows.enumerated() {
                if number > 0 {
                    separators.append(y)
                    y += Self.separator
                }
                let size = row.size(Proposal(width: inner, height: nil), measure)
                let height = max(Double(size.height) + 2 * Self.rowPadding, Self.rowHeight)
                layout.blocks.append(
                    Block(
                        node: row,
                        frame: CGRect(
                            x: Self.margin + Self.inset, y: y + (height - Double(size.height)) / 2, width: inner,
                            height: Double(size.height))))
                y += height
            }
            if !section.rows.isEmpty {
                layout.boxes.append((CGRect(x: Self.margin, y: top, width: outer, height: y - top), separators))
            }
            if let footer = section.footer {
                y += Self.footerGap
                y += add(footer, inner, x: Self.margin + Self.inset)
            }
            if !section.scrollRequests.isEmpty {
                let frame = CGRect(x: Self.margin, y: start, width: outer, height: y - start)
                layout.targets.append((section.scrollRequests, frame))
            }
        }
        layout.height = y + Self.margin
        return layout
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 480
        return CGSize(width: width, height: layout(width, measure).height)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let layout = layout(Double(rect.width), canvas.measure)
        for target in layout.targets {
            canvas.foundScrollTarget(target.requests, target.frame.offsetBy(dx: rect.minX, dy: rect.minY))
        }
        for box in layout.boxes {
            let frame = box.frame.offsetBy(dx: rect.minX, dy: rect.minY)
            canvas.fill(frame, canvas.pick((0x000000, 0.031), (0xffffff, 0.031)), radius: 12)
            canvas.box("group", "", frame)
            for y in box.separators {
                canvas.fill(
                    CGRect(
                        x: frame.minX + Self.inset, y: rect.minY + y, width: frame.width - 2 * Self.inset,
                        height: Self.separator),
                    canvas.pick((0x000000, 0.048), (0xffffff, 0.047)))
            }
        }
        for block in layout.blocks {
            let frame = block.frame.offsetBy(dx: rect.minX, dy: rect.minY)
            // (a row leads; what does not fill it stays at its start)
            block.node.placeAligned(in: frame, .leading, &canvas)
        }
    }
}

@MainActor public struct LabeledContent<Label, Content> {
    let label: Label
    let content: Content
    var dimsContent = false
}

extension LabeledContent: View where Label: View, Content: View {
    public var body: Never { fatalError("LabeledContent is drawn by the adapter and has no body") }
}

extension LabeledContent: Primitive where Label: View, Content: View {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    func nodes(_ context: Context) -> [Node] {
        var trailing = context.child("content")
        if dimsContent { trailing.environment.foreground = AnyShapeStyle(Color.secondary) }
        trailing.environment.textAlignment = .trailing
        trailing.environment.place = .plain
        var leading = context.child("label")
        leading.environment = leading.environment.withoutFontOfControlSize
        trailing.environment.formColumns = false
        leading.environment.formColumns = false
        let (name, value) = (leading.single(label), trailing.single(content))
        if context.environment.formColumns { return [ColumnRowNode(label: name, control: value)] }
        if context.environment.inForm { return [LabeledNode(label: name, content: value, inForm: true)] }
        // (out of a form the two are side by side)
        let alignment = Alignment(horizontal: .center, vertical: .firstTextBaseline)
        return [ApartNode(StackNode(axis: .horizontal, spacing: 8, alignment: alignment, children: [name, value]))]
    }
}

extension LabeledContent where Label == Text, Content == Text {
    public init<S: StringProtocol>(_ titleKey: LocalizedStringKey, value: S) {
        self.init(content: { Text(value) }, label: { Text(titleKey) })
        dimsContent = true
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ titleResource: LocalizedStringResource, value: S
    ) {
        self.init(content: { Text(value) }, label: { Text(titleResource) })
        dimsContent = true
    }
    @_disfavoredOverload public init<S: StringProtocol, V: StringProtocol>(_ title: S, value: V) {
        self.init(content: { Text(value) }, label: { Text(title) })
        dimsContent = true
    }
}
extension LabeledContent where Label == Text, Content: View {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, label: { Text(titleKey) })
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content, label: { Text(titleResource) })
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content, label: { Text(title) })
    }
}

/// A row that keeps the standard distance from its neighbours, whatever its ends ask for.
final class ApartNode: Wrapper {
    override func spacing(_ edge: Edge) -> [EdgeSpacing] { [.standard] }
}

/// A label at the leading edge and its content at the trailing one; the content takes up to what the label leaves, and
/// half the row at least when it asks for it.
final class LabeledNode: Node {
    let label: Node
    let content: Node
    private static let gap = 12.0
    /// A form's row holds a control that is taller than its words: what of it rises over the words' line stands out of
    /// the row's top, and some of a pop-up alone out of its bottom (tango tasks/linux/oracle, h5_form_row_*).
    private let standing: Node?
    private let below: Double
    /// What of the row a slider alone in it takes.
    private let share: Double?
    /// Wider than what it may take beside the label, it goes under it.
    private let goesUnder: Bool

    init(label: Node, content: Node, inForm: Bool = false) {
        self.label = label
        self.content = content
        let alone = Self.alone(content)
        let boxed = (alone as? FieldNode)?.environment.plainFields == false
        share = inForm && (alone is SliderNode || boxed) ? 0.55 : nil
        below = inForm && (alone as? PopupNode)?.bare == false ? 3 : 0
        goesUnder = inForm && (alone is PopupNode || alone is RadioNode)
        standing =
            !inForm || !label.hasBaseline
            ? nil
            : content.find(PopupNode.self) ?? content.find(SegmentedNode.self)
                ?? content.findAll(LineNode.self).first { $0.standsOut } ?? alone as? SliderNode
                ?? (boxed ? alone : nil)
    }
    override var children: [Node] { [label, content] }

    /// What is in nothing but wrappers.
    private static func alone(_ node: Node) -> Node {
        if node is SliderNode { return node }
        return (node as? Wrapper).map { alone($0.content) } ?? node
    }

    /// What the content may take beside the label.
    private func room(_ width: Double, _ measure: TextMeasuring) -> Double {
        if let share { return share * width }
        return max(width - Self.gap - Double(label.size(ideal, measure).width), (width - Self.gap) / 2)
    }

    private func sizes(_ width: Double, _ measure: TextMeasuring) -> (label: CGSize, content: CGSize) {
        let room = room(width, measure)
        let trailing = content.size(Proposal(width: room, height: nil), measure)
        let leading = label.size(
            Proposal(width: max(0, width - Self.gap - Double(trailing.width)), height: nil), measure)
        return (leading, trailing)
    }

    /// Where the two stand below the row's top so that their first baselines meet, and the height that takes.
    private func aligned(
        _ sizes: (label: CGSize, content: CGSize), _ measure: TextMeasuring
    ) -> (label: Double, content: Double, baseline: Double, height: Double) {
        let a = label.baseline(sizes.label, measure)
        let b = content.baseline(sizes.content, measure)
        if let standing {
            let size = standing.size(ideal, measure)
            let own = standing.baseline(size, measure)
            // (in taller content the control stands out where it is on the first line; with that line further down, the
            // content starts at the label's top)
            let isTaller = sizes.content.height - size.height > 0.5
            let top = !isTaller ? a - own : b - own > 0.5 ? 0 : a - b
            return (0, top, a, max(Double(sizes.label.height), top + Double(sizes.content.height) - below))
        }
        let line = max(a, b)
        let height = max(
            line - a + Double(sizes.label.height), line - b + Double(sizes.content.height) - below)
        return (line - a, line - b, line, height)
    }

    /// The two at their ideal sizes, for a row no width is set to.
    private var ideal: Proposal { Proposal(width: nil, height: nil) }

    /// The label's size and the content's under it, where the row has no room for the two side by side.
    private func under(_ width: Double, _ measure: TextMeasuring) -> (label: CGSize, content: CGSize)? {
        guard goesUnder, label.hasBaseline else { return nil }
        guard Double(content.size(ideal, measure).width) > room(width, measure) + 0.01 else { return nil }
        let offered = Proposal(width: width, height: nil)
        return (label.size(offered, measure), content.size(offered, measure))
    }
    private static let lineGap = 8.0

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        if let width = proposal.width, let two = under(width, measure) {
            return CGSize(width: width, height: Double(two.label.height + two.content.height) + Self.lineGap)
        }
        guard let width = proposal.width, width.isFinite else {
            let both = (label: label.size(ideal, measure), content: content.size(ideal, measure))
            return CGSize(
                width: Double(both.label.width + both.content.width) + Self.gap,
                height: aligned(both, measure).height)
        }
        return CGSize(width: width, height: aligned(sizes(width, measure), measure).height)
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        if let two = under(Double(size.width), measure) { return label.baseline(two.label, measure) }
        let row = aligned(sizes(Double(size.width), measure), measure)
        return (Double(size.height) - row.height) / 2 + row.baseline
    }
    /// The lower of the two sides' last lines.
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let key = VerticalAlignment.lastTextBaseline.guideKey
        if let two = under(Double(size.width), measure) {
            return Double(two.label.height) + Self.lineGap + content.line(key, two.content, measure)
        }
        let sizes = sizes(Double(size.width), measure)
        let row = aligned(sizes, measure)
        let lowest = max(
            row.label + label.line(key, sizes.label, measure), row.content + content.line(key, sizes.content, measure))
        return (Double(size.height) - row.height) / 2 + lowest
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        if let two = under(Double(rect.width), canvas.measure) {
            label.place(CGRect(origin: rect.origin, size: two.label), &canvas)
            // (options lead, a pop-up's indicator keeps to the end)
            let x = content.find(RadioNode.self) == nil ? rect.maxX - two.content.width : rect.minX
            let y = Double(rect.minY + two.label.height) + Self.lineGap
            return content.place(CGRect(origin: CGPoint(x: Double(x), y: y), size: two.content), &canvas)
        }
        let sizes = sizes(Double(rect.width), canvas.measure)
        // (the two share their first baseline, and are centred together)
        let row = aligned(sizes, canvas.measure)
        let top = Double(rect.midY) - row.height / 2
        label.place(
            CGRect(x: Double(rect.minX), y: top + row.label, width: sizes.label.width, height: sizes.label.height),
            &canvas)
        content.place(
            CGRect(
                x: Double(rect.maxX - sizes.content.width), y: top + row.content, width: sizes.content.width,
                height: sizes.content.height), &canvas)
    }
}
