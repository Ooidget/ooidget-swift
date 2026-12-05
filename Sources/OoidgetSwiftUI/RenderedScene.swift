/// One thing a laid-out view tree draws, in the root's design units (a clip's, in its own).
public enum DrawOp: Equatable, Sendable {
    case rect(CGRect, color: String, radius: Double, border: String?)
    case text(String, CGRect, size: Double, weight: Int, color: String)
    /// SVG path data in a 16-unit square scaled to the box, stroked.
    case path(String, CGRect, color: String, width: Double)
    /// Ops clipped to a box, their coordinates from its corner.
    case clip(CGRect, id: String, RenderedScene.Content)
}

public enum MenuItem: Equatable, Sendable {
    case choice(id: String, label: String, chosen: Bool)
    case separator
}

/// A part that takes input or tells something: where it is, and what it is.
public struct Control: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case button
        case checkbox(on: Bool)
        case field(value: String, prompt: String, size: Double, color: String)
        case menu([MenuItem])
        case hint
    }
    public let id: String
    public var kind: Kind
    public var frame: CGRect
    public var label: String
    public var tooltip: String?
}

/// What a view tree comes to at a size: drawing, controls over it, and the actions behind them.
@MainActor public struct RenderedScene {
    public struct Content: Equatable, Sendable {
        public var ops: [DrawOp] = []
        public var controls: [Control] = []
    }
    public internal(set) var content = Content()
    public internal(set) var missingSymbols: Set<String> = []
    var actions: [String: Action] = [:]
    /// What has been said so far in drawing order: lines drawn, and names of what is drawn without words.
    var words: [String] = []
    let measure: TextMeasuring

    enum Action {
        case press(@MainActor () -> Void)
        case edit(@MainActor (String) -> Void)
        case pick(@MainActor (String) -> Void)
    }

    mutating func fill(_ rect: CGRect, _ color: Color, radius: Double = 0, border: Color? = nil) {
        content.ops.append(.rect(rect, color: color.css, radius: radius, border: border?.css))
    }

    mutating func text(_ text: String, _ rect: CGRect, font: Font, color: Color) {
        content.ops.append(.text(text, rect, size: font.size, weight: font.weight, color: color.css))
        words.append(text)
    }

    mutating func path(_ data: String, _ rect: CGRect, color: Color, width: Double) {
        content.ops.append(.path(data, rect, color: color.css, width: width))
    }

    mutating func symbol(_ name: String, _ rect: CGRect, color: Color) {
        if Symbols.paths[name] == nil { missingSymbols.insert(name) }
        path(Symbols.paths[name] ?? Symbols.missing, rect, color: color, width: 1.2)
    }

    mutating func clipped(_ rect: CGRect, id: String, _ draw: (inout RenderedScene) -> Void) {
        var inner = RenderedScene(measure: measure)
        draw(&inner)
        content.ops.append(.clip(rect, id: id, inner.content))
        actions.merge(inner.actions) { $1 }
        missingSymbols.formUnion(inner.missingSymbols)
        words += inner.words
    }

    /// Every control, a clip's moved to the root's coordinates and left out when wholly outside it.
    public var controls: [Control] { Self.controls(of: content) }

    private static func controls(of content: Content) -> [Control] {
        content.controls
            + content.ops.flatMap { op -> [Control] in
                guard case .clip(let box, _, let inner) = op else { return [] }
                return controls(of: inner).compactMap { control in
                    var moved = control
                    moved.frame = control.frame.offsetBy(dx: box.minX, dy: box.minY)
                    return moved.frame.intersects(box) ? moved : nil
                }
            }
    }

    /// Every line of text drawn, in drawing order.
    public var texts: [String] { Self.texts(of: content) }

    private static func texts(of content: Content) -> [String] {
        content.ops.flatMap { op -> [String] in
            switch op {
            case .text(let line, _, _, _, _): [line]
            case .clip(_, _, let inner): texts(of: inner)
            default: []
            }
        }
    }
}

/// A node that takes input.
final class ControlNode: Wrapper {
    enum Role {
        case press(@MainActor () -> Void)
        case toggle(Bool, @MainActor () -> Void)
        case field(String, FieldNode, @MainActor (String) -> Void)
        case menu([MenuItem], @MainActor (String) -> Void)
    }
    let id: String
    let role: Role
    init(_ content: Node, id: String, kind: Role) {
        self.id = id
        role = kind
        super.init(content)
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        let before = scene.words.count
        content.place(rect, &scene)
        // (its name for a screen reader and a test: its words)
        var label = scene.words.dropFirst(before).joined(separator: " ")
        let kind: Control.Kind
        switch role {
        case .press(let action):
            kind = .button
            scene.actions[id] = .press(action)
        case .toggle(let on, let action):
            kind = .checkbox(on: on)
            scene.actions[id] = .press(action)
        case .field(let title, let field, let action):
            kind = .field(value: field.value, prompt: field.prompt, size: field.font.size, color: Color.label.css)
            label = title
            scene.actions[id] = .edit(action)
        case .menu(let items, let action):
            kind = .menu(items)
            scene.actions[id] = .pick(action)
        }
        scene.content.controls.append(Control(id: id, kind: kind, frame: rect, label: label, tooltip: nil))
    }
}

/// A tooltip or an accessible name over a part: given to the control it is, else kept as a hint of its own.
final class HintNode: Wrapper {
    let id: String
    let tooltip: String?
    let label: String?
    init(_ content: Node, id: String, tooltip: String?, label: String?) {
        self.id = id
        self.tooltip = tooltip
        self.label = label
        super.init(content)
    }
    override func place(_ rect: CGRect, _ scene: inout RenderedScene) {
        let before = scene.content.controls.count
        content.place(rect, &scene)
        if let own = scene.content.controls[before...].lastIndex(where: { $0.frame == rect }) {
            if let label { scene.content.controls[own].label = label }
            if let tooltip { scene.content.controls[own].tooltip = tooltip }
        } else {
            // (first, so that the controls inside stay over it)
            scene.content.controls.insert(
                Control(id: id, kind: .hint, frame: rect, label: label ?? "", tooltip: tooltip), at: before)
        }
    }
}
