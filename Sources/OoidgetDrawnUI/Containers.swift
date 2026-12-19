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
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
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

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                isOpen.wrappedValue.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isOpen.wrappedValue ? "chevron.down" : "chevron.right")
                        .font(.caption.bold()).foregroundStyle(.secondary)
                    label
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            if isOpen.wrappedValue { content.padding(.leading, 16) }
        }
    }
}

extension DisclosureGroup where Label == Text {
    public init<S: StringProtocol>(_ title: S, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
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
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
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

/// One tab of a tab view: the view it shows, by the value it is chosen with.
public struct Tab<Value: Hashable, Content: View>: Primitive {
    let title: String
    let value: Value
    let content: Content
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, value: Value, @ViewBuilder content: () -> Content
    ) {
        self.title = String(title)
        self.value = value
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        [TabNode(context.child("tab").single(content), title: title, value: AnyHashable(value))]
    }
}

final class TabNode: Wrapper {
    let title: String
    let value: AnyHashable
    init(_ content: Node, title: String, value: AnyHashable) {
        self.title = title
        self.value = value
        super.init(content)
    }
}

/// Tabs along the top of the view that is chosen: the view of the tab whose value is the selection is shown.
public struct TabView<SelectionValue: Hashable, Content: View>: Primitive {
    let selection: Binding<SelectionValue>
    let content: Content
    public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {
        self.selection = selection
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let tabs = context.child("tabs").resolve(content).compactMap { $0 as? TabNode }
        let current = AnyHashable(selection.wrappedValue)
        var bar: [Node] = []
        for (index, tab) in tabs.enumerated() {
            let value = tab.value.base as? SelectionValue
            let chosen = tab.value == current
            let button = Button(tab.title) { if let value { selection.wrappedValue = value } }
            let styled: AnyView =
                chosen
                ? AnyView(button.buttonStyle(BorderedProminentButtonStyle())) : AnyView(button.buttonStyle(.bordered))
            bar.append(context.child("bar \(index)").single(styled))
        }
        let strip = StackNode(axis: .horizontal, spacing: 6, alignment: Alignment.center, children: bar)
        let shown: [Node] = tabs.first { $0.value == current }.map { [$0] } ?? []
        return [StackNode(axis: .vertical, spacing: 12, alignment: Alignment.center, children: [strip] + shown)]
    }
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
}

// MARK: Presenting and changing

extension View {
    public func sheet<V: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> V) -> some View {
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
