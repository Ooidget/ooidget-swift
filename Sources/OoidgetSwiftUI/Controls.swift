public protocol PrimitiveButtonStyle { var _kind: ButtonKind { get } }
public enum ButtonKind: Sendable { case bordered, prominent, borderless }
public struct BorderlessButtonStyle: PrimitiveButtonStyle { public var _kind: ButtonKind { .borderless } }
extension PrimitiveButtonStyle where Self == BorderlessButtonStyle {
    public static var borderless: BorderlessButtonStyle { .init() }
}

public protocol ToggleStyle { var _kind: ToggleKind { get } }
public enum ToggleKind: Sendable { case checkbox, button }
public struct ButtonToggleStyle: ToggleStyle { public var _kind: ToggleKind { .button } }
public struct CheckboxToggleStyle: ToggleStyle { public var _kind: ToggleKind { .checkbox } }
extension ToggleStyle where Self == ButtonToggleStyle {
    public static var button: ButtonToggleStyle { .init() }
}
extension ToggleStyle where Self == CheckboxToggleStyle {
    public static var checkbox: CheckboxToggleStyle { .init() }
}

public protocol LabelStyle { var _iconOnly: Bool { get } }
public struct IconOnlyLabelStyle: LabelStyle { public var _iconOnly: Bool { true } }
extension LabelStyle where Self == IconOnlyLabelStyle {
    public static var iconOnly: IconOnlyLabelStyle { .init() }
}

public protocol TextFieldStyle { var _plain: Bool { get } }
public struct PlainTextFieldStyle: TextFieldStyle { public var _plain: Bool { true } }
extension TextFieldStyle where Self == PlainTextFieldStyle {
    public static var plain: PlainTextFieldStyle { .init() }
}

public protocol ListStyle {}
public struct InsetListStyle: ListStyle {}
extension ListStyle where Self == InsetListStyle {
    public static var inset: InsetListStyle { .init() }
}

public struct KeyboardShortcut: Sendable {
    public static let defaultAction = KeyboardShortcut()
}

public struct Button<Label: View>: Primitive {
    let action: @MainActor () -> Void
    let label: Label

    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    func nodes(_ context: Context) -> [Node] {
        let kind = context.environment.buttonStyle
        var content = context.with {
            $0.stackAxis = nil
            if $0.foreground == nil, kind == .borderless { $0.foreground = AnyShapeStyle(.secondary) }
        }.child("label").single(label)
        if kind != .borderless { content = chrome(content, filled: kind == .prominent) }
        return [ControlNode(content, id: context.path, kind: .press(action))]
    }
}

/// A bordered control's face.
@MainActor func chrome(_ content: Node, filled: Bool) -> Node {
    let padded = PaddingNode(PaddingNode(content, edges: .horizontal, length: 10), edges: .vertical, length: 3)
    return BackgroundNode(padded, color: filled ? .accentColor : .controlBackground, radius: 5)
}

extension Button where Label == Text {
    public init<S: StringProtocol>(_ title: S, action: @escaping @MainActor () -> Void) {
        self.init(action: action) { Text(title) }
    }
}

extension Button where Label == OoidgetSwiftUI.Label<Text, Image> {
    public init<S: StringProtocol>(_ title: S, systemImage: String, action: @escaping @MainActor () -> Void) {
        self.init(action: action) { OoidgetSwiftUI.Label(title, systemImage: systemImage) }
    }
}

public struct Toggle<Label: View>: Primitive {
    @Binding var isOn: Bool
    let label: Label

    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        _isOn = isOn
        self.label = label()
    }

    func nodes(_ context: Context) -> [Node] {
        let on = isOn
        let isOn = $isOn
        let button = context.environment.toggleStyle == .button
        let inner = context.with { $0.stackAxis = nil }.child("label")
        let content: Node
        if button {
            let tinted = inner.with { if on { $0.foreground = AnyShapeStyle(.white) } }.single(label)
            content = chrome(tinted, filled: on)
        } else {
            content = StackNode(
                axis: .horizontal, spacing: 6, alignment: .center,
                children: [CheckboxNode(on: on), inner.single(label)])
        }
        return [ControlNode(content, id: context.path, kind: .toggle(on) { isOn.wrappedValue.toggle() })]
    }
}

final class CheckboxNode: Node {
    let on: Bool
    init(on: Bool) { self.on = on }
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { CGSize(width: 14, height: 14) }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        scene.fill(rect, on ? .accentColor : .controlBackground, radius: 3.5, border: on ? nil : .tertiaryLabel)
        if on { scene.path("M4 8.3l2.7 2.7L12 5.3", rect.insetBy(dx: 0, dy: 0), color: .white, width: 1.8) }
    }
}

public struct TextField<Label: View>: Primitive {
    @Binding var text: String
    let title: String
    let prompt: Text?

    func nodes(_ context: Context) -> [Node] {
        let binding = $text
        let font = context.environment.font ?? .body
        let field = FieldNode(value: text, prompt: prompt?.string ?? title, font: font)
        let content: Node =
            context.environment.plainTextFields
            ? field : BackgroundNode(PaddingNode(field, edges: .all, length: 4), color: .controlBackground, radius: 5)
        return [ControlNode(content, id: context.path, kind: .field(title, field) { binding.wrappedValue = $0 })]
    }
}

extension TextField where Label == Text {
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text? = nil) {
        _text = text
        self.title = String(title)
        self.prompt = prompt
    }
}

/// An editable line: as wide as it is offered. The host draws and edits it.
final class FieldNode: Node {
    let value: String
    let prompt: String
    let font: Font
    init(value: String, prompt: String, font: Font) {
        self.value = value
        self.prompt = prompt
        self.font = font
    }
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let ideal = measure.width(value.isEmpty ? prompt : value, size: font.size, weight: font.weight).rounded(.up)
        return CGSize(width: proposal.width ?? ideal, height: (font.size * LineMetrics.height).rounded(.up))
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { font.size * LineMetrics.baseline }
}

/// A choice in a menu: its words and the value choosing it gives.
final class TagNode: Wrapper {
    let tag: AnyHashable
    init(_ content: Node, tag: AnyHashable) {
        self.tag = tag
        super.init(content)
    }
}

/// A pop-up button: the chosen item, and the host's menu of all of them.
public struct Picker<Label: View, SelectionValue: Hashable, Content: View>: Primitive {
    @Binding var selection: SelectionValue
    let label: Label
    let content: Content

    func nodes(_ context: Context) -> [Node] {
        let inner = context.child("items").with { $0.stackAxis = nil }
        var items: [MenuItem] = []
        // (by the value's own name, not its place: a menu left open while the choices change still picks what it says)
        var values: [String: AnyHashable] = [:]
        var title = ""
        for node in inner.resolve(content) {
            guard let tagged = node as? TagNode, let text = tagged.content as? TextNode else {
                if node is DividerNode { items.append(.separator) }
                continue
            }
            let chosen = tagged.tag == AnyHashable(selection)
            if chosen { title = text.string }
            let id = String(reflecting: tagged.tag.base)
            items.append(.choice(id: id, label: text.string, chosen: chosen))
            values[id] = tagged.tag
        }
        let binding = $selection
        let words = context.child("title").single(Text(title + "  ⌄"))
        var face: Node = chrome(words, filled: false)
        if !context.environment.labelsHidden {
            face = StackNode(
                axis: .horizontal, spacing: 6, alignment: .center,
                children: [context.child("label").single(label), face])
        }
        let pick: @MainActor (String) -> Void = { id in
            guard let value = values[id]?.base as? SelectionValue else { return }
            binding.wrappedValue = value
        }
        return [ControlNode(face, id: context.path, kind: .menu(items, pick))]
    }
}

extension Picker where Label == Text {
    public init<S: StringProtocol>(_ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content)
    {
        _selection = selection
        label = Text(title)
        self.content = content()
    }
}

/// Rows one under another, clipped to the list's box. It does not scroll yet.
public struct List<Content: View>: Primitive {
    let content: Content
    func nodes(_ context: Context) -> [Node] {
        let rows = context.with { $0.stackAxis = .vertical }.child("rows").resolve(content)
        return [ListNode(rows: rows, alternating: context.environment.alternatingRows, id: context.path)]
    }
}

extension List {
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, @ViewBuilder row: @escaping (Data.Element) -> Row
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, Row> {
        content = ForEach(data, content: row)
    }
}

final class ListNode: Node {
    let rows: [Node]
    let alternating: Bool
    let id: String
    init(rows: [Node], alternating: Bool, id: String) {
        self.rows = rows.map {
            PaddingNode(PaddingNode($0, edges: .horizontal, length: 14), edges: .vertical, length: 3)
        }
        self.alternating = alternating
        self.id = id
    }
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        func length(_ offered: Double?) -> Double { offered.map { $0.isFinite ? $0 : .infinity } ?? 100 }
        return CGSize(width: length(proposal.width), height: length(proposal.height))
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        scene.clipped(rect, id: id) { inner in
            inner.fill(CGRect(origin: .zero, size: rect.size), .controlBackground)
            var y = 0.0
            for (index, row) in rows.enumerated() where y < Double(rect.height) {
                let height = Double(row.size(Proposal(width: Double(rect.width), height: nil), inner.measure).height)
                let box = CGRect(x: 0, y: y, width: Double(rect.width), height: height)
                if alternating, index % 2 == 1 { inner.fill(box, .alternateRow) }
                let leading = FrameNode(
                    row, width: .init(fixed: Double(rect.width)), height: .init(fixed: height), alignment: .leading)
                leading.place(box, &inner)
                y += height
            }
        }
    }
}
