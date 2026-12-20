import Foundation

public enum MenuStyleKind: Sendable { case automatic, button, borderlessButton }
@MainActor @preconcurrency public protocol MenuStyle {
    associatedtype Body: View
    typealias Configuration = MenuStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
    var _kind: MenuStyleKind { get }
}
public struct ButtonMenuStyle: MenuStyle {
    public init() {}
    public var _kind: MenuStyleKind { .button }
}
public struct BorderlessButtonMenuStyle: MenuStyle {
    public init() {}
    public var _kind: MenuStyleKind { .borderlessButton }
}
public struct DefaultMenuStyle: MenuStyle {
    public init() {}
    public var _kind: MenuStyleKind { .automatic }
}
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
        inner.environment = inner.environment.withFontOfControlSize
        inner.environment.place = .plain
        inner.environment.lineLimit = 1
        let button = PopupNode(
            id: context.path, label: inner.single(label), items: items, value: nil, environment: environment)
        // (a borderless menu, or a button menu in the plain or borderless style: the label is the whole control. The
        // button style alone says nothing of a menu: a list, say, gives it to all it holds.)
        button.bare =
            environment.menuStyle == .borderlessButton
            || (environment.menuStyle == .button && [.plain, .borderless].contains(environment.buttonStyle._kind))
        // (a plain button has no room for an indicator, unless one is asked for)
        let plain = environment.menuStyle == .button && environment.buttonStyle._kind == .plain
        button.showsIndicator =
            environment.menuIndicator == .visible || (environment.menuIndicator != .hidden && !plain)
        button.mover = context.placing
        return [environment.place == .toolbar ? OwnCapsuleNode(button) : button]
    }
}
extension Menu where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleResource, systemImage: systemImage) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, systemImage: String, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleResource, systemImage: systemImage) }
    }
}
extension Menu where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { Text(titleResource) }
    }
    public init(
        _ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    ) {
        self.init(content: content) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    ) {
        self.init(content: content) { Text(title) }
    }
}
extension Menu {
    public init(
        @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content, label: label)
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
    /// What moves it: its words are laid out for where it is going, not cut on the way.
    var mover: Mover?
    override var children: [Node] { [label] }
    private var toolbar: Bool { environment.place == .toolbar }

    /// In a form only the indicator has a fill, a round one; what the control takes is the same.
    private var inForm: Bool { environment.inForm && !bare && !toolbar }

    /// The room at the label's leading side, and after it with and without the indicator.
    private var sides: (leading: Double, indicated: Double, plain: Double) {
        if bare { return (showsIndicator ? 3 : 0, indicator.room, 0) }
        if toolbar { return (7, 19, 7) }
        let side = environment.controlSize.side
        return (side, indicator.room, side)
    }
    /// What the indicator takes after the label, how far from the end its middle is, and how large it is for a regular
    /// control's.
    private var indicator: (room: Double, middle: Double, scale: Double) {
        if bare { return (16.5, 9.5, environment.controlSize == .mini ? 0.8 : 0.95) }
        return switch environment.controlSize {
        case .mini: (23.5, 9.5, 0.8)
        case .small: (29.5, 11.75, 0.8)
        case .regular: (35.5, 13.5, 1)
        case .large: (41.5, 15.5, 1.25)
        case .extraLarge: (51.5, 18.5, 1.25)
        }
    }
    private var trailing: Double { showsIndicator ? sides.indicated : sides.plain }

    /// The label's ideal size, or what is left of it in a control with less room than that.
    private func labelSize(in width: Double?, _ measure: TextMeasuring) -> CGSize {
        let ideal = label.size(Proposal(width: nil, height: nil), measure)
        guard let width, !toolbar else { return ideal }
        let room = max(0, width - sides.leading - trailing)
        return room > Double(ideal.width) - 0.01 ? ideal : label.size(Proposal(width: room, height: nil), measure)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = labelSize(in: proposal.width, measure)
        let height = bare ? Double(inner.height) : toolbar ? 28 : environment.controlSize.height
        // (one whose words are cut takes all it is offered)
        let wanted = Double(label.size(Proposal(width: nil, height: nil), measure).width) + sides.leading + trailing
        let offered = toolbar ? nil : proposal.width
        let width = offered.map { max(min(wanted, $0), sides.leading + trailing) } ?? wanted
        return CGSize(width: width, height: height)
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = labelSize(in: Double(size.width), measure)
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
            // (flat, as a bordered button)
            let dot = CGSize(width: Double(rect.height) - 4, height: min(Double(rect.height), 20))
            let (x, y) = (Double(rect.maxX) - indicator.middle, Double(rect.midY))
            let filled =
                inForm
                ? CGRect(x: x - dot.width / 2, y: y - dot.height / 2, width: dot.width, height: dot.height) : rect
            if inForm, !showsIndicator { return }
            canvas.fill(
                filled, canvas.borderedFill,
                radius: inForm ? Double(dot.width) / 2 : environment.controlSize.corner(Double(rect.height)),
                continuous: !inForm)
        }
    }

    /// Down for a menu; up and down for a pop-up with a value, but in a toolbar.
    private func drawIndicator(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.painter.beginItem()
        defer { canvas.painter.endItem() }
        let y = Double(rect.midY)
        if toolbar {
            let centre = CGPoint(x: Double(rect.maxX) - 12, y: y)
            return canvas.chevron(centre, up: false, half: 3, rise: 3, canvas.rgba(.secondary), width: 1.3)
        }
        let (_, middle, scale) = indicator
        let x = Double(rect.maxX) - middle
        for (up, shift) in value == nil || bare ? [(false, 0.2)] : [(true, -2.9), (false, 3.1)] {
            canvas.chevron(
                CGPoint(x: x, y: y + shift * scale), up: up, half: 2.95 * scale, rise: 2.6 * scale,
                canvas.rgba(.primary), width: 1.7 * min(scale, 1))
        }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let size = labelSize(in: Double(rect.width), canvas.measure)
        let rect = mover?.frame(rect) ?? rect
        let dimmed = !toolbar && !environment.isEnabled
        if dimmed { canvas.painter.pushOpacity(0.4) }
        if !bare { drawChrome(rect, &canvas) }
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

public struct Picker<Label: View, SelectionValue: Hashable, Content: View>: View {
    let label: Label
    let selection: Binding<SelectionValue>
    let content: Content

    public var body: some View {
        PickerRenderer(label: label, selection: selection, content: content)
    }
}

/// Draws a picker: as the control its style asks for, with its label.
struct PickerRenderer<Label: View, SelectionValue: Hashable, Content: View>: Primitive {
    let label: Label
    let selection: Binding<SelectionValue>
    let content: Content

    func nodes(_ context: Context) -> [Node] {
        let collects = context.environment.collectsItems
        let inner = context.child("content").with {
            $0 = $0.withFontOfControlSize
            $0.collectsItems = false
            $0.elementsTagViews = $0.segmentedPickers || $0.inlinePickers || collects
            // (macOS sets a toolbar's segment titles in the medium weight)
            if $0.segmentedPickers && $0.place == .toolbar { $0.font = $0.font ?? Font.body.weight(.medium) }
        }
        let parts = inner.resolve(content)
        let selection = selection
        let named = context.child("label").with { $0.collectsItems = false }.resolve(label)
        let title = named.map(\.words).filter { !$0.isEmpty }.joined(separator: " ")
        let untitled = named.isEmpty
        if collects { return menuNodes(options(parts, context.environment), title: title, context.environment) }
        if context.environment.segmentedPickers {
            var own = context.environment
            own.place = own.place == .toolbar ? .toolbar : .plain
            // (the selected one's words lie on the accent)
            let lit =
                own.place == .toolbar
                ? parts : inner.with { $0.foreground = AnyShapeStyle(Color.white) }.resolve(content)
            let segments = zip(segments(parts), segments(lit)).map { $0.selected ? $1 : $0 }
            let control = SegmentedNode(id: context.path, title: title, segments: segments, environment: own)
            return labelled(MovedNode(control, context.placing), title: title, untitled: untitled, context.environment)
        }
        if context.environment.inlinePickers, context.environment.place != .toolbar {
            var inner = context.environment
            inner.place = .plain
            let control = RadioNode(
                id: context.path, options: segments(parts), sideBySide: context.environment.inForm,
                environment: inner)
            control.mover = context.placing
            return labelled(
                control, title: title, untitled: untitled, context.environment, byFirstOption: true)
        }
        let items = options(parts, context.environment)
        let value = items.first { $0.selected }?.title ?? ""
        var own = context.environment.withFontOfControlSize
        own.lineLimit = 1
        let shown = TextNode(spans: [Span(text: value)], environment: own)
        let popup = PopupNode(
            id: context.path, label: NamedNode(shown, name: value), items: items, value: value,
            environment: context.environment)
        popup.mover = context.placing
        return labelled(popup, title: title, untitled: untitled, context.environment)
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
    private func labelled(
        _ control: Node, title: String, untitled: Bool, _ environment: EnvironmentValues, byFirstOption: Bool = false
    ) -> [Node] {
        if environment.place == .toolbar { return [OwnCapsuleNode(control)] }
        if environment.labelsHidden { return [control] }
        // (a label of nothing is no title; an empty title is one, with its line)
        if untitled, environment.place != .form { return [control] }
        // (a radio group's title alone is of the control's size)
        let name = TextNode(
            spans: [Span(text: title)], environment: byFirstOption ? environment : environment.withoutFontOfControlSize)
        if environment.place == .form {
            let none = StackNode(axis: .vertical, spacing: 0, alignment: .center, children: [])
            return [LabeledNode(label: untitled ? none : name, content: control, inForm: true)]
        }
        if environment.formColumns { return [ColumnRowNode(label: name, control: control)] }
        // (in a list's row the title leads and the control trails)
        if environment.place == .list || environment.place == .sidebar, !byFirstOption {
            return [LabeledNode(label: name, content: control)]
        }
        let alignment = Alignment(horizontal: .center, vertical: byFirstOption ? .firstTextBaseline : .center)
        return [StackNode(axis: .horizontal, spacing: 8, alignment: alignment, children: [name, control])]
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
