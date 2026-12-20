public import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

// Controls and small views an app uses beyond the first set: sliders, steppers, colour pickers, a text editor, a canvas
// the app draws on, and the layout protocol.

// MARK: Slider

/// A slider: a track filled to its value, with a knob that drags along it.
public struct Slider<Label: View, ValueLabel: View>: Primitive {
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double?
    let editing: (@MainActor (Bool) -> Void)?
    let label: Label
    let least: ValueLabel?
    let most: ValueLabel?

    init<V: BinaryFloatingPoint>(
        value: Binding<V>, range: ClosedRange<V>, step: V.Stride?, editing: (@MainActor (Bool) -> Void)?,
        label: Label, least: ValueLabel? = nil, most: ValueLabel? = nil
    ) where V.Stride: BinaryFloatingPoint {
        self.value = Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = V($0) })
        self.range = Double(range.lowerBound)...Double(range.upperBound)
        self.step = step.map { Double($0) }
        self.editing = editing
        self.label = label
        self.least = least
        self.most = most
    }

    func nodes(_ context: Context) -> [Node] {
        let (value, range, step, editing) = (value, range, step, editing)
        let id = context.path
        let enabled = context.environment.isEnabled
        let environment = context.environment
        let size = environment.controlSize
        let (height, thickness): (Double, Double) =
            switch size {
            case .mini: (12, 4)
            case .small: (14, 4)
            case .regular: (16, 6)
            case .large, .extraLarge: (20, 6)
            }
        // (one with steps has a mark under each; the knob of a small one is then narrow and tall)
        let marks =
            step.flatMap { $0 > 0 ? Int(min((range.upperBound - range.lowerBound) / $0 + 1e-9, 10000)) : nil } ?? 0
        let narrow = marks > 0 && (size == .small || size == .mini)
        let knob = narrow ? CGSize(width: 10, height: 18) : CGSize(width: height + 4, height: height)
        let slider = DrawnNode(
            { proposal, _ in
                CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 120, height: knob.height)
            },
            { rect, canvas in
                let low = range.lowerBound
                let span = max(range.upperBound - low, 1e-12)
                let fraction = min(max((value.wrappedValue - low) / span, 0), 1)
                let middle = Double(rect.midY)
                let bar = CGRect(x: rect.minX, y: middle - thickness / 2, width: rect.width, height: thickness)
                // Where the knob's middle goes (a control narrower than the knob leaves it nowhere to go).
                let track = CGRect(
                    x: Double(bar.minX) + min(knob.width, bar.width) / 2, y: bar.minY,
                    width: max(0, bar.width - knob.width), height: bar.height)
                let center = Double(track.minX) + Double(track.width) * fraction
                canvas.fill(bar, canvas.offFill, radius: thickness / 2)
                let on = CGRect(x: bar.minX, y: bar.minY, width: center - Double(bar.minX), height: thickness)
                canvas.fill(
                    on,
                    enabled
                        ? canvas.rgba(Color(.tint), tint: environment.tint)
                        : canvas.pick((0x000000, 0.05), (0xffffff, 0.05)),
                    radius: thickness / 2)
                if marks > 0, Double(track.width) / Double(marks) >= 3 {
                    let ink = canvas.pick((0x000000, 0.26), (0xffffff, 0.26))
                    for mark in 0...marks {
                        let x = Double(track.minX) + Double(track.width) * min(Double(mark) * (step ?? 0) / span, 1)
                        canvas.fill(CGRect(x: x - 0.5, y: middle + thickness / 2 + 3.5, width: 1, height: 1), ink)
                    }
                }
                let thumb = CGRect(
                    x: center - knob.width / 2, y: middle - knob.height / 2, width: knob.width, height: knob.height)
                let radius = Double(min(knob.width, knob.height)) / 2
                canvas.shadow(thumb, radius: radius, alpha: 0.105, blur: 22, y: 3)
                canvas.fill(thumb, .white, radius: radius)
                guard enabled else { return }
                let set: @MainActor (CGPoint) -> Void = { point in
                    let at = min(max((Double(point.x) - Double(track.minX)) / Double(max(track.width, 1)), 0), 1)
                    var next = low + at * span
                    if let step, step > 0 { next = low + ((next - low) / step).rounded() * step }
                    value.wrappedValue = min(max(next, range.lowerBound), range.upperBound)
                }
                canvas.region(id, rect) {
                    $0.down = { point in
                        editing?(true)
                        set(point)
                    }
                    $0.drag = set
                    $0.up = { _ in editing?(false) }
                }
            })
        let moved = SliderNode(MovedNode(slider, context.placing))
        // (the labels of its ends, if it has any; a little room beside the knob)
        let ends = context.child("ends")
        let control: Node
        if let least = least.map({ ends.child("least").single($0) }),
            let most = most.map({ ends.child("most").single($0) })
        {
            control = StackNode(axis: .horizontal, spacing: 8, alignment: .center, children: [least, moved, most])
        } else {
            control = moved
        }
        return titled(control, label, context)
    }
}

extension Slider where ValueLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, range: bounds, step: nil, editing: onEditingChanged, label: label())
    }
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, range: bounds, step: step, editing: onEditingChanged, label: label())
    }
    @_disfavoredOverload public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }, @ViewBuilder label: () -> Label
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, range: bounds, step: nil, editing: onEditingChanged, label: label())
    }
    @_disfavoredOverload public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }, @ViewBuilder label: () -> Label
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, range: bounds, step: step, editing: onEditingChanged, label: label())
    }
}
extension Slider where Label == EmptyView, ValueLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, range: bounds, step: nil, editing: onEditingChanged, label: EmptyView())
    }
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, range: bounds, step: step, editing: onEditingChanged, label: EmptyView())
    }
}
extension Slider {
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        @ViewBuilder minimumValueLabel: () -> ValueLabel, @ViewBuilder maximumValueLabel: () -> ValueLabel,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(
            value: value, range: bounds, step: nil, editing: onEditingChanged, label: label(),
            least: minimumValueLabel(), most: maximumValueLabel())
    }
    @_disfavoredOverload public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, neutralValue: V? = nil,
        enabledBounds: ClosedRange<V>? = nil, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder minimumValueLabel: () -> ValueLabel = { EmptyView() },
        @ViewBuilder maximumValueLabel: () -> ValueLabel = { EmptyView() },
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(
            value: value, range: bounds, step: nil, editing: onEditingChanged, label: label(),
            least: minimumValueLabel(), most: maximumValueLabel())
    }
    @_disfavoredOverload public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, neutralValue: V? = nil,
        enabledBounds: ClosedRange<V>? = nil, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder minimumValueLabel: () -> ValueLabel = { EmptyView() },
        @ViewBuilder maximumValueLabel: () -> ValueLabel = { EmptyView() },
        @SliderTickBuilder<V> ticks: () -> [SliderTick<V>],
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(
            value: value, range: bounds, step: nil, editing: onEditingChanged, label: label(),
            least: minimumValueLabel(), most: maximumValueLabel())
    }
    @_disfavoredOverload public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, neutralValue: V? = nil,
        enabledBounds: ClosedRange<V>? = nil, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder minimumValueLabel: () -> ValueLabel = { EmptyView() },
        @ViewBuilder maximumValueLabel: () -> ValueLabel = { EmptyView() },
        tick: @escaping (V) -> SliderTick<V>? = { _ in nil },
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(
            value: value, range: bounds, step: step, editing: onEditingChanged, label: label(),
            least: minimumValueLabel(), most: maximumValueLabel())
    }
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        @ViewBuilder minimumValueLabel: () -> ValueLabel, @ViewBuilder maximumValueLabel: () -> ValueLabel,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(
            value: value, range: bounds, step: step, editing: onEditingChanged, label: label(),
            least: minimumValueLabel(), most: maximumValueLabel())
    }
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }, minimumValueLabel: ValueLabel,
        maximumValueLabel: ValueLabel, @ViewBuilder label: () -> Label
    ) where V.Stride: BinaryFloatingPoint {
        self.init(
            value: value, range: bounds, step: nil, editing: onEditingChanged, label: label(),
            least: minimumValueLabel, most: maximumValueLabel)
    }
    public init<V: BinaryFloatingPoint>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }, minimumValueLabel: ValueLabel,
        maximumValueLabel: ValueLabel, @ViewBuilder label: () -> Label
    ) where V.Stride: BinaryFloatingPoint {
        self.init(
            value: value, range: bounds, step: step, editing: onEditingChanged, label: label(),
            least: minimumValueLabel, most: maximumValueLabel)
    }
}

/// A slider, which a form's row gives a share of itself.
final class SliderNode: Wrapper {
    override var hasBaseline: Bool { true }
    /// The words beside it are level with its middle.
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { Double(size.height) / 2 + 6 }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { baseline(size, measure) }
}

// MARK: Stepper

public struct Stepper<Label: View>: View {
    @Environment(\.controlSize) private var controlSize
    let label: Label
    let increment: (@MainActor () -> Void)?
    let decrement: (@MainActor () -> Void)?
    let editing: (@MainActor (Bool) -> Void)?

    public init(
        onIncrement: (@MainActor () -> Void)?, onDecrement: (@MainActor () -> Void)?, @ViewBuilder label: () -> Label
    ) {
        self.init(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: { _ in }, label: label)
    }
    @_disfavoredOverload
    public init(
        onIncrement: (@MainActor () -> Void)?, onDecrement: (@MainActor () -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }, @ViewBuilder label: () -> Label
    ) {
        increment = onIncrement
        decrement = onDecrement
        editing = onEditingChanged
        self.label = label()
    }
    public init(
        label: Label, onIncrement: (@MainActor () -> Void)?, onDecrement: (@MainActor () -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged) { label }
    }
    @_disfavoredOverload
    public init<V: Strideable>(
        value: Binding<V>, in range: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }, @ViewBuilder label: () -> Label
    ) {
        self.init(
            onIncrement: { value.wrappedValue = min(value.wrappedValue.advanced(by: step), range.upperBound) },
            onDecrement: { value.wrappedValue = max(value.wrappedValue.advanced(by: -step), range.lowerBound) },
            onEditingChanged: onEditingChanged, label: label)
    }
    public init<V: Strideable>(
        value: Binding<V>, in range: ClosedRange<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged, label: label)
    }

    @_disfavoredOverload
    public init<V: Strideable>(
        value: Binding<V>, step: V.Stride = 1, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in },
        @ViewBuilder label: () -> Label
    ) {
        self.init(
            onIncrement: { value.wrappedValue = value.wrappedValue.advanced(by: step) },
            onDecrement: { value.wrappedValue = value.wrappedValue.advanced(by: -step) },
            onEditingChanged: onEditingChanged, label: label)
    }
    public init<V: Strideable>(
        value: Binding<V>, step: V.Stride = 1, @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged, label: label)
    }

    /// The room SwiftUI's takes on macOS 27 (tango's r6/controls.json).
    private var size: CGSize {
        let width: Double =
            switch controlSize {
            case .mini: 13
            case .small: 17
            case .regular: 20
            case .large: 23
            case .extraLarge: 30
            }
        return CGSize(width: width, height: controlSize.height)
    }

    public var body: some View {
        // (as a Mac's: one control, its upper half adding and its lower taking away)
        let line = size.height / 2 + (controlSize == .mini ? 3 : controlSize == .small ? 4 : 5)
        TitledControl(
            leadsInForm: 5, label: label,
            control: OnLine(
                line: line, standsOut: true,
                control: VStack(spacing: 0) {
                    half(up: true, increment)
                    half(up: false, decrement)
                }
                .buttonStyle(.plain)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: controlSize.corner(size.width)).fill(Color.primary.opacity(0.09))
                        Rectangle().fill(Color.primary.opacity(0.15)).frame(width: size.width * 0.7, height: 1)
                    }
                }))
    }

    private func half(up: Bool, _ action: (@MainActor () -> Void)?) -> some View {
        Button {
            editing?(true)
            action?()
            editing?(false)
        } label: {
            StepperArrow(up: up)
                .stroke(
                    Color.primary, style: StrokeStyle(lineWidth: size.width * 0.085, lineCap: .round, lineJoin: .round)
                )
                .frame(width: size.width, height: size.height / 2)
        }
        .disabled(action == nil)
    }
}

/// The chevron of one half of a stepper.
private struct StepperArrow: Shape {
    let up: Bool

    func path(in rect: CGRect) -> Path {
        // (nearer the control's edge than its middle)
        let half = rect.width * 0.245
        func down(_ part: Double) -> Double { Double(rect.minY) + Double(rect.height) * (up ? part : 1 - part) }
        let (tip, ends) = (down(0.31), down(0.68))
        var path = Path()
        path.move(to: CGPoint(x: rect.midX - half, y: ends))
        path.addLine(to: CGPoint(x: rect.midX, y: tip))
        path.addLine(to: CGPoint(x: rect.midX + half, y: ends))
        return path
    }
}
extension Stepper where Label == Text {
    public init<S: StringProtocol, V: Strideable>(
        _ title: S, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(title) }
    }
    public init<S: StringProtocol>(
        _ title: S, onIncrement: (@MainActor () -> Void)?, onDecrement: (@MainActor () -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged) {
            Text(title)
        }
    }
    public init<S: StringProtocol, V: Strideable>(
        _ title: S, value: Binding<V>, in range: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged) { Text(title) }
    }
    @_disfavoredOverload public init<S: StringProtocol, F: ParseableFormatStyle>(
        _ title: S, value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(title) }
    }
    @_disfavoredOverload public init<S: StringProtocol, F: ParseableFormatStyle>(
        _ title: S, value: Binding<F.FormatInput>, in range: ClosedRange<F.FormatInput>,
        step: F.FormatInput.Stride = 1, format: F, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged) { Text(title) }
    }
}

extension Stepper {
    /// (the value is shown by its label or not at all here: the format is kept for the API, not drawn)
    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        @ViewBuilder label: () -> Label, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged, label: label)
    }
    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput>, in range: ClosedRange<F.FormatInput>, step: F.FormatInput.Stride = 1,
        format: F, @ViewBuilder label: () -> Label, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged, label: label)
    }
}

// MARK: Colour picker

/// A swatch of the colour, which opens a palette to choose from.
public struct ColorPicker<Label: View>: View {
    let selection: Binding<Color>
    let label: Label
    @State private var open = false

    public init(selection: Binding<Color>, supportsOpacity: Bool = true, @ViewBuilder label: () -> Label) {
        self.selection = selection
        self.label = label()
    }

    private var hues: [Double] { [0, 0.04, 0.09, 0.15, 0.25, 0.4, 0.5, 0.58, 0.66, 0.75, 0.85, 0.93] }

    private func choice(_ hue: Double, _ shade: Int) -> Color {
        let (s, b): (Double, Double) = [(0.35, 1), (0.8, 0.95), (0.9, 0.6)][shade]
        return Color(hue: hue, saturation: s, brightness: b)
    }

    public var body: some View {
        TitledControl(
            label: label,
            control: OnLine(
                line: 13, standsOut: false,
                control: Button {
                    open = true
                } label: {
                    Capsule().fill(selection.wrappedValue)
                        .overlay(Capsule().strokeBorder(Color.black.opacity(0.235), lineWidth: 1))
                        .frame(width: 42, height: 18)
                        .padding(3)
                        .background(Color.primary.opacity(0.115), in: Capsule())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $open) { palette }))
    }

    private var palette: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach([Color.black, .gray, .white], id: \.self) { color in
                    swatch(color)
                }
            }
            ForEach(0..<3, id: \.self) { shade in
                HStack(spacing: 4) {
                    ForEach(hues, id: \.self) { hue in swatch(choice(hue, shade)) }
                }
            }
        }
        .padding(10)
    }

    private func swatch(_ color: Color) -> some View {
        Button {
            selection.wrappedValue = color
            open = false
        } label: {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 18, height: 18)
        }
        .buttonStyle(.plain)
    }
}
extension ColorPicker where Label == Text {
    public init<S: StringProtocol>(_ title: S, selection: Binding<Color>, supportsOpacity: Bool = true) {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(title) }
    }
}

// MARK: Text editor

/// Several lines of text to edit: an AppKit text view in a scroll view.
public struct TextEditor: NSViewRepresentable {
    let text: Binding<String>
    public init(text: Binding<String>) { self.text = text }

    @MainActor public final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        init(_ text: Binding<String>) { self.text = text }
        public func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView, view.string != text.wrappedValue else { return }
            text.wrappedValue = view.string
        }
    }

    public func makeCoordinator() -> Coordinator { Coordinator(text) }
    public func makeNSView(context: NSViewRepresentableContext<TextEditor>) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        guard let view = scroll.documentView as? NSTextView else { return scroll }
        view.delegate = context.coordinator
        view.drawsBackground = false
        view.string = text.wrappedValue
        return scroll
    }
    public func updateNSView(_ scroll: NSScrollView, context: NSViewRepresentableContext<TextEditor>) {
        context.coordinator.text = text
        guard let view = scroll.documentView as? NSTextView, view.string != text.wrappedValue else { return }
        view.string = text.wrappedValue
    }
}

// MARK: Canvas

/// What a canvas's renderer draws with: shapes filled and lined in a colour or style, in the canvas's own space.
@MainActor public struct GraphicsContext {
    /// What a gradient may do besides run straight from its start to its end.
    public struct GradientOptions: OptionSet, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        /// Blend the colours as light rather than in the gradient's own space.
        public static let linearColor = GradientOptions(rawValue: 1 << 0)
        /// (accepted; has no effect on what is drawn here)
        public static let mirror = GradientOptions(rawValue: 1 << 1)
    }
    public struct Shading: Sendable {
        /// The style over a canvas of a size.
        let style: @Sendable (CGSize) -> AnyShapeStyle
        /// Whether its places are the canvas's own; else it runs over the box of what it paints.
        var isOfCanvas = false
        public static func color(_ color: Color) -> Shading { style(color) }
        public static func style<S: ShapeStyle>(_ style: S) -> Shading {
            let style = AnyShapeStyle(style)
            return Shading { _ in style }
        }
    }
    var ops: [(Path, Shading, StrokeStyle?, FillStyle)] = []
    private var transform = CGAffineTransform.identity

    /// Turns what is drawn after this by `angle` about the canvas's origin (its top left).
    public mutating func rotate(by angle: Angle) {
        let (c, s) = (cos(angle.radians), sin(angle.radians))
        let turn = CGAffineTransform(a: c, b: s, c: -s, d: c, tx: 0, ty: 0)
        transform = turn.concatenating(transform)
    }
    private func placed(_ path: Path) -> Path { path.applying(transform) }

    public mutating func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) {
        ops.append((placed(path), shading, nil, style))
    }
    public mutating func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) {
        ops.append((placed(path), shading, style, FillStyle()))
    }
    public mutating func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) {
        stroke(path, with: shading, style: StrokeStyle(lineWidth: lineWidth))
    }
}

/// A view the app draws on: its renderer is given a graphics context and the size, and what it draws shows in the rect.
public struct Canvas<Symbols: View>: Primitive {
    let renderer: @MainActor (inout GraphicsContext, CGSize) -> Void
    public init(
        opaque: Bool = false, colorMode: ColorRenderingMode = .nonLinear, rendersAsynchronously: Bool = false,
        renderer: @escaping @MainActor (inout GraphicsContext, CGSize) -> Void, @ViewBuilder symbols: () -> Symbols
    ) {
        self.renderer = renderer
    }
    func nodes(_ context: Context) -> [Node] {
        let renderer = renderer
        let tint = context.environment.tint
        let placing = context.placing
        return [
            DrawnNode(
                { proposal, _ in
                    CGSize(
                        width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 10,
                        height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? 10)
                },
                { rect, canvas in
                    let rect = placing.frame(rect)
                    var drawing = GraphicsContext()
                    renderer(&drawing, rect.size)
                    canvas.clipped(rect) { canvas in
                        for (path, shading, stroke, fill) in drawing.ops {
                            let moved = path.offsetBy(dx: rect.minX, dy: rect.minY)
                            canvas.paintPath(
                                moved, shading.style(rect.size), stroke: stroke, eoFill: fill.isEOFilled, tint: tint,
                                in: shading.isOfCanvas ? rect : moved.boundingRect)
                        }
                    }
                })
        ]
    }
}
extension Canvas where Symbols == EmptyView {
    public init(
        opaque: Bool = false, colorMode: ColorRenderingMode = .nonLinear, rendersAsynchronously: Bool = false,
        renderer: @escaping @MainActor (inout GraphicsContext, CGSize) -> Void
    ) {
        self.init(
            opaque: opaque, colorMode: colorMode, rendersAsynchronously: rendersAsynchronously, renderer: renderer
        ) { EmptyView() }
    }
}
public enum ColorRenderingMode: Sendable { case nonLinear, linear, extendedLinear }

extension Color {
    /// A colour from hue, saturation and brightness, each from 0 to 1.
    public init(hue: Double, saturation: Double, brightness: Double, opacity: Double = 1) {
        let h = (hue - hue.rounded(.down)) * 6
        let c = brightness * saturation
        let x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1))
        let m = brightness - c
        let (r, g, b): (Double, Double, Double) =
            switch Int(h) {
            case 0: (c, x, 0)
            case 1: (x, c, 0)
            case 2: (0, c, x)
            case 3: (0, x, c)
            case 4: (x, 0, c)
            default: (c, 0, x)
            }
        self.init(nsColor: NSColor(srgbRed: r + m, green: g + m, blue: b + m, alpha: opacity))
    }
}
