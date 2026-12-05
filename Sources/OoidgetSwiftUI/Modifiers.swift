/// A view that changes the environment of its content, the nodes it comes to, or both.
public struct Modified<Content: View>: Primitive {
    let content: Content
    var environment: (inout EnvironmentValues) -> Void = { _ in }
    var wrap: @MainActor (Node, Context) -> Node = { node, _ in node }

    func nodes(_ context: Context) -> [Node] {
        context.with(environment).child("m").resolve(content).map { wrap($0, context) }
    }
}

extension View {
    private func environment(_ change: @escaping (inout EnvironmentValues) -> Void) -> Modified<Self> {
        Modified(content: self, environment: change)
    }
    private func wrapped(_ wrap: @escaping @MainActor (Node, Context) -> Node) -> Modified<Self> {
        Modified(content: self, wrap: wrap)
    }

    public func font(_ font: Font?) -> some View { environment { $0.font = font } }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View {
        environment { $0.foreground = AnyShapeStyle(style) }
    }
    public func lineLimit(_ limit: Int?) -> some View { environment { $0.lineLimit = limit } }
    public func truncationMode(_ mode: Text.TruncationMode) -> some View { environment { $0.truncationMode = mode } }
    public func monospacedDigit() -> some View { environment { _ in } }
    public func controlSize(_ size: ControlSize) -> some View {
        environment {
            $0.controlSize = size
            if size == .small || size == .mini { $0.font = $0.font ?? .callout }
        }
    }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View {
        environment { $0.buttonStyle = style._kind }
    }
    public func toggleStyle<S: ToggleStyle>(_ style: S) -> some View { environment { $0.toggleStyle = style._kind } }
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View {
        environment { $0.iconOnlyLabels = style._iconOnly }
    }
    public func textFieldStyle<S: TextFieldStyle>(_ style: S) -> some View {
        environment { $0.plainTextFields = style._plain }
    }
    public func listStyle<S: ListStyle>(_ style: S) -> some View { environment { _ in } }
    public func alternatingRowBackgrounds() -> some View { environment { $0.alternatingRows = true } }
    public func labelsHidden() -> some View { environment { $0.labelsHidden = true } }

    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View {
        wrapped { node, _ in PaddingNode(node, edges: edges, length: Double(length ?? 16)) }
    }
    public func padding(_ length: CGFloat) -> some View { padding(.all, length) }
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        wrapped { node, _ in
            FrameNode(
                node, width: .init(fixed: width.map { Double($0) }), height: .init(fixed: height.map { Double($0) }),
                alignment: alignment)
        }
    }
    public func frame(maxWidth: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View
    {
        wrapped { node, _ in
            FrameNode(
                node, width: .init(most: maxWidth.map { Double($0) }),
                height: .init(most: maxHeight.map { Double($0) }),
                alignment: alignment)
        }
    }
    public func fixedSize() -> some View { wrapped { node, _ in FixedNode(node) } }
    public func background<S: ShapeStyle, T: Shape>(_ style: S, in shape: T) -> some View {
        wrapped { node, _ in BackgroundNode(node, color: style._color, radius: Double(shape._cornerRadius)) }
    }
    public func contentShape<S: Shape>(_ shape: S) -> some View { environment { _ in } }
    public func help<S: StringProtocol>(_ text: S) -> some View {
        let words = String(text)
        return wrapped { node, context in HintNode(node, id: context.path + "/help", tooltip: words, label: nil) }
    }
    public func accessibilityLabel<S: StringProtocol>(_ text: S) -> some View {
        let words = String(text)
        return wrapped { node, context in HintNode(node, id: context.path + "/label", tooltip: nil, label: words) }
    }
    /// Accepted, and not yet acted on: the stock host gives the app no keys of a window's root.
    public func keyboardShortcut(_ shortcut: KeyboardShortcut) -> some View { environment { _ in } }
    public func tag<V: Hashable>(_ tag: V) -> some View {
        let value = AnyHashable(tag)
        return wrapped { node, _ in TagNode(node, tag: value) }
    }

    public func task(_ action: @escaping @MainActor () async -> Void) -> some View {
        wrapped { node, context in
            context.graph.startOnce(context.path + "/task", action)
            return node
        }
    }
    public func onChange<V: Equatable>(of value: V, _ action: @escaping @MainActor () -> Void) -> some View {
        wrapped { node, context in
            let key = context.path + "/onChange"
            if let before = context.graph.replace(key, with: value), before != value {
                context.graph.afterRender.append(action)
            }
            return node
        }
    }
}
