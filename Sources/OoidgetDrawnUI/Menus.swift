import Foundation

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
        if context.environment.collectsItems {
            // (a menu inside a menu: its items follow, each under the menu's name)
            let name = context.child("name").with { $0.collectsItems = false }.single(label).words
            return items.map { item in
                var named = item
                if !named.isDivider { named.title = "\(name) ▸ \(item.title)" }
                return ItemNode(named)
            }
        }
        var inner = context.child("label")
        inner.environment.place = .plain
        let button = PopupNode(
            id: context.path, label: inner.single(label), items: items, value: nil, environment: context.environment)
        return [context.environment.place == .toolbar ? OwnCapsuleNode(button) : button]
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
    override var children: [Node] { [label] }
    private var toolbar: Bool { environment.place == .toolbar }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = label.size(Proposal(width: nil, height: nil), measure)
        return CGSize(width: Double(inner.width) + (toolbar ? 28 : 34), height: toolbar ? 28 : 24)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let hovered = canvas.interaction.hovered.contains(id)
        if toolbar {
            if hovered { canvas.fill(rect, canvas.pick((0x000000, 0.06), (0xffffff, 0.08)), radius: 14) }
        } else {
            canvas.shadow(rect, radius: 6, alpha: 0.16, blur: 2, y: 0.5)
            canvas.fill(rect, canvas.pick((0xffffff, 1), (0x626262, 1)), radius: 6)
        }
        let size = label.size(Proposal(width: nil, height: nil), canvas.measure)
        label.place(
            CGRect(
                x: Double(rect.minX) + (toolbar ? 7 : 10), y: Double(rect.midY - size.height / 2),
                width: Double(size.width), height: Double(size.height)), &canvas)
        let x = Double(rect.maxX) - (toolbar ? 13 : 14)
        let ink = canvas.rgba(.secondary)
        let y = Double(rect.midY)
        for direction in toolbar ? [1.0] : [-1.0, 1.0] {
            let base = toolbar ? y - 1.5 : y + direction * 2
            canvas.line(from: CGPoint(x: x - 3, y: base), to: CGPoint(x: x, y: base + direction * 3), ink, width: 1.3)
            canvas.line(from: CGPoint(x: x, y: base + direction * 3), to: CGPoint(x: x + 3, y: base), ink, width: 1.3)
        }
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
        let parts = context.child("content").with {
            $0.collectsItems = false
            $0.elementsTagViews = $0.segmentedPickers
            // (macOS sets a toolbar's segment titles in the medium weight)
            if $0.segmentedPickers && $0.place == .toolbar { $0.font = $0.font ?? Font.body.weight(.medium) }
        }.resolve(content)
        let selection = selection
        let title = labelView.map { context.child("label").with { $0.collectsItems = false }.single($0).words } ?? title
        if context.environment.segmentedPickers {
            var inner = context.environment
            inner.place = inner.place == .toolbar ? .toolbar : .plain
            let control = SegmentedNode(id: context.path, title: title, segments: segments(parts), environment: inner)
            return labelled(control, title: title, context.environment)
        }
        let items: [MenuItem] = parts.compactMap { part in
            if part.find(DividerNode.self) != nil { return MenuItem() }
            guard let tagged = part.find(TagNode.self), let value = tagged.tag.base as? SelectionValue else {
                return nil
            }
            return MenuItem(
                title: part.words, selected: value == selection.wrappedValue, action: { selection.wrappedValue = value }
            )
        }
        let value = items.first { $0.selected }?.title ?? ""
        let shown = TextNode(spans: [Span(text: value)], environment: context.environment)
        let popup = PopupNode(
            id: context.path, label: NamedNode(shown, name: value), items: items, value: value,
            environment: context.environment)
        return labelled(popup, title: title, context.environment)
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
