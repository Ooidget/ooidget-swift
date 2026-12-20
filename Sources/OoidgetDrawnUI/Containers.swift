public import Foundation
import OoidgetAppKit

// Containers an app lays its views out in beyond the stacks: lazy stacks (laid out whole: nothing is made on demand),
// disclosure and group boxes, split views, tabs, a view that is the first that fits.

// MARK: Lazy stacks

/// A vertical stack: laid out whole (everything is made at once; the scroll view clips it).
public struct LazyVStack<Content: View>: View {
    let alignment: HorizontalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(
        alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = [],
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: some View { VStack(alignment: alignment, spacing: spacing) { content } }
}

public struct LazyHStack<Content: View>: View {
    let alignment: VerticalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(
        alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = [],
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: some View { HStack(alignment: alignment, spacing: spacing) { content } }
}

public struct PinnedScrollableViews: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let sectionHeaders = PinnedScrollableViews(rawValue: 1)
    public static let sectionFooters = PinnedScrollableViews(rawValue: 2)
}

// MARK: Disclosure and boxes

/// A header that opens and closes what is under it.
public struct DisclosureGroup<Label: View, Content: View>: View {
    let label: Label
    let content: Content
    let expanded: Binding<Bool>?
    @State private var own = false

    public init(isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
        expanded = isExpanded
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
        expanded = nil
    }

    private var isOpen: Binding<Bool> { expanded ?? $own }

    public var body: some View { DisclosureRows(label: label, content: content, isOpen: isOpen) }
}

/// A group's header and what is under it: rows of the list it is in, else one over the other with nothing between.
struct DisclosureRows<Label: View, Content: View>: Primitive {
    let label: Label
    let content: Content
    let isOpen: Binding<Bool>
    func nodes(_ context: Context) -> [Node] {
        let place = context.environment.place
        let inList = place == .list || place == .sidebar
        let header = DisclosureHeaderNode(
            context.child("label").single(label), id: context.path + "/disclosure", isOpen: isOpen,
            mover: context.placing)
        let under = isOpen.wrappedValue ? context.child("content").resolve(content) : []
        if inList { return [header] + under.map { RowTraitNode($0) { $0.level += 1 } } }
        return [StackNode(axis: .vertical, spacing: 0, alignment: .center, children: [header] + under)]
    }
}

/// What opens and closes a group: its mark and its label, across all the room there is (tango tasks/linux/oracle,
/// `h5_disclosure_*`). As a list's row it is the label alone; the list draws the mark.
final class DisclosureHeaderNode: Wrapper {
    let id: String
    let isOpen: Binding<Bool>
    var isRow = false
    private let mover: Mover
    private static let lead = 11.5, padding = 4.0, middle = 3.0
    init(_ label: Node, id: String, isOpen: Binding<Bool>, mover: Mover) {
        self.id = id
        self.isOpen = isOpen
        self.mover = mover
        super.init(label)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        if isRow { return content.size(proposal, measure) }
        let taken = Self.lead + Self.padding
        let offered = proposal.width.map { max(0, $0 - taken) }
        let inner = content.size(Proposal(width: offered, height: nil), measure)
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(
            width: max(width ?? 0, Double(inner.width) + taken), height: Double(inner.height) + 2 * Self.padding)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        if isRow { return content.place(rect, &canvas) }
        let shown = mover.frame(rect)
        canvas.region(id, shown) { $0.press = { self.isOpen.wrappedValue.toggle() } }
        canvas.element("button", words, shown, selected: false)
        canvas.triangle(
            CGPoint(x: Double(shown.minX) + Self.middle, y: Double(shown.midY)), isOpen: isOpen.wrappedValue,
            canvas.pick((0x000000, 0.25), (0xffffff, 0.25)))
        let room = CGRect(
            x: Double(rect.minX) + Self.lead, y: Double(rect.minY) + Self.padding,
            width: max(0, Double(rect.width) - Self.lead - Self.padding),
            height: Double(rect.height) - 2 * Self.padding)
        content.placeAligned(in: room, .leading, &canvas)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        isRow ? content.baseline(size, measure) : Self.padding + content.baseline(inner(size), measure)
    }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        isRow ? content.lastBaseline(size, measure) : Self.padding + content.lastBaseline(inner(size), measure)
    }
    override var hasGuides: Bool { isRow && content.hasGuides }
    private func inner(_ size: CGSize) -> CGSize {
        CGSize(
            width: max(0, Double(size.width) - Self.lead - Self.padding),
            height: Double(size.height) - 2 * Self.padding)
    }
    override func spacing(_ edge: Edge) -> [EdgeSpacing] { isRow ? content.spacing(edge) : [.standard] }
}

extension DisclosureGroup where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { Text(titleResource) }
    }
    public init(_ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isExpanded: isExpanded, content: content) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(isExpanded: isExpanded, content: content) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

/// Content in a rounded box, with a label over it.
public struct GroupBox<Label: View, Content: View>: View {
    let label: Label
    let content: Content
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            label.font(.subheadline).padding(.leading, 12)
            VStack(alignment: .leading) { content }
                .padding(5)
                .background(Color.primary.opacity(0.036), in: .rect(cornerRadius: 12))
        }
    }
}

extension GroupBox where Label == EmptyView {
    public init(@ViewBuilder content: () -> Content) { self.init(content: content) { EmptyView() } }
}
extension GroupBox where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

// MARK: Split views, tabs, choices

public struct HSplitView<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { HStack(spacing: 1) { content } }
}
public struct VSplitView<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { VStack(spacing: 1) { content } }
}

/// The first of its views that fits the room offered.
public struct ViewThatFits<Content: View>: Primitive {
    let content: Content
    public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] { [FitNode(context.resolve(content))] }
}
final class FitNode: Node {
    let options: [Node]
    override var children: [Node] { options }
    init(_ options: [Node]) { self.options = options }
    private func chosen(_ proposal: Proposal, _ measure: TextMeasuring) -> Node? {
        for option in options {
            let size = option.size(Proposal(width: nil, height: nil), measure)
            if (proposal.width.map { Double(size.width) <= $0 + 0.5 } ?? true)
                && (proposal.height.map { Double(size.height) <= $0 + 0.5 } ?? true)
            {
                return option
            }
        }
        return options.last
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        chosen(proposal, measure)?.size(proposal, measure) ?? .zero
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        chosen(Proposal(width: Double(rect.width), height: Double(rect.height)), canvas.measure)?
            .place(rect, &canvas)
    }
    override func guide(_ key: GuideKey, _ size: CGSize, _ measure: TextMeasuring) -> Double? {
        chosen(Proposal(size), measure)?.said(key, size, measure)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        chosen(Proposal(size), measure)?.firstBaseline(size, measure) ?? Double(size.height)
    }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        chosen(Proposal(size), measure)?.line(VerticalAlignment.lastTextBaseline.guideKey, size, measure)
            ?? Double(size.height)
    }
}

// MARK: Presenting and changing

extension View {
    public func sheet<V: View>(
        isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> V
    ) -> some View {
        attached("sheet") { context in
            guard isPresented.wrappedValue else { return }
            context.present("sheet", close: { isPresented.wrappedValue = false }, content: { $0.single(content()) })
        }
    }

    /// `action` when the value changes, told the old and the new (and at the first frame with `initial`).
    public func onChange<V: Equatable>(
        of value: V, initial: Bool = false, _ action: @escaping @MainActor (V, V) -> Void
    ) -> some View {
        attached("onChange2") { context in
            let before = context.graph.replace(context.path, with: value)
            if before.map({ $0 != value }) ?? initial {
                let old = before ?? value
                context.graph.afterRender.append { action(old, value) }
            }
        }
    }
    /// The older form: `action` is told the new value.
    public func onChange<V: Equatable>(of value: V, perform action: @escaping @MainActor (V) -> Void) -> some View {
        onChange(of: value) { _, new in action(new) }
    }
}

extension PrimitiveButtonStyle where Self == LinkButtonStyle {
    /// A button that looks like a link.
    public static var link: LinkButtonStyle { .init() }
}
public struct LinkButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .borderless }
}
