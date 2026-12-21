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
        @SliderTickBuilder<V> ticks: () -> some SliderTickContent<V>,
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
        @ViewBuilder label: () -> Label, onIncrement: (@MainActor () -> Void)?,
        onDecrement: (@MainActor () -> Void)?, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged, label: label)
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
    typealias AnimatableData = EmptyAnimatableData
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
    public init<V: Strideable>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(titleKey) }
    }
    @_disfavoredOverload public init<V: Strideable>(
        _ titleResource: LocalizedStringResource, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol, V: Strideable>(
        _ title: S, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(title) }
    }
    public init(
        _ titleKey: LocalizedStringKey, onIncrement: (@MainActor () -> Void)?, onDecrement: (@MainActor () -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged) {
            Text(titleKey)
        }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, onIncrement: (@MainActor () -> Void)?,
        onDecrement: (@MainActor () -> Void)?, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged) {
            Text(titleResource)
        }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, onIncrement: (@MainActor () -> Void)?, onDecrement: (@MainActor () -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged) {
            Text(title)
        }
    }
    public init<V: Strideable>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, in range: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged) { Text(titleKey) }
    }
    @_disfavoredOverload public init<V: Strideable>(
        _ titleResource: LocalizedStringResource, value: Binding<V>, in range: ClosedRange<V>,
        step: V.Stride = 1, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged) {
            Text(titleResource)
        }
    }
    @_disfavoredOverload public init<S: StringProtocol, V: Strideable>(
        _ title: S, value: Binding<V>, in range: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged) { Text(title) }
    }
    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey, value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(titleKey) }
    }
    @_disfavoredOverload public init<F: ParseableFormatStyle>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1,
        format: F, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol, F: ParseableFormatStyle>(
        _ title: S, value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, step: step, onEditingChanged: onEditingChanged) { Text(title) }
    }
    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey, value: Binding<F.FormatInput>, in range: ClosedRange<F.FormatInput>,
        step: F.FormatInput.Stride = 1, format: F, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged) { Text(titleKey) }
    }
    @_disfavoredOverload public init<F: ParseableFormatStyle>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput>, in range: ClosedRange<F.FormatInput>,
        step: F.FormatInput.Stride = 1, format: F, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: BinaryFloatingPoint, F.FormatOutput == String {
        self.init(value: value, in: range, step: step, onEditingChanged: onEditingChanged) { Text(titleResource) }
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
    public init(selection: Binding<CGColor>, supportsOpacity: Bool = true, @ViewBuilder label: () -> Label) {
        self.init(
            selection: Binding(
                get: { Color(cgColor: selection.wrappedValue) },
                set: { new in
                    if let color = new.cgColor { selection.wrappedValue = color }
                }),
            supportsOpacity: supportsOpacity, label: label)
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
    public init(_ titleKey: LocalizedStringKey, selection: Binding<Color>, supportsOpacity: Bool = true) {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Color>, supportsOpacity: Bool = true
    ) {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, selection: Binding<Color>, supportsOpacity: Bool = true
    ) {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(title) }
    }
    public init(_ titleKey: LocalizedStringKey, selection: Binding<CGColor>, supportsOpacity: Bool = true) {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, selection: Binding<CGColor>, supportsOpacity: Bool = true
    ) {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, selection: Binding<CGColor>, supportsOpacity: Bool = true
    ) {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(title) }
    }
}

// MARK: Text editor

/// Several lines of text to edit: an AppKit text view in a scroll view.
public struct TextEditor: NSViewRepresentable {
    let text: Binding<String>
    public init(text: Binding<String>) { self.text = text }
    public init(text: Binding<String>, selection: Binding<TextSelection?>) { self.init(text: text) }
    public init(text: Binding<AttributedString>, selection: Binding<AttributedTextSelection>? = nil) {
        self.init(
            text: Binding(
                get: { String(text.wrappedValue.characters) },
                set: { text.wrappedValue = AttributedString($0) }))
    }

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
    /// How what is drawn is blended with what is under it.
    public struct BlendMode: Equatable, RawRepresentable, Sendable {
        public var rawValue: Int32
        public init(rawValue: Int32) { self.rawValue = rawValue }
        public static let normal = BlendMode(rawValue: 0)
        public static let multiply = BlendMode(rawValue: 1)
        public static let screen = BlendMode(rawValue: 2)
        public static let overlay = BlendMode(rawValue: 3)
        public static let darken = BlendMode(rawValue: 4)
        public static let lighten = BlendMode(rawValue: 5)
        public static let colorDodge = BlendMode(rawValue: 6)
        public static let colorBurn = BlendMode(rawValue: 7)
        public static let softLight = BlendMode(rawValue: 8)
        public static let hardLight = BlendMode(rawValue: 9)
        public static let difference = BlendMode(rawValue: 10)
        public static let exclusion = BlendMode(rawValue: 11)
        public static let hue = BlendMode(rawValue: 12)
        public static let saturation = BlendMode(rawValue: 13)
        public static let color = BlendMode(rawValue: 14)
        public static let luminosity = BlendMode(rawValue: 15)
        public static let plusDarker = BlendMode(rawValue: 16)
        public static let plusLighter = BlendMode(rawValue: 17)
        public static let clear = BlendMode(rawValue: 18)
        public static let copy = BlendMode(rawValue: 19)
        public static let sourceIn = BlendMode(rawValue: 20)
        public static let sourceOut = BlendMode(rawValue: 21)
        public static let sourceAtop = BlendMode(rawValue: 22)
        public static let destinationOver = BlendMode(rawValue: 23)
        public static let destinationIn = BlendMode(rawValue: 24)
        public static let destinationOut = BlendMode(rawValue: 25)
        public static let destinationAtop = BlendMode(rawValue: 26)
        public static let xor = BlendMode(rawValue: 27)
    }
    /// Choices for a blur.
    public struct BlurOptions: OptionSet, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public static let opaque = BlurOptions(rawValue: 1 << 0)
        public static let dithersResult = BlurOptions(rawValue: 1 << 1)
    }
    /// Choices for a clip.
    public struct ClipOptions: OptionSet, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public static let inverse = ClipOptions(rawValue: 1 << 0)
    }
    /// Choices for a filter.
    public struct FilterOptions: OptionSet, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public static let linearColor = FilterOptions(rawValue: 1 << 0)
    }
    /// Choices for a shadow.
    public struct ShadowOptions: OptionSet, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public static let shadowAbove = ShadowOptions(rawValue: 1 << 0)
        public static let shadowOnly = ShadowOptions(rawValue: 1 << 1)
        public static let invertsAlpha = ShadowOptions(rawValue: 1 << 2)
        public static let disablesGroup = ShadowOptions(rawValue: 1 << 3)
    }
    /// A change of colour or shape applied to what is drawn after it.
    public struct Filter {
        enum Kind: Equatable {
            case empty
            case blur, brightness, contrast, grayscale, saturation, hueRotation, invert, luminance
            case shadow, colorMatrix, projection
            static func == (a: Kind, b: Kind) -> Bool {
                switch (a, b) {
                case (.empty, .empty), (.blur, .blur), (.brightness, .brightness), (.contrast, .contrast),
                    (.grayscale, .grayscale), (.saturation, .saturation), (.hueRotation, .hueRotation),
                    (.invert, .invert), (.luminance, .luminance), (.shadow, .shadow), (.colorMatrix, .colorMatrix),
                    (.projection, .projection):
                    return true
                default:
                    return false
                }
            }
        }
        var kind: Kind = .empty
        var amount: Double = 0
        var colorMatrix = ColorMatrix()
        var projection = ProjectionTransform()
        var shadow = (color: Color.black, radius: CGFloat(0), x: CGFloat(0), y: CGFloat(0))
        var blendMode: BlendMode = .normal
        var options: ShadowOptions = []

        public static func alphaMultiply(_ color: Color) -> Filter { Filter(kind: .colorMatrix) }
        public static func alphaThreshold(min: Double, max: Double = 1, color: Color = .black) -> Filter {
            Filter(kind: .colorMatrix)
        }
        public static func blur(radius: CGFloat, options: BlurOptions = .init()) -> Filter {
            var filter = Filter(kind: .blur)
            filter.amount = Double(radius)
            return filter
        }
        public static func brightness(_ amount: Double) -> Filter {
            var filter = Filter(kind: .brightness)
            filter.amount = amount
            return filter
        }
        public static func colorInvert(_ amount: Double = 1) -> Filter {
            var filter = Filter(kind: .invert)
            filter.amount = amount
            return filter
        }
        public static func colorMatrix(_ matrix: ColorMatrix, isPremultiplied: Bool) -> Filter {
            var filter = Filter(kind: .colorMatrix)
            filter.colorMatrix = matrix
            return filter
        }
        public static func colorMatrix(_ matrix: ColorMatrix) -> Filter {
            colorMatrix(matrix, isPremultiplied: false)
        }
        public static func colorMultiply(_ color: Color) -> Filter { Filter(kind: .colorMatrix) }
        public static func colorShader(_ shader: Shader) -> Filter { Filter(kind: .empty) }
        public static func contrast(_ amount: Double) -> Filter {
            var filter = Filter(kind: .contrast)
            filter.amount = amount
            return filter
        }
        public static func distortionShader(_ shader: Shader, maxSampleOffset: CGSize) -> Filter {
            Filter(kind: .empty)
        }
        public static func grayscale(_ amount: Double) -> Filter {
            var filter = Filter(kind: .grayscale)
            filter.amount = amount
            return filter
        }
        public static func hueRotation(_ angle: Angle) -> Filter {
            var filter = Filter(kind: .hueRotation)
            filter.amount = angle.degrees
            return filter
        }
        public static func layerShader(_ shader: Shader, maxSampleOffset: CGSize) -> Filter { Filter(kind: .empty) }
        public static var luminanceToAlpha: Filter { Filter(kind: .luminance) }
        public static func projectionTransform(_ transform: ProjectionTransform) -> Filter {
            var filter = Filter(kind: .projection)
            filter.projection = transform
            return filter
        }
        public static func saturation(_ amount: Double) -> Filter {
            var filter = Filter(kind: .saturation)
            filter.amount = amount
            return filter
        }
        public static func shadow(
            color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0, blendMode: BlendMode = .normal,
            options: ShadowOptions = .init()
        ) -> Filter {
            var filter = Filter(kind: .shadow)
            filter.shadow = (color, radius, x, y)
            filter.blendMode = blendMode
            filter.options = options
            return filter
        }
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
    /// An image as a canvas resolves it to draw.
    public struct ResolvedImage {
        public var baseline: CGFloat = 0
        public var shading: Shading?
        public var size: CGSize
        public init(size: CGSize) { self.size = size }
    }
    /// A symbol as a canvas resolves it to draw.
    public struct ResolvedSymbol {
        public var size: CGSize
        public init(size: CGSize) { self.size = size }
    }
    /// Words as a canvas resolves them to draw.
    public struct ResolvedText {
        let string: String
        let font: Font
        public var shading: Shading
        public init(string: String, font: Font, shading: Shading) {
            self.string = string
            self.font = font
            self.shading = shading
        }
        public func measure(in size: CGSize) -> CGSize {
            let width = Double(string.count) * font.size * 0.6
            let height = font.line.height
            let fitWidth = size.width.isFinite ? min(width, Double(size.width)) : width
            let fitHeight = size.height.isFinite ? min(height, Double(size.height)) : height
            return CGSize(width: max(0, fitWidth), height: max(0, fitHeight))
        }
        public func firstBaseline(in size: CGSize) -> CGFloat {
            min(CGFloat(font.line.baseline), max(0, size.height))
        }
        public func lastBaseline(in size: CGSize) -> CGFloat {
            max(0, min(size.height, size.height - CGFloat(font.line.height - font.line.baseline)))
        }
    }
    struct Operation {
        enum Kind {
            case fill(Path, Shading, FillStyle)
            case stroke(Path, Shading, StrokeStyle)
            case text(String, CGPoint, Font, Shading)
        }
        var kind: Kind
        var opacity: Double
        var clip: Path?
    }
    private final class OperationStore {
        var ops: [Operation] = []
    }
    private let store = OperationStore()
    var ops: [Operation] {
        get { store.ops }
        nonmutating set { store.ops = newValue }
    }
    public var blendMode: BlendMode = .normal
    public var opacity: Double = 1
    public var transform: CGAffineTransform = .identity
    public var environment = EnvironmentValues()
    private var clipBounds: CGRect?
    private var activeClip: Path?
    var filters: [(Filter, FilterOptions)] = []
    public var clipBoundingRect: CGRect {
        clipBounds
            ?? CGRect(x: -CGFloat.infinity, y: -CGFloat.infinity, width: CGFloat.infinity, height: CGFloat.infinity)
    }

    public init() {}

    /// Turns what is drawn after this by `angle` about the canvas's origin (its top left).
    public mutating func rotate(by angle: Angle) {
        let (c, s) = (cos(angle.radians), sin(angle.radians))
        let turn = CGAffineTransform(a: c, b: s, c: -s, d: c, tx: 0, ty: 0)
        transform = turn.concatenating(transform)
    }
    public mutating func translateBy(x: CGFloat, y: CGFloat) {
        transform = CGAffineTransform(translationX: x, y: y).concatenating(transform)
    }
    public mutating func scaleBy(x: CGFloat, y: CGFloat) {
        transform = CGAffineTransform(scaleX: x, y: y).concatenating(transform)
    }
    public mutating func concatenate(_ transform: CGAffineTransform) {
        self.transform = transform.concatenating(self.transform)
    }
    private func placed(_ path: Path) -> Path { path.applying(transform) }
    private func point(_ point: CGPoint) -> CGPoint { point.applying(transform) }
    private func append(_ kind: Operation.Kind) {
        store.ops.append(Operation(kind: kind, opacity: opacity, clip: activeClip))
    }

    public func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) {
        append(.fill(placed(path), shading, style))
    }
    public func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) {
        append(.stroke(placed(path), shading, style))
    }
    public func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) {
        stroke(path, with: shading, style: StrokeStyle(lineWidth: lineWidth))
    }
    public mutating func clip(to path: Path, style: FillStyle = FillStyle(), options: ClipOptions = .init()) {
        let outline = placed(path)
        activeClip = outline
        if !options.contains(.inverse) {
            let bounds = outline.boundingRect
            clipBounds = clipBounds.map { $0.intersection(bounds) } ?? bounds
        }
    }
    private func subcontext(multiplyingOpacity factor: Double = 1) -> GraphicsContext {
        var layer = GraphicsContext()
        layer.environment = environment
        layer.transform = transform
        layer.opacity = opacity * factor
        layer.blendMode = blendMode
        layer.activeClip = activeClip
        layer.clipBounds = clipBounds
        layer.filters = filters
        return layer
    }
    public mutating func clipToLayer(
        opacity: Double = 1, options: ClipOptions = .init(),
        content: (inout GraphicsContext) throws -> Void
    ) throws {
        var layer = subcontext(multiplyingOpacity: opacity)
        try content(&layer)
        store.ops += layer.ops
    }
    public func drawLayer(content: (inout GraphicsContext) throws -> Void) rethrows {
        var layer = subcontext()
        try content(&layer)
        store.ops += layer.ops
    }
    public mutating func addFilter(_ filter: Filter, options: FilterOptions = .init()) {
        filters.append((filter, options))
    }
    public func withCGContext(content: (CGContext) throws -> Void) rethrows {
        try content(CGContext())
    }

    public func resolve(_ shading: Shading) -> Shading { shading }
    public func resolve(_ image: Image) -> ResolvedImage {
        ResolvedImage(size: image.picture?.size ?? CGSize(width: 16, height: 16))
    }
    public func resolve(_ text: Text) -> ResolvedText {
        let font = text.spans.first?.font ?? environment.font ?? .standard
        return ResolvedText(
            string: text.string, font: font, shading: .color(environment.foreground?._color ?? .primary))
    }
    public func resolveSymbol<T: Hashable>(id: T) -> ResolvedSymbol? { nil }

    public func draw(
        _ image: Image, in rect: CGRect, style: FillStyle = FillStyle()
    ) {
        _ = style
    }
    public func draw(
        _ image: ResolvedImage, in rect: CGRect, style: FillStyle = FillStyle()
    ) {
        _ = style
    }
    public func draw(_ image: Image, at point: CGPoint, anchor: UnitPoint = .center) {
        let resolved = resolve(image)
        draw(resolved, at: point, anchor: anchor)
    }
    public func draw(_ image: ResolvedImage, at point: CGPoint, anchor: UnitPoint = .center) {
        _ = (point, anchor)
    }
    public func draw(_ symbol: ResolvedSymbol, in rect: CGRect) { _ = rect }
    public func draw(_ symbol: ResolvedSymbol, at point: CGPoint, anchor: UnitPoint = .center) {
        _ = (point, anchor)
    }
    public func draw(_ text: Text, at point: CGPoint, anchor: UnitPoint = .center) {
        let resolved = resolve(text)
        let size = resolved.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity))
        let origin = CGPoint(
            x: point.x - anchor.x * size.width, y: point.y - anchor.y * size.height)
        append(.text(resolved.string, self.point(origin), resolved.font, resolved.shading))
    }
    public func draw(_ text: ResolvedText, at point: CGPoint, anchor: UnitPoint = .center) {
        _ = (text, point, anchor)
    }
    public func draw(_ text: Text, in rect: CGRect) {
        let resolved = resolve(text)
        append(.text(resolved.string, self.point(rect.origin), resolved.font, resolved.shading))
    }
    public func draw(_ text: ResolvedText, in rect: CGRect) {
        _ = (text, rect)
    }
    public func draw(_ line: Text.Layout.Line, options: Text.Layout.DrawingOptions = .init()) {
        let words = line.runs.map(\.text).joined()
        let origin = CGPoint(
            x: line.origin.x, y: line.origin.y - line.typographicBounds.ascent)
        append(.text(words, self.point(origin), .standard, .color(environment.foreground?._color ?? .primary)))
    }
    public func draw(_ run: Text.Layout.Run, options: Text.Layout.DrawingOptions = .init()) {
        let origin = CGPoint(
            x: run.typographicBounds.origin.x, y: run.typographicBounds.origin.y - run.typographicBounds.ascent)
        append(.text(run.text, self.point(origin), .standard, .color(environment.foreground?._color ?? .primary)))
    }
    public func draw(_ slice: Text.Layout.RunSlice, options: Text.Layout.DrawingOptions = .init()) {
        let chars = Array(slice.run.text)
        let low = max(0, min(chars.count, slice.indices.lowerBound))
        let high = max(low, min(chars.count, slice.indices.upperBound))
        let words = String(chars[low..<high])
        let bounds = slice.typographicBounds
        let origin = CGPoint(x: bounds.origin.x, y: bounds.origin.y - bounds.ascent)
        append(.text(words, self.point(origin), .standard, .color(environment.foreground?._color ?? .primary)))
    }
}

/// A view the app draws on: its renderer is given a graphics context and the size, and what it draws shows in the rect.
public struct Canvas<Symbols: View>: Primitive {
    public var colorMode: ColorRenderingMode
    public var isOpaque: Bool
    public var renderer: @MainActor (inout GraphicsContext, CGSize) -> Void
    public var rendersAsynchronously: Bool
    public var symbols: Symbols
    public init(
        opaque: Bool = false, colorMode: ColorRenderingMode = .nonLinear, rendersAsynchronously: Bool = false,
        renderer: @escaping @MainActor (inout GraphicsContext, CGSize) -> Void, @ViewBuilder symbols: () -> Symbols
    ) {
        self.colorMode = colorMode
        self.isOpaque = opaque
        self.renderer = renderer
        self.rendersAsynchronously = rendersAsynchronously
        self.symbols = symbols()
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
                        for op in drawing.ops {
                            let paint: (inout PaintCanvas) -> Void = { canvas in
                                switch op.kind {
                                case .fill(let path, let shading, let fill):
                                    let moved = path.offsetBy(dx: rect.minX, dy: rect.minY)
                                    let style = AnyShapeStyle(shading.style(rect.size).opacity(op.opacity))
                                    canvas.paintPath(
                                        moved, style, stroke: nil, eoFill: fill.isEOFilled, tint: tint,
                                        in: shading.isOfCanvas ? rect : moved.boundingRect)
                                case .stroke(let path, let shading, let stroke):
                                    let moved = path.offsetBy(dx: rect.minX, dy: rect.minY)
                                    let style = AnyShapeStyle(shading.style(rect.size).opacity(op.opacity))
                                    canvas.paintPath(
                                        moved, style, stroke: stroke, eoFill: false, tint: tint,
                                        in: shading.isOfCanvas ? rect : moved.boundingRect)
                                case .text(let string, let point, let font, let shading):
                                    let at = CGPoint(x: point.x + rect.minX, y: point.y + rect.minY)
                                    canvas.text(
                                        string, x: Double(at.x), top: Double(at.y), font: font,
                                        canvas.rgba(shading.style(rect.size)._color, tint: tint))
                                }
                            }
                            if let clip = op.clip {
                                let moved = clip.offsetBy(dx: rect.minX, dy: rect.minY)
                                canvas.clipped(to: moved, in: moved.boundingRect) { paint(&$0) }
                            } else {
                                paint(&canvas)
                            }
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
