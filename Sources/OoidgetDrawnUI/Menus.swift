import Foundation

public enum MenuStyleKind: Sendable { case automatic, button, borderlessButton }
public protocol MenuStyle { var _kind: MenuStyleKind { get } }
public struct ButtonMenuStyle: MenuStyle { public var _kind: MenuStyleKind { .button } }
public struct BorderlessButtonMenuStyle: MenuStyle { public var _kind: MenuStyleKind { .borderlessButton } }
public struct DefaultMenuStyle: MenuStyle { public var _kind: MenuStyleKind { .automatic } }
extension MenuStyle where Self == ButtonMenuStyle { public static var button: ButtonMenuStyle { .init() } }
extension MenuStyle where Self == BorderlessButtonMenuStyle {
    public static var borderlessButton: BorderlessButtonMenuStyle { .init() }
}
extension MenuStyle where Self == DefaultMenuStyle { public static var automatic: DefaultMenuStyle { .init() } }

extension View {
    public func menuStyle<S: MenuStyle>(_ style: S) -> some View {
        environment(changing: { $0.menuStyle = style._kind })
    }
    public func menuIndicator(_ visibility: Visibility) -> some View {
        environment(changing: { $0.menuIndicator = visibility })
    }
}

/// A button that opens a menu of its contents' buttons.
public struct Menu<Label: View, Content: View>: Primitive {
    let label: Label
    let content: Content
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let items = context.child("items").items(content)
        let environment = context.environment
        if environment.collectsItems {
            let name = context.child("name").with { $0.collectsItems = false }.single(label).words
            let enabled = environment.isEnabled && !items.isEmpty
            return [ItemNode(MenuItem(title: name, enabled: enabled, submenu: items))]
        }
        var inner = context.child("label")
        inner.environment.place = .plain
        let button = PopupNode(
            id: context.path, label: inner.single(label), items: items, value: nil, environment: environment)
        // (a borderless menu, or a button menu in the plain or borderless style: the label is the whole control. The
        // button style alone says nothing of a menu: a list, say, gives it to all it holds.)
        button.bare =
            environment.menuStyle == .borderlessButton
            || (environment.menuStyle == .button && [.plain, .borderless].contains(environment.buttonStyle._kind))
        button.showsIndicator = environment.menuIndicator != .hidden
        let moved = MovedNode(button, context.placing)
        return [environment.place == .toolbar ? OwnCapsuleNode(moved) : moved]
    }
}
extension Menu where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init<S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
}

/// A menu's button: a pop-up (with its value) or a pull-down.
final class PopupNode: Node {
    let id: String
    let label: Node
    let items: [MenuItem]
    let value: String?
    let environment: EnvironmentValues
    init(id: String, label: Node, items: [MenuItem], value: String?, environment: EnvironmentValues) {
        self.id = id
        self.label = label
        self.items = items
        self.value = value
        self.environment = environment
    }
    /// No chrome around the label.
    var bare = false
    var showsIndicator = true
    override var children: [Node] { [label] }
    private var toolbar: Bool { environment.place == .toolbar }

    /// The room at the label's leading side, and after it with and without the indicator.
    private var sides: (leading: Double, indicated: Double, plain: Double) {
        if bare { return (0, 12, 0) }
        return toolbar ? (7, 19, 7) : (10, 24, 10)
    }
    private var trailing: Double { showsIndicator ? sides.indicated : sides.plain }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = label.size(Proposal(width: nil, height: nil), measure)
        let height = bare ? Double(inner.height) : toolbar ? 28 : 24
        return CGSize(width: Double(inner.width) + sides.leading + trailing, height: height)
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        guard bare else { return super.baseline(size, measure) }
        let inner = label.size(Proposal(width: nil, height: nil), measure)
        return Double(size.height - inner.height) / 2 + label.baseline(inner, measure)
    }

    private func drawChrome(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.painter.beginItem()
        defer { canvas.painter.endItem() }
        if toolbar {
            if canvas.interaction.hovered.contains(id) {
                canvas.fill(rect, canvas.pick((0x000000, 0.06), (0xffffff, 0.08)), radius: 14)
            }
        } else {
            canvas.shadow(rect, radius: 6, alpha: 0.16, blur: 2, y: 0.5)
            canvas.fill(rect, canvas.pick((0xffffff, 1), (0x626262, 1)), radius: 6)
        }
    }

    /// Down for a menu in a toolbar or with no chrome; up and down for a bordered pop-up.
    private func drawIndicator(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.painter.beginItem()
        defer { canvas.painter.endItem() }
        let single = bare || toolbar
        let x = Double(rect.maxX) - (bare ? 4 : toolbar ? 12 : 14)
        let ink = canvas.rgba(.secondary)
        let y = Double(rect.midY)
        for direction in single ? [1.0] : [-1.0, 1.0] {
            let base = single ? y - 1.5 : y + direction * 2
            canvas.line(from: CGPoint(x: x - 3, y: base), to: CGPoint(x: x, y: base + direction * 3), ink, width: 1.3)
            canvas.line(from: CGPoint(x: x, y: base + direction * 3), to: CGPoint(x: x + 3, y: base), ink, width: 1.3)
        }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let dimmed = bare && !environment.isEnabled
        if dimmed { canvas.painter.pushOpacity(0.4) }
        if !bare { drawChrome(rect, &canvas) }
        let size = label.size(Proposal(width: nil, height: nil), canvas.measure)
        label.place(
            CGRect(
                x: Double(rect.minX) + sides.leading, y: Double(rect.midY - size.height / 2),
                width: Double(size.width), height: Double(size.height)), &canvas)
        if showsIndicator { drawIndicator(rect, &canvas) }
        if dimmed { canvas.painter.popOpacity() }
        let interaction = canvas.interaction
        let items = items
        let origin = CGPoint(x: rect.minX, y: rect.maxY + 4)
        canvas.region(id, rect) {
            if environment.isEnabled { $0.press = { interaction.menu = OpenMenu(items: items, origin: origin) } }
        }
        canvas.element("popup", label.words, rect, value: value ?? "", enabled: environment.isEnabled)
    }
}

public struct Picker<SelectionValue: Hashable, Content: View>: Primitive {
    let title: String
    let selection: Binding<SelectionValue>
    let content: Content
    /// A label made of views, whose words stand for the title.
    var labelView: AnyView?
    public init<L: View>(
        selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> L
    ) {
        title = ""
        self.selection = selection
        self.content = content()
        labelView = AnyView(label())
    }
    public init<S: StringProtocol>(_ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content)
    {
        self.title = String(title)
        self.selection = selection
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let collects = context.environment.collectsItems
        let parts = context.child("content").with {
            $0.collectsItems = false
            $0.elementsTagViews = $0.segmentedPickers || collects
            // (macOS sets a toolbar's segment titles in the medium weight)
            if $0.segmentedPickers && $0.place == .toolbar { $0.font = $0.font ?? Font.body.weight(.medium) }
        }.resolve(content)
        let selection = selection
        let title = labelView.map { context.child("label").with { $0.collectsItems = false }.single($0).words } ?? title
        if collects { return menuNodes(options(parts, context.environment), title: title, context.environment) }
        if context.environment.segmentedPickers {
            var inner = context.environment
            inner.place = inner.place == .toolbar ? .toolbar : .plain
            let control = SegmentedNode(id: context.path, title: title, segments: segments(parts), environment: inner)
            return labelled(MovedNode(control, context.placing), title: title, context.environment)
        }
        let items = options(parts, context.environment)
        let value = items.first { $0.selected }?.title ?? ""
        let shown = TextNode(spans: [Span(text: value)], environment: context.environment)
        let popup = PopupNode(
            id: context.path, label: NamedNode(shown, name: value), items: items, value: value,
            environment: context.environment)
        return labelled(MovedNode(popup, context.placing), title: title, context.environment)
    }

    /// The value a part of the content stands for: a tag of its own goes before the one its `ForEach` gave.
    func value(of part: Node) -> SelectionValue? {
        (part.find(TagNode.self)?.tag ?? part.find(ElementTagNode.self)?.tag)?.base as? SelectionValue
    }

    /// The content as a menu's items, the selected one checked.
    private func options(_ parts: [Node], _ environment: EnvironmentValues) -> [MenuItem] {
        let selection = selection
        return parts.compactMap { part in
            if part.find(DividerNode.self) != nil { return MenuItem() }
            guard let value = value(of: part) else { return nil }
            return MenuItem(
                title: part.words, selected: value == selection.wrappedValue,
                enabled: environment.isEnabled && part.find(UnselectableNode.self) == nil,
                action: { selection.wrappedValue = value })
        }
    }

    /// A picker among a menu's contents, as macOS has it: its options set apart under its title in the inline and
    /// radio group styles, else a submenu.
    private func menuNodes(_ options: [MenuItem], title: String, _ environment: EnvironmentValues) -> [Node] {
        if !environment.inlinePickers {
            return [ItemNode(MenuItem(title: title, enabled: environment.isEnabled, submenu: options))]
        }
        let header = environment.labelsHidden || title.isEmpty ? [] : [MenuItem(title: title, isHeader: true)]
        return ([MenuItem()] + header + options + [MenuItem()]).map { ItemNode($0) }
    }

    /// The control with its title beside it. A toolbar shows no label beside a picker, and gives it glass of its own.
    private func labelled(_ control: Node, title: String, _ environment: EnvironmentValues) -> [Node] {
        if environment.place == .toolbar { return [OwnCapsuleNode(control)] }
        if environment.labelsHidden { return [control] }
        let name = TextNode(spans: [Span(text: title)], environment: environment)
        return [StackNode(axis: .horizontal, spacing: 8, alignment: .center, children: [name, control])]
    }
}

/// A view with the value it stands for in a picker or a list.
final class TagNode: Wrapper {
    let tag: AnyHashable
    init(_ content: Node, tag: AnyHashable) {
        self.tag = tag
        super.init(content)
    }
}
