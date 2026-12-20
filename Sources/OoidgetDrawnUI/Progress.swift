public import Foundation

// `ProgressView` and its styles: a bar, a ring, and the spinner of work with no known end. Their measures are macOS
// 27.2's: tango's oracle, the `h4_progress_*` cases.

/// What a progress view's style is given.
public struct ProgressViewStyleConfiguration {
    public struct Label: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public struct CurrentValueLabel: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("value").resolve(view) }
    }
    /// From 0 to 1; nil where it is not known.
    public let fractionCompleted: Double?
    public var label: Label?
    public var currentValueLabel: CurrentValueLabel?
}

@MainActor @preconcurrency public protocol ProgressViewStyle {
    associatedtype Body: View
    typealias Configuration = ProgressViewStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct ProgressView<Label: View, CurrentValueLabel: View>: Primitive {
    private let configuration: ProgressViewStyleConfiguration

    private init(_ fraction: Double?, _ label: Label?, _ value: CurrentValueLabel?) {
        configuration = ProgressViewStyleConfiguration(
            fractionCompleted: fraction, label: label.map { .init(view: AnyView($0)) },
            currentValueLabel: value.map { .init(view: AnyView($0)) })
    }
    private static func fraction<V: BinaryFloatingPoint>(_ value: V?, _ total: V) -> Double? {
        value.map { value in
            let fraction = Double(value) / Double(total)
            return fraction.isFinite ? min(max(fraction, 0), 1) : 0
        }
    }

    func nodes(_ context: Context) -> [Node] {
        func styled<S: ProgressViewStyle>(_ style: S) -> Node {
            var shown = configuration
            if context.environment.labelsHidden { (shown.label, shown.currentValueLabel) = (nil, nil) }
            var own = context.child("style")
            own.environment.progressViewStyle = nil
            context.link(style, own)
            return own.single(style.makeBody(configuration: shown))
        }
        let style: any ProgressViewStyle = context.environment.progressViewStyle ?? DefaultProgressViewStyle()
        return [styled(style)]
    }

    public init<V: BinaryFloatingPoint>(
        value: V?, total: V = 1.0, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.init(Self.fraction(value, total), label(), currentValueLabel())
    }
}

extension ProgressView where CurrentValueLabel == EmptyView {
    public init(@ViewBuilder label: () -> Label) { self.init(nil, label(), nil) }
    public init<V: BinaryFloatingPoint>(value: V?, total: V = 1.0, @ViewBuilder label: () -> Label) {
        self.init(Self.fraction(value, total), label(), nil)
    }
}
extension ProgressView where Label == EmptyView, CurrentValueLabel == EmptyView {
    public init() { self.init(nil, nil, nil) }
    public init<V: BinaryFloatingPoint>(value: V?, total: V = 1.0) { self.init(Self.fraction(value, total), nil, nil) }
    /// (as it stands now: it is not watched)
    public init(_ progress: Progress) {
        self.init(progress.isIndeterminate ? nil : Self.fraction(progress.fractionCompleted, 1), nil, nil)
    }
}
extension ProgressView where Label == Text, CurrentValueLabel == EmptyView {
    public init(_ titleKey: LocalizedStringKey) { self.init(nil, Text(titleKey), nil) }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource) {
        self.init(nil, Text(titleResource), nil)
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S) { self.init(nil, Text(title), nil) }
    public init<V: BinaryFloatingPoint>(_ titleKey: LocalizedStringKey, value: V?, total: V = 1.0) {
        self.init(Self.fraction(value, total), Text(titleKey), nil)
    }
    @_disfavoredOverload public init<V: BinaryFloatingPoint>(
        _ titleResource: LocalizedStringResource, value: V?, total: V = 1.0
    ) {
        self.init(Self.fraction(value, total), Text(titleResource), nil)
    }
    @_disfavoredOverload public init<S: StringProtocol, V: BinaryFloatingPoint>(
        _ title: S, value: V?, total: V = 1.0
    ) {
        self.init(Self.fraction(value, total), Text(title), nil)
    }
}
extension ProgressView where Label == EmptyView, CurrentValueLabel == DefaultDateProgressLabel {
    public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true) {
        self.init(nil, nil, DefaultDateProgressLabel())
    }
}
extension ProgressView where CurrentValueLabel == DefaultDateProgressLabel {
    public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> Label) {
        self.init(nil, label(), DefaultDateProgressLabel())
    }
}
extension ProgressView {
    public init(
        timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.init(nil, label(), currentValueLabel())
    }
}
extension ProgressView
where
    Label == ProgressViewStyleConfiguration.Label, CurrentValueLabel == ProgressViewStyleConfiguration.CurrentValueLabel
{
    /// The progress view a style was given, for a style that adds to another.
    public init(_ configuration: ProgressViewStyleConfiguration) { self.configuration = configuration }
}

// MARK: Styles

public struct DefaultProgressViewStyle: ProgressViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        if configuration.fractionCompleted == nil {
            CircularProgressViewStyle().makeBody(configuration: configuration)
        } else {
            LinearProgressViewStyle().makeBody(configuration: configuration)
        }
    }
}
public struct LinearProgressViewStyle: ProgressViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let label = configuration.label { label }
            ProgressBar(fraction: configuration.fractionCompleted)
            if let value = configuration.currentValueLabel { value.font(.subheadline).foregroundStyle(.secondary) }
        }
    }
}
public struct CircularProgressViewStyle: ProgressViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        let value = configuration.currentValueLabel
        VStack(spacing: value == nil ? 5 : 4.5) {
            if let fraction = configuration.fractionCompleted { ProgressRing(fraction: fraction) } else { Spinner() }
            if configuration.label != nil || value != nil {
                VStack(spacing: 1.5) {
                    if let label = configuration.label { label }
                    if let value { value.font(.caption) }
                }
                .foregroundStyle(.secondary)
            }
        }
    }
}
extension ProgressViewStyle where Self == DefaultProgressViewStyle {
    public static var automatic: DefaultProgressViewStyle { .init() }
}
extension ProgressViewStyle where Self == LinearProgressViewStyle {
    public static var linear: LinearProgressViewStyle { .init() }
}
extension ProgressViewStyle where Self == CircularProgressViewStyle {
    public static var circular: CircularProgressViewStyle { .init() }
}

extension View {
    public func progressViewStyle<S: ProgressViewStyle>(_ style: S) -> some View {
        environment(changing: { $0.progressViewStyle = style })
    }
}

// MARK: What they draw

extension ControlSize {
    fileprivate var isSmall: Bool { self == .mini || self == .small }
}

/// A bar filled as far as the work is done. (Of work with no known end only the empty bar is drawn.)
struct ProgressBar: Primitive {
    let fraction: Double?
    func nodes(_ context: Context) -> [Node] {
        let small = context.environment.controlSize.isSmall
        let (height, thickness) = small ? (12.0, 6.0) : (20.0, 8.0)
        let done = fraction.map { context.mover("progress").value($0) }
        let placing = context.placing
        let tint = context.environment.tint
        return [
            DrawnNode(
                { proposal, _ in
                    CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 100, height: height)
                },
                { rect, canvas in
                    let rect = placing.frame(rect)
                    let bar = CGRect(
                        x: rect.minX, y: rect.midY - thickness / 2, width: rect.width, height: thickness)
                    canvas.fill(bar, canvas.pick((0x000000, 0.059), (0xffffff, 0.08)), radius: thickness / 2)
                    canvas.border(
                        bar, canvas.pick((0x000000, 0.07), (0xffffff, 0.039)), radius: thickness / 2, width: 0.5)
                    let value = done.map { "\(Int(($0 * 100).rounded()))%" } ?? ""
                    canvas.element("progress", "", rect, value: value)
                    guard let done else { return }
                    // (it never ends at the bar's own edge, and what is not begun shows a little)
                    let length = min(max(4, Double(bar.width) * done - 0.75), Double(bar.width))
                    let on = CGRect(x: bar.minX, y: bar.minY, width: length, height: thickness)
                    canvas.painter.fill(
                        .rounded(on, x: min(length, thickness) / 2, y: thickness / 2),
                        canvas.rgba(Color(.tint), tint: tint))
                })
        ]
    }
}

/// A ring drawn from its top, clockwise, as far as the work is done.
private struct ProgressRing: View {
    @Environment(\.controlSize) private var controlSize
    let fraction: Double
    var body: some View {
        let done = StrokeStyle(lineWidth: 5, lineCap: .round)
        ZStack {
            Circle().stroke(Color.primary.opacity(0.06), lineWidth: 5)
            if fraction > 0 {
                let part = Circle().trim(from: 0, to: fraction)
                part.stroke(Color(.tint), style: done).rotationEffect(.degrees(-90))
                part.stroke(Color.white.opacity(0.03), style: done).rotationEffect(.degrees(-90))
            }
        }
        .padding(2.5)
        .frame(width: controlSize.isSmall ? 16 : 32, height: controlSize.isSmall ? 16 : 32)
    }
}

/// Eight spokes, the darkest the one the turn has come to. It does not turn: every frame of it would be a window's.
private struct Spinner: Primitive {
    /// From the top, clockwise.
    private static let inks = [0.455, 0.52, 0.224, 0.118, 0.176, 0.25, 0.318, 0.39]
    func nodes(_ context: Context) -> [Node] {
        let size = context.environment.controlSize
        let side: Double = size == .mini ? 10 : size == .small ? 16 : 32
        let placing = context.placing
        return [
            DrawnNode(
                { _, _ in CGSize(width: side, height: side) },
                { rect, canvas in
                    let rect = placing.frame(rect)
                    let width = side / 8
                    for (step, ink) in Self.inks.enumerated() {
                        let turn = Double(step) * .pi / 4
                        func point(_ radius: Double) -> CGPoint {
                            CGPoint(
                                x: Double(rect.midX) + radius * sin(turn), y: Double(rect.midY) - radius * cos(turn))
                        }
                        canvas.line(
                            from: point(side * 3 / 16 + width / 2), to: point(side / 2 - width / 2),
                            canvas.pick((0x000000, ink), (0xffffff, ink)), width: width)
                    }
                })
        ]
    }
}
