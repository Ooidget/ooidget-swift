public import Foundation

// `Gauge` and its styles. Their measures are macOS 27.2's: tango's oracle, the `h4_gauge_*` cases.

/// What a gauge's style is given.
public struct GaugeStyleConfiguration {
    public struct Label: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public struct CurrentValueLabel: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("value").resolve(view) }
    }
    public struct MinimumValueLabel: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("minimum").resolve(view) }
    }
    public struct MaximumValueLabel: Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("maximum").resolve(view) }
    }
    public struct MarkedValueLabel: View {
        public typealias Body = Never
        public var body: Never { fatalError("marked value labels are drawn by the gauge style") }
    }
    /// From 0 to 1, of the gauge's range.
    public var value: Double
    public var label: Label
    public var currentValueLabel: CurrentValueLabel?
    public var minimumValueLabel: MinimumValueLabel?
    public var maximumValueLabel: MaximumValueLabel?
    public var markedValueLabels: [MarkedValueLabel] = []
}

@MainActor @preconcurrency public protocol GaugeStyle {
    associatedtype Body: View
    typealias Configuration = GaugeStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct Gauge<Label: View, CurrentValueLabel: View, BoundsLabel: View, MarkedValueLabels: View>: Primitive {
    private let configuration: GaugeStyleConfiguration

    private init<V: BinaryFloatingPoint>(
        _ value: V, _ bounds: ClosedRange<V>, _ label: Label, _ current: CurrentValueLabel?, _ least: BoundsLabel?,
        _ most: BoundsLabel?
    ) {
        let part = Double(value - bounds.lowerBound) / Double(bounds.upperBound - bounds.lowerBound)
        configuration = GaugeStyleConfiguration(
            value: part.isFinite ? min(max(part, 0), 1) : 0, label: .init(view: AnyView(label)),
            currentValueLabel: current.map { .init(view: AnyView($0)) },
            minimumValueLabel: least.map { .init(view: AnyView($0)) },
            maximumValueLabel: most.map { .init(view: AnyView($0)) })
    }

    func nodes(_ context: Context) -> [Node] {
        func styled<S: GaugeStyle>(_ style: S) -> Node {
            var own = context.child("style")
            own.environment.gaugeStyle = nil
            context.link(style, own)
            return own.single(style.makeBody(configuration: configuration))
        }
        let style: any GaugeStyle = context.environment.gaugeStyle ?? DefaultGaugeStyle()
        return [styled(style)]
    }
}
extension Gauge where CurrentValueLabel == EmptyView, BoundsLabel == EmptyView, MarkedValueLabels == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label
    ) {
        self.init(value, bounds, label(), nil, nil, nil)
    }
}
extension Gauge where BoundsLabel == EmptyView, MarkedValueLabels == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.init(value, bounds, label(), currentValueLabel(), nil, nil)
    }
}
extension Gauge where MarkedValueLabels == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel, @ViewBuilder minimumValueLabel: () -> BoundsLabel,
        @ViewBuilder maximumValueLabel: () -> BoundsLabel
    ) {
        self.init(value, bounds, label(), currentValueLabel(), minimumValueLabel(), maximumValueLabel())
    }
}

extension Gauge where BoundsLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(
        value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel,
        @ViewBuilder markedValueLabels: () -> MarkedValueLabels
    ) {
        self.init(value, bounds, label(), currentValueLabel(), nil, nil)
    }
}
extension Gauge {
    public init<V: BinaryFloatingPoint>(
        value: V, in bounds: ClosedRange<V> = 0...1, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel,
        @ViewBuilder minimumValueLabel: () -> BoundsLabel, @ViewBuilder maximumValueLabel: () -> BoundsLabel,
        @ViewBuilder markedValueLabels: () -> MarkedValueLabels
    ) {
        self.init(value, bounds, label(), currentValueLabel(), minimumValueLabel(), maximumValueLabel())
    }
}

// MARK: Styles

public struct DefaultGaugeStyle: GaugeStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        LinearCapacityGaugeStyle().makeBody(configuration: configuration)
    }
}
/// A bar filled up to the value, its label over it and the value's under it.
public struct LinearCapacityGaugeStyle: GaugeStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 0) {
            configuration.label
            HStack(spacing: 8) {
                if let least = configuration.minimumValueLabel { least }
                CapacityBar(value: configuration.value)
                if let most = configuration.maximumValueLabel { most }
            }
            .padding(.top, 8)
            if let current = configuration.currentValueLabel { current.padding(.top, 5) }
        }
    }
}
/// A progress view's bar between the ends of the range.
public struct AccessoryLinearCapacityGaugeStyle: GaugeStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            if let least = configuration.minimumValueLabel { least }
            VStack(alignment: .leading, spacing: 0) {
                configuration.label
                ProgressBar(fraction: configuration.value)
                if let current = configuration.currentValueLabel {
                    current.font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let most = configuration.maximumValueLabel { most }
        }
    }
}
/// A line with a mark on it where the value is; no label but the range's ends, which stand over its height.
public struct AccessoryLinearGaugeStyle: GaugeStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            if let least = configuration.minimumValueLabel { least }
            MarkedBar(value: configuration.value)
            if let most = configuration.maximumValueLabel { most }
        }
        .font(.system(size: 17, weight: .semibold))
        .frame(height: 8)
    }
}
/// A ring open at its bottom, with a mark on it where the value is.
public struct AccessoryCircularGaugeStyle: GaugeStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        let (least, most) = (configuration.minimumValueLabel, configuration.maximumValueLabel)
        MarkedRing(value: configuration.value, sweep: least == nil && most == nil ? 270 : 240)
            .overlay {
                if let current = configuration.currentValueLabel {
                    current.font(.system(size: 24, weight: .semibold)).minimumScaleFactor(0.4).lineLimit(1)
                        .frame(width: 30, height: 30)
                }
            }
            .overlay(alignment: .bottom) {
                HStack(spacing: 14) {
                    if least == nil && most == nil { configuration.label }
                    if let least { least }
                    if let most { most }
                }
                .font(.system(size: 11, weight: .semibold)).lineLimit(1).frame(height: 16.5).padding(.bottom, 0.5)
            }
    }
}
/// A ring drawn from its top, clockwise, up to the value.
public struct AccessoryCircularCapacityGaugeStyle: GaugeStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        FilledRing(value: configuration.value).overlay {
            Group {
                if let current = configuration.currentValueLabel {
                    current.font(.system(size: 25, weight: .semibold))
                } else {
                    configuration.label.font(.system(size: 13, weight: .semibold))
                }
            }
            .minimumScaleFactor(0.4).lineLimit(1).frame(maxWidth: 42)
        }
    }
}
extension GaugeStyle where Self == DefaultGaugeStyle {
    public static var automatic: DefaultGaugeStyle { .init() }
}
extension GaugeStyle where Self == LinearCapacityGaugeStyle {
    public static var linearCapacity: LinearCapacityGaugeStyle { .init() }
}
extension GaugeStyle where Self == AccessoryLinearCapacityGaugeStyle {
    public static var accessoryLinearCapacity: AccessoryLinearCapacityGaugeStyle { .init() }
}
extension GaugeStyle where Self == AccessoryLinearGaugeStyle {
    public static var accessoryLinear: AccessoryLinearGaugeStyle { .init() }
}
extension GaugeStyle where Self == AccessoryCircularGaugeStyle {
    public static var accessoryCircular: AccessoryCircularGaugeStyle { .init() }
}
extension GaugeStyle where Self == AccessoryCircularCapacityGaugeStyle {
    public static var accessoryCircularCapacity: AccessoryCircularCapacityGaugeStyle { .init() }
}

extension View {
    public func gaugeStyle<S: GaugeStyle>(_ style: S) -> some View {
        environment(changing: { $0.gaugeStyle = style })
    }
}

// MARK: What they draw

/// A node as wide as it is offered, drawn by a closure given the value on its way to what it is now.
@MainActor private func bar(
    _ value: Double, height: Double, _ context: Context,
    _ draw: @escaping @MainActor (Double, CGRect, inout PaintCanvas) -> Void
) -> [Node] {
    // (a spring goes past its end)
    let value = min(max(context.mover("gauge").value(value), 0), 1)
    let placing = context.placing
    return [
        DrawnNode(
            { proposal, _ in
                CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 100, height: height)
            }, { draw(value, placing.frame($0), &$1) })
    ]
}

private struct CapacityBar: Primitive {
    let value: Double
    func nodes(_ context: Context) -> [Node] {
        let tint = context.environment.tint
        return bar(value, height: 16, context) { value, rect, canvas in
            canvas.fill(rect, canvas.pick((0x000000, 0.07), (0xffffff, 0.1)), radius: 2)
            let length = (Double(rect.width) * value * 2).rounded(.down) / 2
            canvas.fill(
                CGRect(x: Double(rect.minX), y: Double(rect.minY), width: length, height: Double(rect.height)),
                canvas.rgba(tint ?? .green), radius: 2)
            canvas.border(rect, canvas.pick((0x000000, 0.13), (0x000000, 0.13)), radius: 2, width: 0.5)
        }
    }
}

private struct MarkedBar: Primitive {
    let value: Double
    func nodes(_ context: Context) -> [Node] {
        let ink = context.environment.tint ?? .primary
        return bar(value, height: 8, context) { value, rect, canvas in
            let ink = canvas.rgba(ink)
            let middle = CGPoint(
                x: Double(rect.minX) + 4 + max(0, Double(rect.width) - 8) * value, y: Double(rect.midY))
            func round(_ radius: Double) -> CGRect {
                CGRect(
                    x: Double(middle.x) - radius, y: Double(middle.y) - radius, width: 2 * radius, height: 2 * radius)
            }
            // (the line stops short of the mark, around it)
            canvas.asPicture { canvas in
                canvas.fill(rect, ink, radius: 4)
                let before = canvas.painter.pushBlend(.destinationOut)
                canvas.fill(round(8), .white, radius: 8)
                canvas.painter.popBlend(before)
                canvas.fill(round(4), ink, radius: 4)
            }
        }
    }
}

/// The accessory rings: 58 across, their line 5.6 wide.
private let ring = (side: 58.0, line: 5.6, radius: 26.2)

private struct MarkedRing: View {
    @Environment(\.tint) private var tint
    let value: Double
    /// In degrees, about the bottom.
    let sweep: Double
    var body: some View {
        let ink = tint ?? .primary
        let start = 90 + (360 - sweep) / 2
        let at = (start + sweep * value) * .pi / 180
        let place = CGSize(width: ring.radius * cos(at), height: ring.radius * sin(at))
        ZStack {
            Circle().trim(from: 0, to: sweep / 360)
                .stroke(ink, style: StrokeStyle(lineWidth: ring.line, lineCap: .round)).padding(ring.line / 2)
                .rotationEffect(.degrees(start))
            Circle().fill(Color.white).frame(width: 10.5, height: 10.5).offset(place).blendMode(.destinationOut)
            Circle().fill(ink).frame(width: 5.6, height: 5.6).offset(place)
        }
        .compositingGroup().frame(width: ring.side, height: ring.side)
    }
}

private struct FilledRing: View {
    @Environment(\.tint) private var tint
    let value: Double
    var body: some View {
        let ink = tint ?? .primary
        ZStack {
            Circle().stroke(ink.opacity(0.34), lineWidth: ring.line)
            if value > 0 {
                Circle().trim(from: 0, to: value)
                    .stroke(ink, style: StrokeStyle(lineWidth: ring.line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(ring.line / 2)
        .frame(width: ring.side, height: ring.side)
    }
}
