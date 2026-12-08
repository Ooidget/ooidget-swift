public import Foundation

public enum ButtonRole: Sendable { case destructive, cancel }

public struct KeyboardShortcut: Sendable, Equatable {
    let key: Int
    /// What is held with it; none for Return and Escape as dialogs have them.
    var modifiers = EventModifiers()
    public static let defaultAction = KeyboardShortcut(key: VirtualKey.enter)
    public static let cancelAction = KeyboardShortcut(key: VirtualKey.escape)
}

/// The buttons the system draws.
public enum ButtonKind: Sendable { case automatic, bordered, prominent, borderless, plain }

public protocol PrimitiveButtonStyle { var _kind: ButtonKind { get } }
public struct DefaultButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .automatic }
}
public struct BorderedButtonStyle: PrimitiveButtonStyle { public var _kind: ButtonKind { .bordered } }
public struct BorderedProminentButtonStyle: PrimitiveButtonStyle { public var _kind: ButtonKind { .prominent } }
public struct BorderlessButtonStyle: PrimitiveButtonStyle { public var _kind: ButtonKind { .borderless } }
public struct PlainButtonStyle: PrimitiveButtonStyle { public var _kind: ButtonKind { .plain } }
extension PrimitiveButtonStyle where Self == BorderedButtonStyle {
    public static var bordered: BorderedButtonStyle { .init() }
}
extension PrimitiveButtonStyle where Self == BorderedProminentButtonStyle {
    public static var borderedProminent: BorderedProminentButtonStyle { .init() }
}
extension PrimitiveButtonStyle where Self == BorderlessButtonStyle {
    public static var borderless: BorderlessButtonStyle { .init() }
}
extension PrimitiveButtonStyle where Self == PlainButtonStyle {
    public static var plain: PlainButtonStyle { .init() }
}

/// What a button style of an app's own is given.
public struct ButtonStyleConfiguration {
    public struct Label: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public let label: Label
    public let isPressed: Bool
    public let role: ButtonRole?
}

/// A button's look, made by the app.
@MainActor @preconcurrency public protocol ButtonStyle {
    associatedtype Body: View
    typealias Configuration = ButtonStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct Button<Label: View>: Primitive {
    let action: @MainActor () -> Void
    let label: Label
    var role: ButtonRole?

    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }
    public init(role: ButtonRole?, action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {
        self.init(action: action, label: label)
        self.role = role
    }

    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        if environment.collectsItems {
            let words = context.child("label").with { $0.collectsItems = false }.single(label).words
            return [ItemNode(MenuItem(title: words, role: role, enabled: environment.isEnabled, action: action))]
        }
        let id = context.path
        let interaction = context.interaction
        let pressed = interaction.pressed == id && interaction.hovered.contains(id)
        var run = action
        if !environment.isEnabled { run = {} }
        if let style = environment.customButtonStyle {
            let node = styled(style, pressed: pressed, context)
            return [ButtonNode(id: id, label: node, chrome: .custom, role: role, environment: environment, action: run)]
        }
        let chrome = chrome(in: environment)
        let content = labelContext(context, chrome: chrome)
        return [
            ButtonNode(
                id: id, label: content.single(label), chrome: chrome, role: role, environment: environment, action: run,
                prominentContent: { content.with { $0.foreground = AnyShapeStyle(Color.white) }.single(label) })
        ]
    }

    private func chrome(in environment: EnvironmentValues) -> ButtonChrome {
        switch environment.buttonStyle._kind {
        case .bordered: .bordered
        case .prominent: .prominent
        case .borderless: .borderless
        case .plain: .plain
        case .automatic: environment.place == .toolbar ? .toolbar : .bordered
        }
    }

    /// Where the label is resolved: in the colour and form its chrome and role give it.
    private func labelContext(_ context: Context, chrome: ButtonChrome) -> Context {
        let environment = context.environment
        var content = context.child("label")
        content.environment.place = .plain
        content.environment.iconOnlyLabels = environment.iconOnlyLabels || environment.place == .toolbar
        if role == .destructive, chrome != .borderless { content.environment.foreground = AnyShapeStyle(Color.red) }
        if chrome == .borderless, environment.foreground == nil {
            content.environment.foreground = AnyShapeStyle(role == .destructive ? Color.red : Color.secondary)
        }
        return content
    }

    private func styled<S: ButtonStyle>(_ style: S, pressed: Bool, _ context: Context) -> Node {
        let configuration = ButtonStyleConfiguration(label: .init(view: AnyView(label)), isPressed: pressed, role: role)
        var own = context.child("style")
        own.environment.customButtonStyle = nil
        context.link(style, own)
        return own.single(style.makeBody(configuration: configuration))
    }
}

extension Button where Label == Text {
    public init<S: StringProtocol>(_ title: S, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) {
        self.init(role: role, action: action) { Text(title) }
    }
}
extension Button where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
}

enum ButtonChrome { case bordered, prominent, borderless, plain, toolbar, custom }

/// A button: its label in its chrome, and the region that presses it. The one Return presses is drawn prominent.
final class ButtonNode: Node {
    let id: String
    let label: Node
    let chrome: ButtonChrome
    let role: ButtonRole?
    let environment: EnvironmentValues
    let action: @MainActor () -> Void
    var shortcut: KeyboardShortcut?
    private let prominentContent: (@MainActor () -> Node)?
    private lazy var inverted = prominentContent?()

    init(
        id: String, label: Node, chrome: ButtonChrome, role: ButtonRole?, environment: EnvironmentValues,
        action: @escaping @MainActor () -> Void, prominentContent: (@MainActor () -> Node)? = nil
    ) {
        self.id = id
        self.label = label
        self.chrome = chrome
        self.role = role
        self.environment = environment
        self.action = action
        self.prominentContent = prominentContent
    }

    override var children: [Node] { [label] }

    private var padding: (x: Double, height: Double) {
        let small = environment.controlSize == .small || environment.controlSize == .mini
        return switch chrome {
        case .bordered, .prominent: small ? (8, 20) : environment.controlSize == .large ? (14, 28) : (12, 24)
        case .toolbar: (8, 28)
        case .borderless, .plain, .custom: (0, 0)
        }
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let (x, height) = padding
        let inner = label.size(
            Proposal(width: proposal.width.map { max(0, $0 - 2 * x) }, height: proposal.height), measure)
        return CGSize(width: Double(inner.width) + 2 * x, height: max(height, Double(inner.height)))
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = label.size(Proposal(size), measure)
        return (Double(size.height - inner.height) / 2) + label.baseline(inner, measure)
    }

    private func drawChrome(_ rect: CGRect, prominent: Bool, hovered: Bool, pressed: Bool, _ canvas: inout PaintCanvas)
    {
        if chrome == .bordered, environment.buttonStyle is GlassButtonStyle {
            let outline = Outline(rect, radius: rect.height / 2)
            canvas.backdrop(outline, .glass(.regular, dark: canvas.appearance._isDark, size: rect.size))
            if pressed { canvas.fill(rect, canvas.pick((0x000000, 0.1), (0xffffff, 0.12)), radius: outline.radius) }
            return
        }
        switch chrome {
        case .bordered, .prominent:
            let radius = 6.0
            if prominent {
                canvas.fill(rect, canvas.rgba(.accentColor, tint: environment.tint), radius: radius)
            } else {
                // (flat, as macOS 27 draws it)
                canvas.fill(rect, canvas.pick((0x000000, 0.077), (0xffffff, 0.078)), radius: radius)
            }
            if pressed { canvas.fill(rect, canvas.pick((0x000000, 0.1), (0xffffff, 0.12)), radius: radius) }
        case .toolbar:
            if hovered || pressed {
                canvas.fill(
                    rect, canvas.pick((0x000000, pressed ? 0.12 : 0.06), (0xffffff, pressed ? 0.16 : 0.08)), radius: 14)
            }
        case .borderless, .plain, .custom:
            break
        }
    }

    /// The chrome and the label, as the pointer is on them.
    private func drawFace(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let hovered = canvas.interaction.hovered.contains(id)
        let pressed = canvas.interaction.pressed == id && hovered
        let prominent = chrome == .prominent || (chrome == .bordered && shortcut == .defaultAction)
        drawChrome(rect, prominent: prominent, hovered: hovered, pressed: pressed, &canvas)
        let faded = chrome == .borderless && pressed
        if faded { canvas.painter.pushOpacity(0.6) }
        let content = prominent ? inverted ?? label : label
        content.placeAligned(in: rect.insetBy(dx: padding.x, dy: 0), .center, &canvas)
        if faded { canvas.painter.popOpacity() }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        // (a bordered button's label is words and symbols; a custom one may hold anything)
        if chrome == .bordered || chrome == .prominent, canvas.isOutOfSight(rect) { return }
        let enabled = environment.isEnabled
        let dimmed = !enabled && chrome != .custom
        if dimmed { canvas.painter.pushOpacity(0.4) }
        drawFace(rect, &canvas)
        if dimmed { canvas.painter.popOpacity() }
        canvas.region(id, rect) {
            $0.press = enabled ? action : nil
            $0.shortcut = enabled ? shortcut : nil
        }
        canvas.element("button", label.words, rect, enabled: enabled)
    }
}

public struct Link<Label: View>: Primitive {
    let destination: URL
    let label: Label
    public init(destination: URL, @ViewBuilder label: () -> Label) {
        self.destination = destination
        self.label = label()
    }
    func nodes(_ context: Context) -> [Node] {
        let open = context.environment.openURL
        let url = destination
        let content = context.child("label").with { $0.foreground = AnyShapeStyle(Color.accentColor) }.single(label)
        return [
            ButtonNode(
                id: context.path, label: content, chrome: .plain, role: nil, environment: context.environment,
                action: { open(url) })
        ]
    }
}
extension Link where Label == Text {
    public init<S: StringProtocol>(_ title: S, destination: URL) {
        self.init(destination: destination) { Text(title) }
    }
}
