import CoreTransferable
public import Foundation
import OoidgetCoreGraphics
public import OoidgetUTType

/// A view that changes the environment of its content, the nodes it comes to, or both.
public struct Modified<Content: View>: Primitive {
    let content: Content
    var environment: (inout EnvironmentValues) -> Void = { _ in }
    var wrap: @MainActor (Node, Context) -> Node = { node, _ in node }
    /// Whether a menu's items are wrapped too: few modifiers mean anything to one.
    var items = false

    func nodes(_ context: Context) -> [Node] {
        let inner = context.with(environment).child("m")
        let nodes = inner.resolve(content)
        // (each of several nodes is a part of its own: hovered, pressed and remembered apart)
        func own(_ index: Int, of count: Int, _ base: Context) -> Context {
            count > 1 ? base.child("\(index)") : base
        }
        return nodes.enumerated().map { index, node in
            let mine = own(index, of: nodes.count, context)
            // (a modifier goes on a section's rows, not around the section, which its container takes apart)
            if let section = node as? SectionNode {
                let rows = section.rows.enumerated().map { wrap($1, own($0, of: section.rows.count, mine)) }
                let made = SectionNode(header: section.header, rows: rows, footer: section.footer)
                made.isExpandable = section.isExpandable
                made.scrollRequests = section.scrollRequests
                return made
            }
            return node is ItemNode && !items ? node : wrap(node, mine)
        }
    }
}

/// A view that does something as it is resolved, once for all the nodes it comes to.
struct Attached<Content: View>: Primitive {
    let content: Content
    let name: String
    let attach: @MainActor (Context) -> Void
    func nodes(_ context: Context) -> [Node] {
        let inner = context.child(name)
        let nodes = inner.child("content").resolve(content)
        attach(inner)
        return nodes
    }
}

extension View {
    func environment(changing change: @escaping (inout EnvironmentValues) -> Void) -> Modified<Self> {
        Modified(content: self, environment: change)
    }
    func wrapped(_ wrap: @escaping @MainActor (Node, Context) -> Node) -> Modified<Self> {
        Modified(content: self, wrap: wrap)
    }
    func around(_ draw: @escaping @MainActor (Node, CGRect, inout PaintCanvas) -> Void) -> Modified<Self> {
        wrapped { node, _ in AroundNode(node, draw) }
    }
    func attached(_ name: String, _ attach: @escaping @MainActor (Context) -> Void) -> Attached<Self> {
        Attached(content: self, name: name, attach: attach)
    }
    /// A document window's title: asked at each frame, so that one that changes is drawn.
    func documentTitle(_ title: @escaping @MainActor () -> String) -> some View {
        attached("documentTitle") { $0.pass.documentTitle = title() }
    }

    public func environment<V>(_ path: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View {
        environment(changing: { $0[keyPath: path] = value })
    }
    public func font(_ font: Font?) -> some View {
        environment(changing: { $0.font = font })
    }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View {
        environment(changing: { $0.foreground = AnyShapeStyle(style) })
    }
    public func tint<S: ShapeStyle>(_ tint: S?) -> some View {
        environment(changing: { $0.tint = tint.map { AnyShapeStyle($0)._color } })
    }
    @_disfavoredOverload public func tint(_ color: Color?) -> some View {
        environment(changing: { $0.tint = color })
    }
    public func lineLimit(_ limit: Int?) -> some View { environment(changing: { $0.lineLimit = limit }) }
    public func lineSpacing(_ spacing: CGFloat) -> some View { environment(changing: { $0.lineSpacing = spacing }) }
    public func truncationMode(_ mode: Text.TruncationMode) -> some View {
        environment(changing: { $0.truncationMode = mode })
    }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> some View {
        environment(changing: { $0.textAlignment = alignment })
    }
    /// Digits of one width.
    public func monospacedDigit() -> some View {
        environment(changing: { $0.tabular = true })
    }
    public func monospaced() -> some View { environment(changing: { $0.font = ($0.font ?? .standard).monospaced() }) }
    /// Accepted; text cannot be selected yet.
    public func textSelection<S: TextSelectability>(_ selectability: S) -> some View {
        environment(changing: { _ in })
    }
    public func controlSize(_ size: ControlSize) -> some View {
        environment(changing: {
            $0.controlSize = size
            if $0.font == nil || $0.fontIsOfControlSize {
                $0.font = size.font
                $0.fontIsOfControlSize = size.font != nil
            }
        })
    }
    public func controlSize<T: RangeExpression>(_ range: T) -> some View where T.Bound == ControlSize {
        environment(changing: {
            let current = $0.controlSize
            let all = ControlSize.allCases
            let nearest = all.filter { range.contains($0) }.min { a, b in
                let target = all.firstIndex(of: current) ?? 0
                let first = all.firstIndex(of: a) ?? 0
                let second = all.firstIndex(of: b) ?? 0
                return abs(first - target) < abs(second - target)
            }
            let size = range.contains(current) ? current : (nearest ?? current)
            $0.controlSize = size
            if $0.font == nil || $0.fontIsOfControlSize {
                $0.font = size.font
                $0.fontIsOfControlSize = size.font != nil
            }
        })
    }
    public func disabled(_ disabled: Bool) -> some View {
        environment(changing: { $0.isEnabled = $0.isEnabled && !disabled })
    }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View {
        environment(changing: {
            $0.buttonStyle = style
            $0.customButtonStyle = nil
        })
    }
    public func buttonStyle<S: ButtonStyle>(_ style: S) -> some View {
        environment(changing: { $0.customButtonStyle = style })
    }
    public func toggleStyle<S: ToggleStyle>(_ style: S) -> some View {
        environment(changing: { $0.toggleStyle = style._kind })
    }
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View {
        environment(changing: {
            $0.iconOnlyLabels = style._iconOnly
            $0.customLabelStyle = style._iconOnly ? nil : style
        })
    }
    public func textFieldStyle<S: TextFieldStyle>(_ style: S) -> some View {
        environment(changing: {
            $0.roundedFields = style._kind.rounded
            $0.plainFields = style._kind.plain
        })
    }
    public func formStyle<S: FormStyle>(_ style: S) -> some View {
        environment(changing: { $0.groupedForms = style._grouped })
    }
    public func labelsHidden() -> some View { environment(changing: { $0.labelsHidden = true }) }

    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View {
        wrapped { node, context in
            PaddingNode(node, edges: edges, length: context.mover("padding").value(Double(length ?? 16)))
        }
    }
    public func padding(_ length: CGFloat) -> some View { padding(.all, length) }
    public func padding(_ insets: EdgeInsets) -> some View {
        wrapped { node, context in
            @MainActor func shown(_ edge: String, _ length: CGFloat) -> Double {
                context.mover("padding " + edge).value(Double(length))
            }
            return PaddingNode(
                node, top: shown("top", insets.top), leading: shown("leading", insets.leading),
                bottom: shown("bottom", insets.bottom), trailing: shown("trailing", insets.trailing))
        }
    }
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        wrapped { node, context in
            let fixedWidth = width.map { context.mover("width").value(Double($0)) }
            let fixedHeight = height.map { context.mover("height").value(Double($0)) }
            return FrameNode(
                node, width: .init(fixed: fixedWidth), height: .init(fixed: fixedHeight), alignment: alignment)
        }
    }
    public func frame(
        minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil,
        idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center
    ) -> some View {
        wrapped { node, _ in
            FrameNode(
                node,
                width: .init(
                    least: minWidth.map { Double($0) }, ideal: idealWidth.map { Double($0) },
                    most: maxWidth.map { Double($0) }),
                height: .init(
                    least: minHeight.map { Double($0) }, ideal: idealHeight.map { Double($0) },
                    most: maxHeight.map { Double($0) }),
                alignment: alignment)
        }
    }
    public func fixedSize() -> some View { fixedSize(horizontal: true, vertical: true) }
    public func fixedSize(horizontal: Bool, vertical: Bool) -> some View {
        wrapped { node, _ in FixedNode(node, horizontal: horizontal, vertical: vertical) }
    }

    public func background<S: ShapeStyle>(_ style: S) -> some View { background(style, in: Rectangle()) }
    public func background<S: ShapeStyle, T: Shape>(_ style: S, in shape: T) -> some View {
        filled(style, in: shape, eoFill: false, above: false)
    }
    /// A style over the view, as large as it. (A colour is a view too: said alone it is taken for a style.)
    public func overlay<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View {
        overlay(style, in: Rectangle())
    }
    public func overlay<S: ShapeStyle, T: Shape>(
        _ style: S, in shape: T, fillStyle: FillStyle = FillStyle()
    ) -> some View {
        filled(style, in: shape, eoFill: fillStyle.isEOFilled, above: true)
    }
    private func filled<S: ShapeStyle, T: Shape>(
        _ style: S, in shape: T, eoFill: Bool, above: Bool
    ) -> some View {
        let style = AnyShapeStyle(style)
        let radius = Double(shape._cornerRadius)
        return wrapped { node, context in
            LayeredNode(
                node,
                ShapeNode(
                    shape: shape, radius: radius, style: style.painted(context.environment.foreground), stroke: nil,
                    inset: false, eoFill: eoFill, tint: context.environment.tint,
                    mover: context.mover(above ? "overlay" : "background")), above: above, alignment: nil)
        }
    }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        let layer = content()
        return wrapped { node, context in
            var inner = context.child("overlay")
            inner.environment.stackAxis = nil
            let parts = inner.resolve(layer)
            return parts.isEmpty
                ? node : LayeredNode(node, OoidgetDrawnUI.layer(parts), above: true, alignment: alignment)
        }
    }
    @_disfavoredOverload
    public func overlay<V: View>(_ layer: V, alignment: Alignment = .center) -> some View {
        overlay(alignment: alignment) { layer }
    }
    public func opacity(_ value: Double) -> some View {
        wrapped { node, context in
            let shown = context.mover("opacity").value(value)
            return AroundNode(node) { node, rect, canvas in
                if value <= 0, shown <= 0 { return }
                if shown < 1 { canvas.painter.pushFade(max(shown, 0)) }
                node.place(rect, &canvas)
                if shown < 1 { canvas.painter.popFade() }
            }
        }
    }
    /// The view is one picture to what is round it: a fade or a shadow is of it all, not of each thing in it.
    public func compositingGroup() -> some View {
        wrapped { node, _ in AroundNode(node) { node, rect, canvas in canvas.asPicture { node.place(rect, &$0) } } }
    }
    public func scaleEffect(_ scale: CGFloat, anchor: UnitPoint = .center) -> some View {
        scaleEffect(x: scale, y: scale, anchor: anchor)
    }
    public func scaleEffect(_ scale: CGSize, anchor: UnitPoint = .center) -> some View {
        scaleEffect(x: scale.width, y: scale.height, anchor: anchor)
    }
    public func scaleEffect(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> some View {
        wrapped { node, context in
            let moved = context.mover("scale").value([Double(x), Double(y), anchor.x, anchor.y])
            let (x, y) = (moved[0], moved[1])
            return AroundNode(node) { node, rect, canvas in
                let atX = Double(rect.minX) + moved[2] * Double(rect.width)
                let atY = Double(rect.minY) + moved[3] * Double(rect.height)
                canvas.transformed((x, 0, 0, y, atX * (1 - x), atY * (1 - y))) { node.place(rect, &$0) }
            }
        }
    }
    public func offset(_ offset: CGSize) -> some View { self.offset(x: offset.width, y: offset.height) }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View {
        wrapped { node, context in
            let by = context.mover("offset").value([Double(x), Double(y)])
            return AroundNode(node) { node, rect, canvas in
                node.place(rect.offsetBy(dx: by[0], dy: by[1]), &canvas)
            }
        }
    }
    public func shadow(color: Color = Color.black.opacity(0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0)
        -> some View
    {
        wrapped { node, context in
            let shape = context.mover("shadow").value([Double(radius), Double(x), Double(y)])
            let tint = context.mover("shadow color")
            let box = context.placing
            // (glass is seen through: its shadow is cast around its shape only, and is of that shape)
            let glass = node.find(GlassNode.self)
            return AroundNode(node) { node, rect, canvas in
                let cast = tint.color(canvas.rgba(color))
                if let glass {
                    let shown = box.frame(rect)
                    let outline = Outline(glass.shape, in: shown)
                    // (fitted around the glass of the Welcome window: the radius is the Gaussian's standard deviation)
                    canvas.outside(outline) {
                        $0.painter.shadow(outline.path, cast, sigma: shape[0], dx: shape[1], dy: shape[2])
                    }
                    node.place(rect, &canvas)
                } else if cast.alpha > 0 {
                    // (cast by each thing the view draws, on those before it too; the radius is the Gaussian's standard
                    //  deviation: as on the Mac, by its pictures in tango tasks/linux/oracle, h2_shadow_*)
                    canvas.painter.pushCast(cast, sigma: shape[0], dx: shape[1], dy: shape[2])
                    node.place(rect, &canvas)
                    canvas.painter.popCast()
                } else {
                    node.place(rect, &canvas)
                }
            }
        }
    }
    public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View {
        let radius = Double(shape._cornerRadius)
        return wrapped { node, context in
            let mover = context.placing
            return AroundNode(node) { node, rect, canvas in
                // (the clip goes by the layout motion; what is in it moves by its own)
                let clip = mover.frame(rect)
                if radius >= 0 {
                    canvas.clipped(clip, radius: radius, continuous: shape._continuousCorners) {
                        node.place(rect, &$0)
                    }
                } else {
                    canvas.clipped(to: shape.placed(in: clip), in: clip) { node.place(rect, &$0) }
                }
            }
        }
    }
    /// Accepted: a view is pressed anywhere in its box.
    public func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> some View {
        environment(changing: { _ in })
    }
    /// What reaches out of the view's box is not drawn. (Its edge is always softened.)
    public func clipped(antialiased: Bool = false) -> some View { clipShape(Rectangle()) }
    public func cornerRadius(_ radius: CGFloat, antialiased: Bool = true) -> some View {
        clipShape(RoundedRectangle(cornerRadius: radius, style: .circular))
    }
    /// The view is seen as far as `mask`, put on it by the alignment, covers it.
    public func mask<V: View>(alignment: Alignment = .center, @ViewBuilder _ mask: () -> V) -> some View {
        let mask = mask()
        return wrapped { node, context in
            var inner = context.child("mask")
            inner.environment.stackAxis = nil
            // (what is drawn in no style said covers wholly: the label colour, seen through a little, would not)
            if inner.environment.foreground == nil { inner.environment.foreground = AnyShapeStyle(Color.black) }
            let cover = OoidgetDrawnUI.layer(inner.resolve(mask))
            return AroundNode(node) { node, rect, canvas in
                canvas.masked({ node.place(rect, &$0) }, by: { cover.placeAligned(in: rect, alignment, of: node, &$0) })
            }
        }
    }
    public func mask<V: View>(_ mask: V) -> some View { self.mask { mask } }
    /// Each thing in the view is put onto what is under it by the mode; where one is asked for inside another, the inner one.
    public func blendMode(_ mode: BlendMode) -> some View {
        wrapped { node, _ in
            mode == .normal
                ? node
                : AroundNode(node) { node, rect, canvas in
                    let before = canvas.painter.pushBlend(mode.kind)
                    node.place(rect, &canvas)
                    canvas.painter.popBlend(before)
                }
        }
    }
    /// Accepted: input goes to what is under the pointer.
    public func allowsHitTesting(_ allows: Bool) -> some View { environment(changing: { _ in }) }
    /// Glass under the view, in the shape: what is behind shows through, softened and bent at the edge.
    public func glassEffect(_ glass: Glass = .regular, in shape: some Shape = DefaultGlassEffectShape()) -> some View {
        wrapped { node, context in GlassNode(node, glass: glass, shape: shape, mover: context.placing) }
    }
    /// Glass in a capsule.
    @_disfavoredOverload public func glassEffect(_ glass: Glass = .regular) -> some View {
        glassEffect(glass, in: Capsule())
    }
    /// Keeps its room, and is neither seen, pressed nor read out.
    /// (a view with no opacity is not placed, so nothing of it is there to find)
    public func hidden() -> some View { opacity(0) }
    public func contentTransition(_ transition: ContentTransition) -> some View { environment(changing: { _ in }) }
    /// Accepted: no scroll bars are drawn.
    public func scrollIndicators(_ visibility: ScrollIndicatorVisibility) -> some View {
        environment(changing: { _ in })
    }

    public func help(_ textKey: LocalizedStringKey) -> some View { help(textKey.key) }
    @_disfavoredOverload public func help(_ textResource: LocalizedStringResource) -> some View {
        help(textResource.key)
    }
    public func help(_ text: Text) -> some View { help(text.string) }
    @_disfavoredOverload public func help<S: StringProtocol>(_ text: S) -> some View {
        let words = String(text)
        return wrapped { node, context in
            let id = context.path + "/help"
            let placing = context.placing
            return AroundNode(node) { node, rect, canvas in
                node.place(rect, &canvas)
                canvas.region(id, placing.frame(rect)) { $0.tooltip = words }
            }
        }
    }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ text: S)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        let words = String(text)
        return ModifiedContent(
            content: self, modifier: AccessibilityAttachmentModifier(wrap: { node, _ in NamedNode(node, name: words) }))
    }
    public func keyboardShortcut(_ shortcut: KeyboardShortcut) -> some View {
        wrapped { node, _ in
            node.find(ButtonNode.self)?.shortcut = shortcut
            return node
        }
    }
    public func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> some View {
        wrapped { node, _ in
            node.find(ButtonNode.self)?.shortcut = shortcut
            return node
        }
    }
    public func tag<V: Hashable>(_ tag: V) -> some View {
        let value = AnyHashable(tag)
        return Modified(
            content: self,
            environment: {
                // (a Mac's selected sidebar row sets its words semibold)
                if $0.place == .sidebar, $0.isSelectedTag?(value) == true { $0.leastWeight = 600 }
            }, wrap: { node, _ in TagNode(node, tag: value) })
    }
    public func id<ID: Hashable>(_ id: ID) -> some View { Identified(content: self, identity: String(reflecting: id)) }
    public func selectionDisabled(_ disabled: Bool = true) -> some View {
        wrapped { node, _ in disabled ? UnselectableNode(node) : node }
    }

    public func task(_ action: @escaping @MainActor () async -> Void) -> some View {
        attached("task") { context in context.graph.startOnce(context.path, action) }
    }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping @MainActor () -> Void)
        -> some View
    {
        attached("onChange") { context in
            let before = context.graph.replace(context.path, with: value)
            if before.map({ $0 != value }) ?? initial { context.graph.afterRender.append(action) }
        }
    }
    public func onAppear(perform action: (@MainActor () -> Void)? = nil) -> some View {
        attached("onAppear") { context in context.graph.presence(context.path, appeared: action, disappeared: nil) }
    }
    public func onDisappear(perform action: (@MainActor () -> Void)? = nil) -> some View {
        attached("onDisappear") { context in context.graph.presence(context.path, appeared: nil, disappeared: action) }
    }
    public func onHover(perform action: @escaping @MainActor (Bool) -> Void) -> some View {
        wrapped { node, context in
            let id = context.path + "/hover"
            let placing = context.placing
            return AroundNode(node) { node, rect, canvas in
                canvas.region(id, placing.frame(rect)) { $0.hover = action }
                node.place(rect, &canvas)
            }
        }
    }
    public func onSubmit(_ action: @escaping @MainActor () -> Void) -> some View {
        wrapped { node, _ in
            node.find(FieldNode.self)?.submit = action
            return node
        }
    }

    public func navigationTitle(_ title: Text) -> some View { navigationTitle(title.string) }
    public func navigationTitle(_ titleKey: LocalizedStringKey) -> some View { navigationTitle(titleKey.key) }
    @_disfavoredOverload public func navigationTitle(_ titleResource: LocalizedStringResource) -> some View {
        navigationTitle(titleResource.key)
    }
    @_disfavoredOverload public func navigationTitle<S: StringProtocol>(_ title: S) -> some View {
        let words = String(title)
        // (the innermost title is resolved first, and is the window's)
        return attached("title") { context in context.pass.title = context.pass.title ?? words }
    }
    public func navigationTitle(_ title: Binding<String>) -> some View {
        attached("title") { context in context.pass.title = context.pass.title ?? title.wrappedValue }
    }
    public func navigationSplitViewColumnWidth(_ width: CGFloat) -> some View {
        navigationSplitViewColumnWidth(min: width, ideal: width, max: width)
    }
    public func navigationSplitViewColumnWidth(min: CGFloat? = nil, ideal: CGFloat, max: CGFloat? = nil) -> some View {
        wrapped { node, _ in
            ColumnWidthNode(
                node, width: .init(least: Double(min ?? ideal), ideal: Double(ideal), most: Double(max ?? ideal)))
        }
    }
    func _searchableBase(_ text: Binding<String>, _ placement: SearchFieldPlacement, _ prompt: String) -> some View {
        wrapped { node, context in
            var inner = context.child("search")
            inner.environment = EnvironmentValues()
            let field = FieldNode(title: prompt, text: text, prompt: prompt, secure: false, context: inner)
            field.searches = true
            let held = PaddingNode(PaddingNode(field, edges: .horizontal, length: 10), edges: .vertical, length: 9)
            guard context.environment.place == .sidebar else {
                return StackNode(axis: .vertical, spacing: 0, alignment: .center, children: [held, node])
            }
            context.pass.sidebarSearch = held
            return node
        }
    }
    public func searchable(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil
    ) -> some View {
        _searchableBase(text, placement, prompt?.string ?? "Search")
    }
    public func searchable(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey
    ) -> some View {
        _searchableBase(text, placement, prompt.key)
    }
    @_disfavoredOverload public func searchable(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringResource
    ) -> some View {
        _searchableBase(text, placement, prompt.key)
    }
    @_disfavoredOverload public func searchable<S: StringProtocol>(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: S
    ) -> some View {
        _searchableBase(text, placement, String(prompt))
    }

    public func sheet<Item: Identifiable, V: View>(
        item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> V
    )
        -> some View
    {
        attached("sheet") { context in
            guard let shown = item.wrappedValue else { return }
            context.present(String(reflecting: shown.id), close: { item.wrappedValue = nil }) {
                $0.single(content(shown))
            }
        }
    }
    func _alert<A: View, M: View>(
        _ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        dialog("alert", title, isPresented, actions(), message())
    }
    public func alert<A: View, M: View>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        _alert(titleKey.key, isPresented: isPresented, actions: actions, message: message)
    }
    @_disfavoredOverload public func alert<A: View, M: View>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        _alert(titleResource.key, isPresented: isPresented, actions: actions, message: message)
    }
    public func alert<A: View, M: View>(
        _ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        _alert(title.string, isPresented: isPresented, actions: actions, message: message)
    }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, M: View>(
        _ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        _alert(String(title), isPresented: isPresented, actions: actions, message: message)
    }
    public func confirmationDialog<A: View, M: View>(
        _ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        dialog("confirmation", title, isPresented, actions(), message())
    }
    private func dialog<A: View, M: View>(
        _ name: String, _ title: String, _ isPresented: Binding<Bool>, _ actions: A, _ message: M
    ) -> some View {
        attached(name) { context in
            guard isPresented.wrappedValue else { return }
            let close: @MainActor () -> Void = { isPresented.wrappedValue = false }
            context.present("panel", close: close) { inner in
                var items = inner.child("actions").items(actions)
                if items.isEmpty { items = [MenuItem(title: "OK", role: .cancel)] }
                return inner.single(AlertPanel(title: title, message: message, items: items, close: close))
            }
        }
    }
    public func contextMenu<V: View>(@ViewBuilder menuItems: () -> V) -> some View {
        let content = menuItems()
        return wrapped { node, context in
            let id = context.path + "/context"
            let items = context.child("context").items(content)
            let interaction = context.interaction
            let placing = context.placing
            return AroundNode(node) { node, rect, canvas in
                canvas.region(id, placing.frame(rect)) {
                    $0.context = { point in interaction.menu = OpenMenu(items: items, origin: point) }
                }
                node.place(rect, &canvas)
            }
        }
    }
    public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View {
        attached("fileImporter") { context in
            let asked = context.graph.storage(context.path, initial: false)
            guard isPresented.wrappedValue, !asked.value else { return }
            let interaction = context.interaction
            context.graph.afterRender.append {
                asked.value = true
                interaction.chooseFiles(allowedContentTypes, allowsMultipleSelection) { result in
                    asked.value = false
                    isPresented.wrappedValue = false
                    if let result { onCompletion(result) } else { onCancellation() }
                }
            }
        }
    }
    /// Never called: the host delivers no drags from other programs.
    public func dropDestination<T: Transferable>(
        for type: T.Type = T.self, action: @escaping @MainActor ([T], CGPoint) -> Bool,
        isTargeted: @escaping @MainActor (Bool) -> Void = { _ in }
    ) -> some View {
        environment(changing: { _ in })
    }
}

/// A view that says who it is.
protocol IdentityBearing {
    var identity: String { get }
}

/// A view that is another one, with its own state, when its id changes.
struct Identified<Content: View>: Primitive, IdentityBearing {
    let content: Content
    let identity: String
    func nodes(_ context: Context) -> [Node] {
        let name = Context.step(identity)
        return context.scrollTargets(context.holding(content, as: "id " + name), named: name)
    }
}

/// A label's look, made by the app (or the system's icon-only one).
@MainActor @preconcurrency public protocol LabelStyle {
    associatedtype Body: View
    typealias Configuration = LabelStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
    var _iconOnly: Bool { get }
}
extension LabelStyle { public var _iconOnly: Bool { false } }
public struct IconOnlyLabelStyle: LabelStyle {
    public init() {}
    public var _iconOnly: Bool { true }
    public func makeBody(configuration: Configuration) -> some View { configuration.icon }
}

/// What a label style of an app's own is given: the label's two parts, to be set out as it likes.
public struct LabelStyleConfiguration {
    public struct Title: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("title").resolve(view) }
    }
    public struct Icon: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("icon").resolve(view) }
    }
    public let title: Title
    public let icon: Icon
}
extension LabelStyle where Self == IconOnlyLabelStyle {
    public static var iconOnly: IconOnlyLabelStyle { .init() }
}

public protocol TextSelectability {
    static var allowsSelection: Bool { get }
}
extension TextSelectability where Self == EnabledTextSelectability {
    public static var enabled: EnabledTextSelectability { .init() }
}
extension TextSelectability where Self == DisabledTextSelectability {
    public static var disabled: DisabledTextSelectability { .init() }
}
public struct SearchFieldPlacement: Sendable {
    public static let automatic = SearchFieldPlacement()
    public static let sidebar = SearchFieldPlacement()
}
public struct Glass: Equatable, Sendable {
    var isClear = false
    var isIdentity = false
    var tint: Color? = nil
    var isInteractive = false
    public static let regular = Glass()
    public static let clear = Glass(isClear: true)
    public static let identity = Glass(isIdentity: true)
}

public struct ContentTransition: Sendable {
    public struct SymbolEffect: Sendable {
        public static let replace = SymbolEffect()
    }
    public init() {}
    public static func numericText() -> ContentTransition { ContentTransition() }
    public static func numericText(countsDown: Bool = false) -> ContentTransition { ContentTransition() }
    public static func symbolEffect(_ effect: SymbolEffect) -> ContentTransition { ContentTransition() }
}

/// How a view's colours are put onto those under it.
public enum BlendMode: Sendable, Hashable {
    case normal, multiply, screen, overlay, darken, lighten, colorDodge, colorBurn, softLight, hardLight, difference
    case exclusion, hue, saturation, color, luminosity, sourceAtop, destinationOver, destinationOut, plusDarker
    case plusLighter

    var kind: Painter.Blend {
        switch self {
        case .normal: .normal
        case .multiply: .multiply
        case .screen: .screen
        case .overlay: .overlay
        case .darken: .darken
        case .lighten: .lighten
        case .colorDodge: .colourDodge
        case .colorBurn: .colourBurn
        case .softLight: .softLight
        case .hardLight: .hardLight
        case .difference: .difference
        case .exclusion: .exclusion
        case .hue: .hue
        case .saturation: .saturation
        case .color: .colour
        case .luminosity: .luminosity
        case .sourceAtop: .sourceAtop
        case .destinationOver: .destinationOver
        case .destinationOut: .destinationOut
        case .plusDarker: .plusDarker
        case .plusLighter: .plusLighter
        }
    }
}
