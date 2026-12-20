import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

extension _RGBA {
    static let white = _RGBA(1, 1, 1)
}

public enum ToggleKind: Sendable { case automatic, checkbox, button, `switch` }
@MainActor @preconcurrency public protocol ToggleStyle {
    associatedtype Body: View
    typealias Configuration = ToggleStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
    var _kind: ToggleKind { get }
}
public struct ButtonToggleStyle: ToggleStyle {
    public init() {}
    public var _kind: ToggleKind { .button }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct CheckboxToggleStyle: ToggleStyle {
    public init() {}
    public var _kind: ToggleKind { .checkbox }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct SwitchToggleStyle: ToggleStyle {
    public init() {}
    public init(tint: Color) {}
    public var _kind: ToggleKind { .switch }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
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
        // (the fill is the accent and the label lies on it)
        if kind == .button, isOn.wrappedValue { content.environment.foreground = AnyShapeStyle(Color.white) }
        content.environment.place = .plain
        // (a switch's words are as large at every size)
        content.environment =
            kind == .switch
            ? content.environment.withoutFontOfControlSize : content.environment.withFontOfControlSize
        let toggle = ToggleNode(
            id: context.path, label: content.single(label), kind: kind, on: isOn.wrappedValue,
            environment: environment, flip: flip)
        return [MovedNode(toggle, context.placing)]
    }
}
extension Toggle where Label == Text {
    public init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Text(titleKey) }
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Text(title) }
    }
}

extension Toggle where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, systemImage: String, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, isOn: Binding<Bool>
    ) {
        self.init(isOn: isOn) { OoidgetDrawnUI.Label(titleResource, systemImage: systemImage) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage: String, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
}
extension Toggle where Label == ToggleStyleConfiguration.Label {
    public init(_ configuration: ToggleStyleConfiguration) {
        self.init(isOn: .constant(configuration.isOn)) { configuration.label }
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

    private var box: Double { environment.controlSize.box }
    /// macOS 27's switch: a track, and a wide knob this far in from its edges (pictures of the Mac: tango
    /// tasks/linux/oracle, h4_toggle_switch_*; anywhere in a form, h5_form_switch_*, a regular one is the mini one).
    private var switchSize: (track: CGSize, knob: CGSize, inset: Double) {
        switch environment.controlSize {
        case .regular where !environment.inForm:
            (CGSize(width: 54, height: 24), CGSize(width: 32, height: 20), 2)
        case .mini, .regular: (CGSize(width: 36, height: 16), CGSize(width: 21, height: 13), 1.5)
        case .small: (CGSize(width: 44, height: 20), CGSize(width: 26, height: 16), 2)
        case .large: (CGSize(width: 64, height: 28), CGSize(width: 38, height: 24), 2)
        case .extraLarge: (CGSize(width: 80, height: 36), CGSize(width: 47, height: 30), 3)
        }
    }

    /// A toolbar's toggle button: the pill macOS 27 draws in the capsule's 36 points, 32 by 28 with round ends,
    /// filled while on (tango's `tasks/mac/windows/r9` for the box; `editor.jpg`, a key window, for the accent with
    /// a white symbol, where r9's inactive one is grey).
    private static let pill = CGSize(width: 32, height: 28)

    private var inToolbar: Bool { kind == .button && environment.place == .toolbar }

    private var shownLabel: Bool { !environment.labelsHidden }

    /// What the control takes beside its label, along the line.
    private var extra: Double {
        switch kind {
        case .button: inToolbar ? 14 : 2 * environment.controlSize.side
        case .switch: Double(switchSize.track.width) + (shownLabel ? 8 : 0)
        default: box + (shownLabel ? environment.controlSize.boxGap : 0)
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
        let words = shownLabel || kind == .button ? Double(inner.width) : 0
        // (a switch in a form keeps to the trailing edge, with words of its own to lead)
        let fills = kind == .switch && environment.place == .form && shownLabel
        let width = fills ? max(words + extra, proposal.width ?? 0) : words + extra
        let height =
            kind == .switch
            ? Double(switchSize.track.height)
            : kind == .button ? Double(inner.height) + environment.controlSize.above : max(Double(inner.height), box)
        return CGSize(width: width, height: height)
    }

    /// The label's, where `place` centres it: a hidden label still lines the control up with words beside it.
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = label.size(Proposal(size), measure)
        return labelTop(inner, in: size) + label.baseline(inner, measure)
    }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = label.size(Proposal(size), measure)
        return labelTop(inner, in: size) + label.line(VerticalAlignment.lastTextBaseline.guideKey, inner, measure)
    }
    /// How far down the label is: in the middle, but at the top of a larger switch's row in a form.
    private func labelTop(_ label: CGSize, in size: CGSize) -> Double {
        let middle = Double(size.height - label.height) / 2
        return kind == .switch && environment.place == .form ? min(middle, 0) : middle
    }

    private func drawSwitch(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.painter.beginItem()
        defer { canvas.painter.endItem() }
        let (size, knobSize, inset) = switchSize
        let track = CGRect(
            x: rect.maxX - size.width, y: rect.midY - size.height / 2, width: size.width, height: size.height)
        canvas.fill(
            track,
            on ? canvas.rgba(Color(.tint), tint: environment.tint) : canvas.pick((0x000000, 0.1), (0xffffff, 0.17)),
            radius: Double(size.height) / 2)
        let knob = CGRect(
            x: on ? track.maxX - knobSize.width - inset : track.minX + inset, y: track.minY + inset,
            width: knobSize.width, height: knobSize.height)
        let radius = Double(knobSize.height) / 2
        // (wide and faint: it darkens what is round the switch too)
        canvas.shadow(knob, radius: radius, alpha: 0.105, blur: 22, y: 3)
        canvas.fill(knob, .white, radius: radius)
        canvas.box("switch", label.words, track)
    }

    private func drawBox(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.painter.beginItem()
        defer { canvas.painter.endItem() }
        let radius = box * 0.3
        guard on else { return canvas.fill(rect, canvas.offFill, radius: radius, continuous: true) }
        canvas.fill(rect, canvas.rgba(Color(.tint), tint: environment.tint), radius: radius, continuous: true)
        let (x, y, unit) = (Double(rect.minX), Double(rect.minY), box / 16)
        canvas.painter.stroke(
            ListPath([
                .move(x + 4.1 * unit, y + 8.6 * unit), .line(x + 6.9 * unit, y + 11.8 * unit),
                .line(x + 11.9 * unit, y + 4.6 * unit),
            ]), .white, width: 1.9 * unit)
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
        let middle = Double(rect.minY) + labelTop(size, in: rect.size)
        switch kind {
        case .button where inToolbar:
            drawToolbarButton(rect, &canvas)
        case .button:
            canvas.fill(
                rect,
                on
                    ? canvas.rgba(Color(.tint), tint: environment.tint)
                    : canvas.borderedFill,
                radius: environment.controlSize.corner(Double(rect.height)), continuous: true)
            label.placeAligned(in: rect, .center, &canvas)
        case .switch:
            if shownLabel {
                label.place(CGRect(x: rect.minX, y: middle, width: size.width, height: size.height), &canvas)
            }
            drawSwitch(rect, &canvas)
        default:
            // (beside the first of several lines)
            let top = size.height > 20 ? Double(rect.minY) : Double(rect.midY) - box / 2
            drawBox(CGRect(x: Double(rect.minX), y: top, width: box, height: box), &canvas)
            if shownLabel {
                label.place(
                    CGRect(
                        x: Double(rect.minX) + extra, y: middle, width: Double(rect.width) - extra,
                        height: Double(size.height)), &canvas)
            }
        }
        if !environment.isEnabled { canvas.painter.popOpacity() }
        canvas.region(id, rect) { $0.press = environment.isEnabled ? flip : nil }
        canvas.element("checkbox", label.words, rect, value: on ? "1" : "0", enabled: environment.isEnabled)
    }
}
