import Foundation
import OoidgetCoreGraphics

// What macOS 27 makes of each control size (pictures of the Mac: tango tasks/linux/oracle, the h4_* cases), and the parts
// its controls share.

extension ControlSize {
    /// How tall a pop-up, a segmented control or a stepper is.
    var height: Double {
        switch self {
        case .mini: 16
        case .small: 20
        case .regular: 24
        case .large: 28
        case .extraLarge: 36
        }
    }
    /// The room at each side of a bordered control's label.
    var side: Double {
        switch self {
        case .mini: 8
        case .small: 10
        case .regular: 12
        case .large: 14
        case .extraLarge: 18
        }
    }
    /// The room above and below a bordered button's label, together.
    var above: Double {
        switch self {
        case .mini: 2
        case .small: 6
        case .regular: 8
        case .large: 12
        case .extraLarge: 20
        }
    }
    /// The corner of a bordered control this tall: the large ones have round ends.
    func corner(_ height: Double) -> Double {
        switch self {
        case .mini: 4
        case .small: 5
        case .regular: 6
        case .large, .extraLarge: height / 2
        }
    }
    /// A checkbox or a radio button, and the room between it and its words.
    var box: Double {
        switch self {
        case .mini: 12
        case .small: 14
        case .regular: 16
        case .large, .extraLarge: 18
        }
    }
    var boxGap: Double {
        switch self {
        case .mini: 1
        case .small: 4
        default: 5
        }
    }
    /// The face words are set in at this size, where no other was asked for; nil for the body's.
    var font: Font? {
        switch self {
        case .mini: .mini
        case .small: .small
        default: nil
        }
    }
}

extension EnvironmentValues {
    /// For a control's title, which is as large at every control size.
    var withoutFontOfControlSize: EnvironmentValues {
        var copy = self
        if fontIsOfControlSize { copy.font = nil }
        return copy
    }
    /// For a control's own words, in a title too.
    var withFontOfControlSize: EnvironmentValues {
        guard font == nil, let own = controlSize.font else { return self }
        var copy = self
        copy.font = own
        copy.fontIsOfControlSize = true
        return copy
    }
}

extension PaintCanvas {
    /// A pointed line through a point, up or down: half as wide as this and as high as that.
    mutating func chevron(
        _ centre: CGPoint, up: Bool, half: Double, rise: Double, _ ink: _RGBA, width: Double
    ) {
        let (x, y, turn) = (Double(centre.x), Double(centre.y), up ? -rise / 2 : rise / 2)
        painter.stroke(
            ListPath([.move(x - half, y - turn), .line(x, y + turn), .line(x + half, y - turn)]), ink, width: width)
    }
    /// The grey a control that is off, or has no accent, is filled with.
    var offFill: _RGBA { pick((0x000000, 0.098), (0xffffff, 0.098)) }
    /// A bordered control's, flat as macOS 27 draws it.
    var borderedFill: _RGBA { pick((0x000000, 0.077), (0xffffff, 0.078)) }
}

/// A control's title and the control: side by side, the title 8 from it; in a form's row, at the row's two ends.
struct TitledControl<Label: View, Control: View>: Primitive {
    /// Within another row of a form the control stands before its title, this far from it.
    var leadsInForm: Double?
    let label: Label
    let control: Control

    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("control")
        inner.environment.place = .plain
        inner.environment.formColumns = false
        return titled(inner.single(control), label, leadsInForm: leadsInForm, context)
    }
}

/// A control with its title, unless it is hidden or there is none.
@MainActor func titled<Label: View>(
    _ control: Node, _ label: Label, leadsInForm: Double? = nil, _ context: Context
) -> [Node] {
    let environment = context.environment
    if environment.labelsHidden { return [control] }
    var title = context.child("label")
    title.environment = title.environment.withoutFontOfControlSize
    title.environment.place = .plain
    title.environment.formColumns = false
    let words = title.resolve(label)
    let name = words.count == 1 ? words[0] : StackNode(axis: .vertical, spacing: 8, alignment: .center, children: words)
    if environment.place == .form { return [LabeledNode(label: name, content: control, inForm: true)] }
    if words.isEmpty { return [control] }
    if environment.formColumns { return [ColumnRowNode(label: name, control: control)] }
    let leads = environment.inForm ? leadsInForm : nil
    return [
        StackNode(
            axis: .horizontal, spacing: leads ?? 8, alignment: .center,
            children: leads == nil ? [name, control] : [control, name])
    ]
}

/// A control with no words of its own, with where the words beside it stand.
struct OnLine<Control: View>: Primitive {
    let line: Double
    let standsOut: Bool
    let control: Control

    func nodes(_ context: Context) -> [Node] {
        [LineNode(context.child("control").single(control), line: line, standsOut: standsOut)]
    }
}
final class LineNode: Wrapper {
    let line: Double
    /// In a form's row it rises over the row's top.
    let standsOut: Bool
    init(_ content: Node, line: Double, standsOut: Bool) {
        self.line = line
        self.standsOut = standsOut
        super.init(content)
    }
    override var hasBaseline: Bool { true }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { line }
    override func lastBaseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { line }
}
