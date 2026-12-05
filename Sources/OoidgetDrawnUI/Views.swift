public import Foundation

/// The spacing of a stack that names none.
private let defaultSpacing: CGFloat = 8

@MainActor private func stack(
    _ axis: Axis, _ spacing: CGFloat?, _ alignment: Alignment, _ content: any View, _ context: Context
) -> [Node] {
    let children = context.with { $0.stackAxis = axis }.resolve(content)
    return [StackNode(axis: axis, spacing: Double(spacing ?? defaultSpacing), alignment: alignment, children: children)]
}

public struct HStack<Content: View>: Primitive {
    let alignment: VerticalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        stack(.horizontal, spacing, Alignment(horizontal: .center, vertical: alignment), content, context)
    }
}

public struct VStack<Content: View>: Primitive {
    let alignment: HorizontalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content)
    {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        stack(.vertical, spacing, Alignment(horizontal: alignment, vertical: .center), content, context)
    }
}

public struct ZStack<Content: View>: Primitive {
    let alignment: Alignment
    let content: Content
    public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] { [ZStackNode(context.resolve(content), alignment: alignment)] }
}

/// Views as one, to a modifier or a builder; their container lays them out.
public struct Group<Content: View>: Primitive {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    func nodes(_ context: Context) -> [Node] { context.child("group").resolve(content) }
}

public struct Spacer: Primitive {
    let minLength: CGFloat?
    public init(minLength: CGFloat? = nil) { self.minLength = minLength }
    func nodes(_ context: Context) -> [Node] {
        [SpacerNode(axis: context.environment.stackAxis, minLength: Double(minLength ?? 8))]
    }
}

public struct Divider: Primitive {
    public init() {}
    func nodes(_ context: Context) -> [Node] {
        if context.environment.collectsItems { return [ItemNode(MenuItem())] }
        return [DividerNode(across: context.environment.stackAxis ?? .vertical)]
    }
}

/// A hairline across the stack it is in.
final class DividerNode: Node {
    let stack: Axis
    init(across stack: Axis) { self.stack = stack }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let length = proposal.across(stack).map { $0.isFinite ? $0 : .infinity } ?? 10
        return stack == .vertical ? CGSize(width: length, height: 1) : CGSize(width: 1, height: length)
    }
    override func place(_ rect: CGRect, _ canvas: inout Canvas) { canvas.fill(rect, canvas.rgba(.separator)) }
}

public struct Image: Primitive {
    let symbol: String
    public init(systemName: String) { symbol = systemName }
    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        return [
            SymbolNode(
                name: symbol, size: (environment.font ?? .body).size,
                color: environment.foreground?._color ?? .primary, tint: environment.tint)
        ]
    }
}

final class SymbolNode: Node {
    let name: String
    let font: Double
    let color: Color
    let tint: Color?
    init(name: String, size: Double, color: Color, tint: Color?) {
        self.name = name
        font = size
        self.color = color
        self.tint = tint
    }
    private var side: Double { (font * 1.2).rounded() }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(width: side, height: side)
    }
    override func place(_ rect: CGRect, _ canvas: inout Canvas) {
        canvas.symbol(name, rect, canvas.ink(color, tint: tint))
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { Double(size.height) * 0.8 }
}

public struct Label<Title: View, Icon: View>: Primitive {
    let title: Title
    let icon: Icon

    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title()
        self.icon = icon()
    }

    func nodes(_ context: Context) -> [Node] {
        let symbol = context.child("icon").single(icon)
        let words = context.child("title").single(title)
        // (a title that is not drawn is still the label's name)
        if context.environment.iconOnlyLabels { return [NamedNode(symbol, name: words.words)] }
        // (symbols stand in a column in a form and, wider and taller, in a sidebar)
        let sidebar = context.environment.place == .sidebar
        let column = context.environment.place == .form || sidebar
        let held = FrameNode(
            symbol, width: .init(fixed: sidebar ? 22 : column ? 20 : nil), height: .init(least: sidebar ? 20 : nil),
            alignment: .center)
        let rows = StackNode(
            axis: .horizontal, spacing: sidebar ? 8 : column ? 6 : 4,
            alignment: Alignment(horizontal: .center, vertical: column ? .top : .center), children: [held, words])
        return [LabelNode(rows, title: words)]
    }
}

/// A label's symbol and title: its first baseline is the title's.
final class LabelNode: Wrapper {
    private let title: Node
    init(_ content: Node, title: Node) {
        self.title = title
        super.init(content)
    }
    override func place(_ rect: CGRect, _ canvas: inout Canvas) {
        canvas.box("label", title.words, rect)
        content.place(rect, &canvas)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = title.size(Proposal(size), measure)
        let spare = Double(size.height - inner.height)
        let row = content as? StackNode
        // (in a column the title stands last; in a row at the top or in the middle)
        let top = row?.axis == .vertical ? spare : row?.alignment.vertical == .top ? 0 : spare / 2
        return top + title.baseline(inner, measure)
    }
    /// The same label with its symbol and title arranged anew.
    func arranged(_ content: Node) -> LabelNode { LabelNode(content, title: title) }
}

/// Content named by words that are not drawn.
final class NamedNode: Wrapper {
    let name: String
    init(_ content: Node, name: String) {
        self.name = name
        super.init(content)
    }
    override var words: String { name }
}

extension Label where Title == Text, Icon == Image {
    public init<S: StringProtocol>(_ title: S, systemImage: String) {
        self.init(title: { Text(title) }, icon: { Image(systemName: systemImage) })
    }
}

public struct ProgressView<Label: View>: View {
    let label: Label?
    public var body: some View {
        VStack(spacing: 6) {
            Spinner()
            if let label { label.foregroundStyle(.secondary) }
        }
    }
}
extension ProgressView where Label == EmptyView {
    public init() { label = nil }
}
extension ProgressView where Label == Text {
    public init<S: StringProtocol>(_ title: S) { label = Text(title) }
}

/// A spinner, still: a pale disc.
struct Spinner: Primitive {
    func nodes(_ context: Context) -> [Node] {
        let side = context.environment.controlSize == .small ? 12.0 : 20.0
        let size: @MainActor (Proposal, TextMeasuring) -> CGSize = { _, _ in CGSize(width: side, height: side) }
        return [
            DrawnNode(size) { rect, canvas in
                canvas.fill(rect, canvas.rgba(.quaternary), radius: side / 2)
            }
        ]
    }
}

public struct ContentUnavailableView<Label: View, Description: View, Actions: View>: View {
    let label: Label
    let description: Description
    let actions: Actions

    public init(
        @ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.label = label()
        self.description = description()
        self.actions = actions()
    }

    public var body: some View {
        // (macOS 27's: an empty set of actions keeps its place under the description)
        VStack(spacing: 6) {
            label.font(Font.title3.bold()).labelStyle(LargeLabelStyle()).foregroundStyle(.secondary)
            description.font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            VStack { actions }.padding(.top, 12)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension ContentUnavailableView
where Label == OoidgetDrawnUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    public init<S: StringProtocol>(_ title: S, systemImage: String, description: Text? = nil) {
        self.init(label: { OoidgetDrawnUI.Label(title, systemImage: systemImage) }, description: { description })
    }
}

extension ContentUnavailableView
where Label == OoidgetDrawnUI.Label<Text, Image>, Description == Text, Actions == EmptyView {
    public static func search(text: String) -> Self {
        Self(
            label: { OoidgetDrawnUI.Label("No Results for “\(text)”", systemImage: "magnifyingglass") },
            description: { Text("Check the spelling or try a new search.") })
    }
}

/// A label with its symbol large over its title, as an empty view's.
struct LargeLabelStyle {}
extension View {
    func labelStyle(_ style: LargeLabelStyle) -> some View {
        Modified(content: self, environment: { $0.place = .plain }, wrap: { node, _ in LargeLabelNode.make(node) })
    }
}
@MainActor enum LargeLabelNode {
    /// The row a label comes to, turned into a column with a large symbol.
    static func make(_ node: Node) -> Node {
        guard let label = node as? LabelNode, let row = label.content as? StackNode, row.axis == .horizontal,
            row.children.count == 2, let symbol = row.children[0].find(SymbolNode.self)
        else { return node }
        let large = SymbolNode(name: symbol.name, size: 36, color: symbol.color, tint: symbol.tint)
        return label.arranged(
            StackNode(axis: .vertical, spacing: 17, alignment: .center, children: [large, row.children[1]]))
    }
}
