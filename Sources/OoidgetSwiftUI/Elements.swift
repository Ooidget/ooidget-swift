public struct Image: Primitive {
    let symbol: String
    public init(systemName: String) { symbol = systemName }
    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        return [
            SymbolNode(
                name: symbol, size: (environment.font ?? .body).size,
                color: environment.foreground?._color ?? .label)
        ]
    }
}

final class SymbolNode: Node {
    let name: String
    let font: Double
    let color: Color
    init(name: String, size: Double, color: Color) {
        self.name = name
        font = size
        self.color = color
    }
    private var side: Double { (font * 1.1).rounded() }
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { CGSize(width: side, height: side) }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) { scene.symbol(name, rect, color: color) }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { font * LineMetrics.baseline }
}

public struct Label<Title: View, Icon: View>: View {
    let title: Title
    let icon: Icon
    @Environment(\.self) private var environment

    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title()
        self.icon = icon()
    }

    public var body: some View {
        if environment.iconOnlyLabels {
            // (the title is still its name, to a screen reader)
            Named(content: icon, name: title)
        } else {
            HStack(spacing: 4) {
                icon
                title
            }
        }
    }
}

/// Content named by another view's words, which are not drawn.
struct Named<Content: View, Name: View>: Primitive {
    let content: Content
    let name: Name
    func nodes(_ context: Context) -> [Node] {
        let words = (context.child("name").single(name) as? TextNode)?.string ?? ""
        return [NamedNode(context.child("content").single(content), name: words)]
    }
}

final class NamedNode: Wrapper {
    let name: String
    init(_ content: Node, name: String) {
        self.name = name
        super.init(content)
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        scene.words.append(name)
        content.place(rect, &scene)
    }
}

extension Label where Title == Text, Icon == Image {
    public init<S: StringProtocol>(_ title: S, systemImage: String) {
        self.init(title: { Text(title) }, icon: { Image(systemName: systemImage) })
    }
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
    func nodes(_ context: Context) -> [Node] { [DividerNode(across: context.environment.stackAxis ?? .vertical)] }
}

/// A hairline across the stack it is in.
final class DividerNode: Node {
    let stack: Axis
    init(across stack: Axis) { self.stack = stack }
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let length = proposal.across(stack).map { $0.isFinite ? $0 : .infinity } ?? 10
        return stack == .vertical ? CGSize(width: length, height: 1) : CGSize(width: 1, height: length)
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) { scene.fill(rect, .separator) }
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
    public init(
        alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        stack(.vertical, spacing, Alignment(horizontal: alignment, vertical: .center), content, context)
    }
}

/// The spacing of a stack that names none.
private let defaultSpacing: CGFloat = 8

@MainActor private func stack(
    _ axis: Axis, _ spacing: CGFloat?, _ alignment: Alignment, _ content: any View, _ context: Context
) -> [Node] {
    let children = context.with { $0.stackAxis = axis }.resolve(content)
    return [
        StackNode(axis: axis, spacing: Double(spacing ?? defaultSpacing), alignment: alignment, children: children)
    ]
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
        return [
            BackgroundNode(
                FrameNode(
                    SpacerNode(axis: nil, minLength: 0), width: .init(fixed: side), height: .init(fixed: side),
                    alignment: .center), color: .quaternaryLabel, radius: side / 2)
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
        VStack(spacing: 10) {
            label.font(.headline)
            description.font(.callout).foregroundStyle(.secondary)
            actions
        }
        .padding(20)
    }
}

extension ContentUnavailableView
where Label == OoidgetSwiftUI.Label<Text, Image>, Description == Text, Actions == EmptyView {
    public static func search(text: String) -> Self {
        Self(
            label: { OoidgetSwiftUI.Label("No Results for “\(text)”", systemImage: "magnifyingglass") },
            description: { Text("Check the spelling or try a new search.") })
    }
}
