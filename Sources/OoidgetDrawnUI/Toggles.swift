import Foundation
import OoidgetAppKit

extension _RGBA {
    static let white = _RGBA(1, 1, 1)
}

public enum ToggleKind: Sendable { case automatic, checkbox, button, `switch` }
public protocol ToggleStyle { var _kind: ToggleKind { get } }
public struct ButtonToggleStyle: ToggleStyle { public var _kind: ToggleKind { .button } }
public struct CheckboxToggleStyle: ToggleStyle { public var _kind: ToggleKind { .checkbox } }
public struct SwitchToggleStyle: ToggleStyle { public var _kind: ToggleKind { .switch } }
extension ToggleStyle where Self == ButtonToggleStyle {
    public static var button: ButtonToggleStyle { .init() }
}
extension ToggleStyle where Self == CheckboxToggleStyle {
    public static var checkbox: CheckboxToggleStyle { .init() }
}
extension ToggleStyle where Self == SwitchToggleStyle {
    public static var `switch`: SwitchToggleStyle { .init() }
}

public struct Toggle<Label: View>: Primitive {
    let isOn: Binding<Bool>
    let label: Label
    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self.isOn = isOn
        self.label = label()
    }

    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        let isOn = isOn
        let flip: @MainActor () -> Void = { isOn.wrappedValue.toggle() }
        if environment.collectsItems {
            let words = context.child("label").with { $0.collectsItems = false }.single(label).words
            return [
                ItemNode(
                    MenuItem(title: words, selected: isOn.wrappedValue, enabled: environment.isEnabled, action: flip))
            ]
        }
        var kind = environment.toggleStyle
        if kind == .automatic {
            kind = environment.place == .toolbar ? .button : environment.place == .form ? .switch : .checkbox
        }
        var content = context.child("label")
        if kind == .button, isOn.wrappedValue {
            // (in a toolbar the fill is the accent and the label lies on it)
            content.environment.foreground = AnyShapeStyle(
                environment.place == .toolbar ? Color.white : Color.accentColor)
        }
        content.environment.place = .plain
        let toggle = ToggleNode(
            id: context.path, label: content.single(label), kind: kind, on: isOn.wrappedValue,
            environment: environment, flip: flip)
        return [MovedNode(toggle, context.placing)]
    }
}
extension Toggle where Label == Text {
    public init<S: StringProtocol>(_ title: S, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Text(title) }
    }
}

extension Toggle where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init<S: StringProtocol>(_ title: S, systemImage: String, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
}

final class ToggleNode: Node {
    let id: String
    let label: Node
    let kind: ToggleKind
    let on: Bool
    let environment: EnvironmentValues
    let flip: @MainActor () -> Void
    init(
        id: String, label: Node, kind: ToggleKind, on: Bool, environment: EnvironmentValues,
        flip: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.label = label
        self.kind = kind
        self.on = on
        self.environment = environment
        self.flip = flip
    }
    override var children: [Node] { [label] }

    private static let box = 14.0
    // (macOS 27's switch in a form: a track with a wide knob, in a box a point larger all round)
    private static let track = CGSize(width: 36, height: 16)
    private static let switchBox = CGSize(width: 38, height: 18)
    private static let knob = CGSize(width: 22, height: 12)

    /// A toolbar's toggle button: the pill macOS 27 draws in the capsule's 36 points, 32 by 28 with round ends,
    /// filled while on (tango's `tasks/mac/windows/r9` for the box; `editor.jpg`, a key window, for the accent with
    /// a white symbol, where r9's inactive one is grey).
    private static let pill = CGSize(width: 32, height: 28)

    private var inToolbar: Bool { kind == .button && environment.place == .toolbar }

    private var shownLabel: Bool { !environment.labelsHidden }

    /// What the control takes beside its label, along the line.
    private var extra: Double {
        switch kind {
        case .button: 14.0
        case .switch: Double(Self.switchBox.width) + 8
        default: Self.box + 6
        }
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = label.size(
            Proposal(width: proposal.width.map { max(0, $0 - extra) }, height: proposal.height), measure)
        if inToolbar {
            // (a symbol has the pill's width; words are as wide as a toolbar button's)
            let width = label.find(TextNode.self) == nil ? Self.pill.width : inner.width + 16
            return CGSize(width: width, height: Self.pill.height)
        }
        let words = shownLabel ? Double(inner.width) : 0
        // (a switch in a form keeps to the trailing edge)
        let fills = kind == .switch && environment.place == .form
        let width = fills ? max(words + extra, proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 0) : words + extra
        let height =
            kind == .switch
            ? Double(Self.track.height)
            : kind == .button ? max(Double(inner.height) + 6, 19) : max(Double(inner.height), Self.box)
        return CGSize(width: width, height: height)
    }

    /// The label's, where `place` centres it: a hidden label still lines the control up with words beside it.
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = label.size(Proposal(size), measure)
        return Double(size.height - inner.height) / 2 + label.baseline(inner, measure)
    }

    private func drawSwitch(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.painter.beginItem()
        defer { canvas.painter.endItem() }
        let box = CGRect(
            x: rect.maxX - Self.switchBox.width, y: rect.midY - Self.switchBox.height / 2, width: Self.switchBox.width,
            height: Self.switchBox.height)
        let track = box.insetBy(dx: 1, dy: 1)
        canvas.fill(
            track,
            on ? canvas.rgba(.accentColor, tint: environment.tint) : canvas.pick((0x000000, 0.13), (0xffffff, 0.17)),
            radius: Double(Self.track.height) / 2)
        let knob = CGRect(
            x: on ? track.maxX - Self.knob.width - 2 : track.minX + 2, y: track.minY + 2, width: Self.knob.width,
            height: Self.knob.height)
        let radius = Double(Self.knob.height) / 2
        canvas.shadow(knob, radius: radius, alpha: 0.2, blur: 2, y: 0.5)
        canvas.fill(knob, .white, radius: radius)
        canvas.box("switch", label.words, box)
    }

    private func drawToolbarButton(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let hovered = canvas.interaction.hovered.contains(id)
        let pressed = canvas.interaction.pressed == id && hovered
        let radius = Double(rect.height) / 2
        canvas.painter.beginItem()
        if on {
            canvas.fill(rect, canvas.rgba(Color(.tint), tint: environment.tint), radius: radius)
            canvas.box("toggle-on", label.words, rect)
            if pressed { canvas.fill(rect, canvas.pick((0x000000, 0.1), (0xffffff, 0.12)), radius: radius) }
        } else if hovered {
            // (as a toolbar's button)
            canvas.fill(
                rect, canvas.pick((0x000000, pressed ? 0.12 : 0.06), (0xffffff, pressed ? 0.16 : 0.08)), radius: radius)
        }
        canvas.painter.endItem()
        label.placeAligned(in: rect, .center, &canvas)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        if !environment.isEnabled { canvas.painter.pushOpacity(0.4) }
        // (the label has the width it was measured at: the box's, less what the control takes)
        let size = label.size(
            Proposal(width: max(0, Double(rect.width) - extra), height: Double(rect.height)), canvas.measure)
        let middle = Double(rect.minY) + Double(rect.height - size.height) / 2
        switch kind {
        case .button where inToolbar:
            drawToolbarButton(rect, &canvas)
        case .button:
            if on {
                canvas.fill(rect, canvas.rgba(Color.accentColor.opacity(0.18), tint: environment.tint), radius: 5)
            } else {
                canvas.fill(rect, canvas.pick((0x000000, 0.05), (0xffffff, 0.1)), radius: 5)
            }
            label.placeAligned(in: rect, .center, &canvas)
        case .switch:
            if shownLabel {
                label.place(CGRect(x: rect.minX, y: middle, width: size.width, height: size.height), &canvas)
            }
            drawSwitch(rect, &canvas)
        default:
            let top = size.height > 20 ? Double(rect.minY) + 2 : Double(rect.midY) - Self.box / 2
            let box = CGRect(x: Double(rect.minX), y: top, width: Self.box, height: Self.box)
            canvas.painter.beginItem()
            if on {
                canvas.fill(box, canvas.rgba(.accentColor, tint: environment.tint), radius: 3.5)
                canvas.line(
                    from: CGPoint(x: box.minX + 3.5, y: box.midY + 0.5), to: CGPoint(x: box.minX + 6, y: box.maxY - 4),
                    .white, width: 1.6)
                canvas.line(
                    from: CGPoint(x: box.minX + 6, y: box.maxY - 4), to: CGPoint(x: box.maxX - 3.5, y: box.minY + 4),
                    .white, width: 1.6)
            } else {
                canvas.fill(box, canvas.pick((0xffffff, 1), (0xffffff, 0.12)), radius: 3.5)
                canvas.border(box, canvas.pick((0x000000, 0.22), (0xffffff, 0.18)), radius: 3.5, width: 0.5)
            }
            canvas.painter.endItem()
            if shownLabel {
                label.place(
                    CGRect(
                        x: Double(box.maxX) + 6, y: middle, width: Double(rect.width) - Self.box - 6,
                        height: Double(size.height)), &canvas)
            }
        }
        if !environment.isEnabled { canvas.painter.popOpacity() }
        canvas.region(id, rect) { $0.press = environment.isEnabled ? flip : nil }
        canvas.element("checkbox", label.words, rect, value: on ? "1" : "0", enabled: environment.isEnabled)
    }
}
