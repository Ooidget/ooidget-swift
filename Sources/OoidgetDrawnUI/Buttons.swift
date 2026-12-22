public import Foundation
import OoidgetCoreGraphics

public struct ButtonRole: Equatable, Hashable, Sendable {
    let value: Int
    private init(_ value: Int) { self.value = value }
    public static let destructive = ButtonRole(0)
    public static let cancel = ButtonRole(1)
    public static let close = ButtonRole(1)
    public static let confirm = ButtonRole(0)
}

public struct KeyboardShortcut: Sendable, Equatable, Hashable {
    public struct Localization: Equatable, Hashable, Sendable {
        let value: Int
        public static var automatic: Localization { .init(value: 0) }
        public static var withoutMirroring: Localization { .init(value: 1) }
        public static var custom: Localization { .init(value: 2) }
    }
    var code: Int
    /// What is held with it; none for Return and Escape as dialogs have them.
    public var modifiers: EventModifiers
    public var localization: Localization = .automatic
    public var key: KeyEquivalent {
        get { KeyEquivalent(code: code) }
        set { code = newValue.code }
    }
    public init(_ key: KeyEquivalent, modifiers: EventModifiers = []) {
        code = key.code
        self.modifiers = modifiers
    }
    public init(_ key: KeyEquivalent, modifiers: EventModifiers = [], localization: Localization) {
        code = key.code
        self.modifiers = modifiers
        self.localization = localization
    }
    init(key: Int, modifiers: EventModifiers = []) {
        code = key
        self.modifiers = modifiers
    }
    public static let defaultAction = KeyboardShortcut(key: VirtualKey.enter)
    public static let cancelAction = KeyboardShortcut(key: VirtualKey.escape)
}

/// The buttons the system draws.
public enum ButtonKind: Sendable { case automatic, bordered, prominent, borderless, plain }

@MainActor @preconcurrency public protocol PrimitiveButtonStyle {
    associatedtype Body: View
    typealias Configuration = PrimitiveButtonStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
    var _kind: ButtonKind { get }
}
public struct DefaultButtonStyle: PrimitiveButtonStyle {
    nonisolated public init() {}
    public var _kind: ButtonKind { .automatic }
}
public struct BorderedButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .bordered }
}
public struct BorderedProminentButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .prominent }
}
public struct BorderlessButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .borderless }
}
public struct PlainButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .plain }
}
extension PrimitiveButtonStyle where Self == DefaultButtonStyle {
    public static var automatic: DefaultButtonStyle { .init() }
}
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

/// The outline of a bordered or glass button.
public struct ButtonBorderShape: Equatable, Sendable, InsettableShape, Animatable {
    public typealias AnimatableData = EmptyAnimatableData
    enum Kind: Equatable {
        case automatic, capsule, circle
        /// With no radius, the system's.
        case roundedRectangle(CGFloat?)
    }
    let kind: Kind
    public var animatableData = EmptyAnimatableData()
    public var _cornerRadius: CGFloat {
        switch kind {
        case .capsule: -1
        case .circle: -1
        case .roundedRectangle(let radius): radius ?? 6
        case .automatic: 6
        }
    }
    public var _continuousCorners: Bool { true }
    nonisolated public static var automatic: ButtonBorderShape { ButtonBorderShape(kind: .automatic) }
    nonisolated public static var capsule: ButtonBorderShape { ButtonBorderShape(kind: .capsule) }
    nonisolated public static var circle: ButtonBorderShape { ButtonBorderShape(kind: .circle) }
    nonisolated public static var roundedRectangle: ButtonBorderShape {
        ButtonBorderShape(kind: .roundedRectangle(nil))
    }
    nonisolated public static func roundedRectangle(radius: CGFloat) -> ButtonBorderShape {
        ButtonBorderShape(kind: .roundedRectangle(radius))
    }
    public func path(in rect: CGRect) -> Path {
        switch kind {
        case .capsule: Capsule().path(in: rect)
        case .circle: Circle().path(in: rect)
        default: RoundedRectangle(cornerRadius: _cornerRadius).path(in: rect)
        }
    }
    public func inset(by amount: CGFloat) -> some InsettableShape { self }
}

extension View {
    /// Tab goes to the view's buttons too, and Return or Space presses the one it is at; a button style shows which by
    /// `isFocused`. (Not of SwiftUI: a Mac has it in its settings, as Keyboard navigation.)
    public func keyboardNavigation(_ on: Bool = true) -> some View {
        environment(changing: { $0.keyboardNavigation = on })
    }

    public func buttonBorderShape(_ shape: ButtonBorderShape) -> some View {
        environment(changing: { $0.buttonBorderShape = shape })
    }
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
            let button = ButtonNode(
                id: id, label: node, chrome: .custom, role: role, environment: environment, action: run)
            button.mover = context.placing
            return [button]
        }
        let chrome = chrome(in: environment)
        let content = labelContext(context, chrome: chrome)
        let button = ButtonNode(
            id: id, label: content.single(label), chrome: chrome, role: role, environment: environment, action: run,
            prominentContent: { content.with { $0.foreground = AnyShapeStyle(Color.white) }.single(label) })
        button.mover = context.placing
        return [button]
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
        // (in a title too, where a button with no border is as the words round it)
        if [.bordered, .prominent].contains(chrome) {
            content.environment = content.environment.withFontOfControlSize
        }
        content.environment.place = .plain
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
        own.environment.isFocused = context.interaction.focus == ButtonNode.keys(context.path)
        context.link(style, own)
        return own.single(style.makeBody(configuration: configuration))
    }
}

extension Button where Label == Text {
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, action: @escaping @MainActor () -> Void) {
        self.init(role: nil, action: action) { Text(title) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, role: ButtonRole?, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { Text(title) }
    }
    public init(_ titleKey: LocalizedStringKey, action: @escaping @MainActor () -> Void) {
        self.init(role: nil, action: action) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: nil, action: action) { Text(titleResource) }
    }
    public init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping @MainActor () -> Void) {
        self.init(role: role, action: action) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, role: ButtonRole?, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { Text(titleResource) }
    }
}
extension Button where Label == OoidgetDrawnUI.Label<Text, Image> {
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, systemImage: String, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: nil, action: action) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, systemImage: String, role: ButtonRole?, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
    public init(_ titleKey: LocalizedStringKey, systemImage: String, action: @escaping @MainActor () -> Void) {
        self.init(role: nil, action: action) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: nil, action: action) { OoidgetDrawnUI.Label(titleResource, systemImage: systemImage) }
    }
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, role: ButtonRole?, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, role: ButtonRole?,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { OoidgetDrawnUI.Label(titleResource, systemImage: systemImage) }
    }
}
extension Button where Label == DefaultButtonLabel {
    public init(role: ButtonRole, action: @escaping @MainActor () -> Void) {
        self.init(role: role, action: action) { DefaultButtonLabel() }
    }
}
extension Button where Label == PrimitiveButtonStyleConfiguration.Label {
    public init(_ configuration: PrimitiveButtonStyleConfiguration) {
        self.init(action: {}, label: { configuration.label })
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
    var mover: Mover?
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

    /// The part that has the keys: one of its own, since a click on a button leaves the focus where it is.
    static func keys(_ id: String) -> String { id + "/~keys" }

    private var bordered: Bool { chrome == .bordered || chrome == .prominent }

    /// Round a bordered button: as wide as it is tall, unless its label is wider.
    private var round: Bool { bordered && environment.buttonBorderShape == .circle }

    /// The room at the label's sides and, for a bordered button, above and below it together (else the least height).
    private var padding: (x: Double, y: Double, least: Double) {
        return switch chrome {
        case .bordered, .prominent: (environment.controlSize.side, environment.controlSize.above, 0)
        case .toolbar: (8, 0, 28)
        case .borderless, .plain, .custom: (0, 0, 0)
        }
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let (x, y, least) = padding
        let offered = Proposal(
            width: proposal.width.map { max(0, $0 - (round ? 0 : 2 * x)) },
            height: proposal.height.map { max(0, $0 - y) })
        let inner = label.size(offered, measure)
        let height = max(least, Double(inner.height) + y)
        let width = round ? max(height, Double(inner.width)) : Double(inner.width) + 2 * x
        return CGSize(width: width, height: height)
    }

    /// The border's shape in the button's rectangle, with this corner where none was asked for.
    private func outline(_ rect: CGRect, automatic: Double) -> Outline {
        switch environment.buttonBorderShape.kind {
        case .automatic: Outline(rect, radius: automatic, continuous: true)
        case .capsule: Outline(rect, radius: rect.height / 2)
        case .circle: Outline(Circle(), in: rect)
        case .roundedRectangle(let radius):
            Outline(rect, radius: radius.map { Double($0) } ?? 6, continuous: true)
        }
    }

    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = label.size(Proposal(size), measure)
        return (Double(size.height - inner.height) / 2) + label.baseline(inner, measure)
    }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = label.size(Proposal(size), measure)
        return Double(size.height - inner.height) / 2
            + label.line(VerticalAlignment.lastTextBaseline.guideKey, inner, measure)
    }
    /// Its label's, which is in its middle.
    override func guide(_ key: GuideKey, _ size: CGSize, _ measure: TextMeasuring) -> Double? {
        let inner = label.size(Proposal(size), measure)
        return label.said(key, inner, measure).map { $0 + (size.along(key.axis) - inner.along(key.axis)) / 2 }
    }

    private func drawChrome(_ rect: CGRect, prominent: Bool, hovered: Bool, pressed: Bool, _ canvas: inout PaintCanvas)
    {
        if chrome == .bordered, environment.buttonStyle is GlassButtonStyle {
            let outline = outline(rect, automatic: rect.height / 2)
            canvas.backdrop(outline, .glass(.regular, dark: canvas.appearance._isDark, size: outline.rect.size))
            if pressed {
                canvas.fill(outline.rect, canvas.pick((0x000000, 0.1), (0xffffff, 0.12)), radius: outline.radius)
            }
            return
        }
        switch chrome {
        case .bordered, .prominent:
            let outline = outline(rect, automatic: environment.controlSize.corner(rect.height))
            func fill(_ color: _RGBA) {
                canvas.fill(outline.rect, color, radius: outline.radius, continuous: outline.continuous)
            }
            if prominent, environment.appearsActive {
                fill(canvas.rgba(Color(.tint), tint: environment.tint))
            } else {
                // (flat, as macOS 27 draws it; a filled button in a window that is not key is a bordered one, as the
                //  Mac draws it)
                fill(canvas.borderedFill)
            }
            if pressed { fill(canvas.pick((0x000000, 0.1), (0xffffff, 0.12))) }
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
    private func drawFace(_ rect: CGRect, laidOutIn size: CGSize, _ canvas: inout PaintCanvas) {
        let hovered = canvas.interaction.hovered.contains(id)
        let pressed = canvas.interaction.pressed == id && hovered
        let prominent = chrome == .prominent || (chrome == .bordered && shortcut == .defaultAction)
        drawChrome(rect, prominent: prominent, hovered: hovered, pressed: pressed, &canvas)
        let faded = chrome == .borderless && pressed
        if faded { canvas.painter.pushOpacity(0.6) }
        // (the label is white on the accent only where the accent is drawn: an inactive window's button has the plain one)
        let content = prominent && environment.appearsActive ? inverted ?? label : label
        let inset = round ? 0 : padding.x
        let words = content.size(Proposal(width: max(0, size.width - 2 * inset), height: size.height), canvas.measure)
        content.place(
            CGRect(
                x: rect.midX - words.width / 2, y: rect.midY - words.height / 2, width: words.width,
                height: words.height), &canvas)
        if faded { canvas.painter.popOpacity() }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let size = rect.size
        let rect = mover?.frame(rect) ?? rect
        // (a bordered button's label is words and symbols; a custom one may hold anything)
        if bordered, canvas.isOutOfSight(rect) { return }
        let enabled = environment.isEnabled
        let dimmed = !enabled && chrome != .custom
        if dimmed { canvas.painter.pushOpacity(0.4) }
        drawFace(rect, laidOutIn: size, &canvas)
        if dimmed { canvas.painter.popOpacity() }
        if enabled, environment.keyboardNavigation {
            let (action, interaction) = (action, canvas.interaction)
            canvas.region(Self.keys(id), rect) {
                $0.keys = KeyTaker(
                    key: { key, _, ctrl in
                        guard !ctrl, key == VirtualKey.enter || key == VirtualKey.space else { return false }
                        action()
                        interaction.changed()
                        return true
                    }, stop: true)
            }
        }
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
        let link = ButtonNode(
            id: context.path, label: content, chrome: .plain, role: nil, environment: context.environment,
            action: { open(url) })
        link.mover = context.placing
        return [link]
    }
}
extension Link where Label == Text {
    public init(_ titleKey: LocalizedStringKey, destination: URL) {
        self.init(destination: destination) { Text(titleKey) }
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, destination: URL) {
        self.init(destination: destination) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, destination: URL) {
        self.init(destination: destination) { Text(title) }
    }
}
