import Foundation

/// A value that can be interpolated over time.
public protocol Animatable {
    associatedtype AnimatableData: VectorArithmetic = EmptyAnimatableData
    var animatableData: AnimatableData { get set }
}
extension Animatable where AnimatableData == EmptyAnimatableData {
    public var animatableData: EmptyAnimatableData {
        get { EmptyAnimatableData() }
        set {}
    }
}

/// A value that arithmetic can interpolate.
public protocol VectorArithmetic: AdditiveArithmetic {
    mutating func scale(by rhs: Double)
    var magnitudeSquared: Double { get }
}

/// No animatable data: a value that does not animate.
public struct EmptyAnimatableData: AdditiveArithmetic, VectorArithmetic, Equatable, Sendable {
    public init() {}
    public static var zero: EmptyAnimatableData { EmptyAnimatableData() }
    public static func + (a: EmptyAnimatableData, b: EmptyAnimatableData) -> EmptyAnimatableData { a }
    public static func - (a: EmptyAnimatableData, b: EmptyAnimatableData) -> EmptyAnimatableData { a }
    public mutating func scale(by rhs: Double) {}
    public var magnitudeSquared: Double { 0 }
}

/// The animatable data of a type-erased animation, such as a layout's or a shape's own.
public struct _AnyAnimatableData: AdditiveArithmetic, VectorArithmetic, Equatable, Sendable {
    public init() {}
    public static var zero: _AnyAnimatableData { _AnyAnimatableData() }
    public static func + (a: _AnyAnimatableData, b: _AnyAnimatableData) -> _AnyAnimatableData { a }
    public static func - (a: _AnyAnimatableData, b: _AnyAnimatableData) -> _AnyAnimatableData { a }
    public mutating func scale(by rhs: Double) {}
    public var magnitudeSquared: Double { 0 }
}

/// The outline of a text input's border.
public struct TextInputBorderShape: Animatable, Equatable, InsettableShape, Sendable {
    public typealias AnimatableData = EmptyAnimatableData
    public typealias InsetShape = TextInputBorderShape
    enum Kind: Equatable { case automatic, roundedRectangle, capsule }
    let kind: Kind
    public var animatableData = EmptyAnimatableData()
    public static var automatic: TextInputBorderShape { .init(kind: .automatic) }
    public static var roundedRectangle: TextInputBorderShape { .init(kind: .roundedRectangle) }
    public static var capsule: TextInputBorderShape { .init(kind: .capsule) }
    public var _cornerRadius: CGFloat { kind == .capsule ? -1 : 6 }
    public var _continuousCorners: Bool { kind != .capsule }
    public func path(in rect: CGRect) -> Path {
        switch kind {
        case .capsule: Capsule().path(in: rect)
        default: RoundedRectangle(cornerRadius: 6).path(in: rect)
        }
    }
    public func inset(by amount: CGFloat) -> TextInputBorderShape { self }
}

/// A text as a renderer measures it.
public struct TextProxy {
    let text: Text
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        let font = text.spans.first?.font ?? Font.standard
        let width = Double(text.string.count) * font.size * 0.6
        let height = font.line.height
        let fitWidth = proposal.width.map { Double($0.isFinite ? $0 : width) } ?? width
        let fitHeight = proposal.height.map { Double($0.isFinite ? $0 : height) } ?? height
        return CGSize(width: max(0, min(width, fitWidth)), height: max(0, min(height, fitHeight)))
    }
}

/// Draws and measures a text as the system would.
public protocol TextRenderer: Animatable {
    func draw(layout: Text.Layout, in context: inout GraphicsContext)
    func sizeThatFits(proposal: ProposedViewSize, text: TextProxy) -> CGSize
    var displayPadding: EdgeInsets { get }
}
extension TextRenderer {
    public func draw(layout: Text.Layout, in context: inout GraphicsContext) {}
    public func sizeThatFits(proposal: ProposedViewSize, text: TextProxy) -> CGSize {
        text.sizeThatFits(proposal)
    }
    public var displayPadding: EdgeInsets { EdgeInsets() }
}

/// A key an app declares for a preview's context.
public protocol PreviewContextKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

/// What a preview is given by the canvas around it.
public protocol PreviewContext {
    subscript<T: PreviewContextKey>(key: T.Type) -> T.Value { get }
}

/// Menu items that open on a long press or right click.
public struct ContextMenu<MenuItems: View> {
    let items: MenuItems
    public init(@ViewBuilder menuItems: () -> MenuItems) { items = menuItems() }
}

extension LabelStyle where Self == DefaultLabelStyle {
    public static var automatic: DefaultLabelStyle { .init() }
}

/// A label's title and icon side by side.
public struct DefaultLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.icon
            configuration.title
        }
    }
}

/// The words of a button that has no label of its own.
public struct DefaultButtonLabel: View {
    public init() {}
    public var body: some View { EmptyView() }
}

/// The date a progress view shows when it has none.
public struct DefaultDateProgressLabel: View {
    public init() {}
    public var body: some View { EmptyView() }
}

/// The label a share link shows when it has none.
public struct DefaultShareLinkLabel: View {
    public init() {}
    public var body: some View { EmptyView() }
}

/// A text editor's plain look.
public struct PlainTextEditorStyle: TextEditorStyle {
    public init() {}
    public struct Body: View {
        public var body: some View { EmptyView() }
    }
    public func makeBody(configuration: Configuration) -> Body { Body() }
}

/// A text editor's automatic look.
public struct AutomaticTextEditorStyle: TextEditorStyle {
    public init() {}
    public struct Body: View {
        public var body: some View { EmptyView() }
    }
    public func makeBody(configuration: Configuration) -> Body { Body() }
}
extension TextEditorStyle where Self == AutomaticTextEditorStyle {
    public static var automatic: AutomaticTextEditorStyle { .init() }
}
extension TextEditorStyle where Self == PlainTextEditorStyle {
    public static var plain: PlainTextEditorStyle { .init() }
}

/// A style that draws placeholder text.
public struct PlaceholderTextShapeStyle: ShapeStyle, Sendable {
    public typealias Resolved = Never
    public init() {}
    public var _color: Color { .secondary }
}

/// Text that cannot be selected.
public struct DisabledTextSelectability: TextSelectability {
    public init() {}
    public static var allowsSelection: Bool { false }
}

/// Text that can be selected.
public struct EnabledTextSelectability: TextSelectability {
    public init() {}
    public static var allowsSelection: Bool { true }
}

/// A device's hinge, and how far it is bent.
public struct DeviceHinge: Equatable, Hashable, Sendable {
    public struct Status: Equatable, Hashable, Sendable {
        public static var closed: Status { Status() }
        public static var fullyOpen: Status { Status() }
        public static var partiallyOpen: Status { Status() }
    }
    public var angle = Angle.zero
    public var status = Status()
    public init() {}
}

/// The hinge of the device a view is shown on.
public struct DeviceHingeContext: Equatable, Sendable {
    public var hinge: DeviceHinge?
    public init(hinge: DeviceHinge? = nil) { self.hinge = hinge }
}
