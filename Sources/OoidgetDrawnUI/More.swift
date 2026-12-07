public import Foundation
import OoidgetAppKit

// More of SwiftUI's small types and modifiers: toolbars' items, animations by name, materials, transactions, hover with
// its place, and those that change nothing drawn here.

// MARK: Toolbars

public struct ToolbarItemPlacement: Sendable {
    let name: String
    public static let automatic = ToolbarItemPlacement(name: "automatic")
    public static let principal = ToolbarItemPlacement(name: "principal")
    public static let navigation = ToolbarItemPlacement(name: "navigation")
    public static let primaryAction = ToolbarItemPlacement(name: "primaryAction")
    public static let secondaryAction = ToolbarItemPlacement(name: "secondaryAction")
    public static let status = ToolbarItemPlacement(name: "status")
    public static let cancellationAction = ToolbarItemPlacement(name: "cancellationAction")
    public static let confirmationAction = ToolbarItemPlacement(name: "confirmationAction")
    public static let destructiveAction = ToolbarItemPlacement(name: "destructiveAction")
}

/// One item of a toolbar.
public struct ToolbarItem<Content: View>: View {
    let content: Content
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.content = content()
    }
    public var body: some View { content }
}

public struct SpacerSizing: Sendable {
    public static let fixed = SpacerSizing()
    public static let flexible = SpacerSizing()
}
/// A gap between toolbar items.
public struct ToolbarSpacer: View {
    let sizing: SpacerSizing
    public init(_ sizing: SpacerSizing = .flexible, placement: ToolbarItemPlacement = .automatic) {
        self.sizing = sizing
    }
    public var body: some View { Spacer().frame(width: 8) }
}

public struct Visibility2: Sendable {}

extension View {
    public func toolbarBackgroundVisibility(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        environment(changing: { _ in })
    }
}
public struct ToolbarPlacement: Sendable {
    public static let windowToolbar = ToolbarPlacement()
    public static let automatic = ToolbarPlacement()
}

// MARK: Navigation

public struct NavigationSplitViewVisibility: Sendable, Equatable {
    let name: String
    public static let automatic = NavigationSplitViewVisibility(name: "automatic")
    public static let all = NavigationSplitViewVisibility(name: "all")
    public static let doubleColumn = NavigationSplitViewVisibility(name: "doubleColumn")
    public static let detailOnly = NavigationSplitViewVisibility(name: "detailOnly")
}

extension NavigationSplitView {
    /// With the columns that show named: a sidebar that is not among them is left out.
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>, @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, detail: detail)
        visibility = columnVisibility
    }
}

public struct SidebarListStyle: ListStyle { public init() {} }
extension ListStyle where Self == SidebarListStyle {
    public static var sidebar: SidebarListStyle { .init() }
}

extension View {
    public func navigationSubtitle<S: StringProtocol>(_ subtitle: S) -> some View { environment(changing: { _ in }) }
}

// MARK: Animations and transactions

extension Animation {
    public static var `default`: Animation { Animation() }
    public static var smooth: Animation { Animation() }
    public static var bouncy: Animation { Animation() }
    public static func smooth(duration: Double) -> Animation { Animation() }
    public static func bouncy(duration: Double) -> Animation { Animation() }
    public static func spring() -> Animation { Animation() }
    public static func spring(response: Double, dampingFraction: Double = 0.825, blendDuration: Double = 0) -> Animation
    {
        Animation()
    }
    public static func spring(duration: Double, bounce: Double = 0) -> Animation { Animation() }
    public static func interpolatingSpring(stiffness: Double, damping: Double) -> Animation { Animation() }
    public static func easeIn(duration: Double) -> Animation { Animation() }
    public static func easeInOut(duration: Double) -> Animation { Animation() }
    public static var easeIn: Animation { Animation() }
    public static var easeOut: Animation { Animation() }
    public static var easeInOut: Animation { Animation() }
    public static var linear: Animation { Animation() }
    public func delay(_ delay: Double) -> Animation { self }
    public func speed(_ speed: Double) -> Animation { self }
    public func repeatCount(_ count: Int, autoreverses: Bool = true) -> Animation { self }
}

extension Transaction {
    /// Nothing is animated: the flag is kept for the app to say it.
    public var disablesAnimations: Bool {
        get { false }
        set {}
    }
    public var animation: Animation? {
        get { nil }
        set {}
    }
}
@MainActor public func withTransaction<Result>(_ transaction: Transaction, _ body: () throws -> Result) rethrows
    -> Result
{
    try body()
}
extension View {
    public func transaction(_ body: @escaping (inout Transaction) -> Void) -> some View {
        environment(changing: { _ in })
    }
}

public struct LocalizedStringKey: ExpressibleByStringLiteral, Sendable {
    let key: String
    public init(_ key: String) { self.key = key }
    public init(stringLiteral value: String) { key = value }
}
extension Text {
    public init(_ key: LocalizedStringKey) { self.init(verbatim: key.key) }
}

// MARK: Materials and styles

extension ShapeStyle where Self == Material {
    private static func material(_ opacity: Double) -> Material {
        Material(_color: Color(nsColor: .windowBackgroundColor).opacity(opacity))
    }
    public static var ultraThinMaterial: Material { material(0.5) }
    public static var thinMaterial: Material { material(0.65) }
    public static var regularMaterial: Material { material(0.8) }
    public static var thickMaterial: Material { material(0.9) }
    public static var ultraThickMaterial: Material { material(0.96) }
}
extension ShapeStyle where Self == HierarchicalShapeStyle {
    public static var separator: HierarchicalShapeStyle { .init(_color: .separator) }
    public static var fill: HierarchicalShapeStyle { .init(_color: Color(nsColor: .tertiarySystemFill)) }
}
extension ShapeStyle where Self == Color {
    public static var background: Color { Color(nsColor: .windowBackgroundColor) }
}

/// A gradient out from a point: drawn as one down the box from the centre's colour to the edge's.
public struct RadialGradient: ShapeStyle {
    let gradient: LinearGradient
    public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        gradient = LinearGradient(colors: colors, startPoint: center, endPoint: .bottom)
    }
    public init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.gradient = LinearGradient(stops: gradient.stops, startPoint: center, endPoint: .bottom)
    }
    public var _color: Color { gradient._color }
    public var _gradient: LinearGradient? { gradient }
}

extension Alignment {
    public static let topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom)
    public static let bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom)
}

extension Glass {
    public func interactive(_ isEnabled: Bool = true) -> Glass { self }
    public func tint(_ color: Color?) -> Glass { self }
}
/// Glass shapes that merge: each is drawn alone here.
public struct GlassEffectContainer<Content: View>: View {
    let content: Content
    public init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { content }
}

extension LabelStyle where Self == IconOnlyLabelStyle {
    public static var titleAndIcon: TitleAndIconLabelStyle { .init() }
}
public struct TitleAndIconLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}

// MARK: Views changed by what is said, mostly not drawn here

extension View {
    public func fontWeight(_ weight: Font.Weight?) -> some View {
        environment(changing: { if let weight { $0.font = ($0.font ?? .body).weight(weight) } })
    }
    public func tracking(_ tracking: CGFloat) -> some View { environment(changing: { _ in }) }
    public func border<S: ShapeStyle>(_ content: S, width: CGFloat = 1) -> some View {
        overlay { Rectangle().strokeBorder(content, lineWidth: width) }
    }
    public func brightness(_ amount: Double) -> some View { environment(changing: { _ in }) }
    public func imageScale(_ scale: ImageScale) -> some View { environment(changing: { _ in }) }
    public func rotation3DEffect(_ angle: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat)) -> some View {
        rotationEffect(angle)
    }
    public func accessibilityHidden(_ hidden: Bool) -> some View { environment(changing: { _ in }) }
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View {
        environment(changing: { _ in })
    }
    public func accessibilityRepresentation<V: View>(@ViewBuilder representation: () -> V) -> some View {
        environment(changing: { _ in })
    }
    public func coordinateSpace(name: String) -> some View { environment(changing: { _ in }) }
    public func focusEffectDisabled(_ disabled: Bool = true) -> some View { environment(changing: { _ in }) }
    public func matchedGeometryEffect<ID: Hashable>(id: ID, in namespace: Namespace.ID, isSource: Bool = true)
        -> some View
    { environment(changing: { _ in }) }
    public func scrollContentBackground(_ visibility: Visibility) -> some View { environment(changing: { _ in }) }
    public func scrollEdgeEffectStyle(_ style: ScrollEdgeEffectStyle?, for edges: Edge.Set) -> some View {
        environment(changing: { _ in })
    }
    public func onScrollPhaseChange(_ action: @escaping (ScrollPhase, ScrollPhase) -> Void) -> some View {
        environment(changing: { _ in })
    }
    public func onScrollGeometryChange<T: Equatable>(
        for type: T.Type, of transform: @escaping (ScrollGeometry) -> T, action: @escaping (T, T) -> Void
    ) -> some View { environment(changing: { _ in }) }

    /// A view along an edge of this one, which gives up that room.
    public func safeAreaInset<V: View>(
        edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        let inset = content()
        return VStack(alignment: alignment, spacing: spacing ?? 0) {
            if edge == .top { inset }
            self
            if edge == .bottom { inset }
        }
    }
    public func safeAreaInset<V: View>(
        edge: HorizontalEdge, alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        let inset = content()
        return HStack(alignment: alignment, spacing: spacing ?? 0) {
            if edge == .leading { inset }
            self
            if edge == .trailing { inset }
        }
    }
}
public enum VerticalEdge: Sendable { case top, bottom }
public enum HorizontalEdge: Sendable { case leading, trailing }
public enum ImageScale: Sendable { case small, medium, large }
public enum AccessibilityChildBehavior: Sendable { case ignore, contain, combine }
public struct ScrollEdgeEffectStyle: Sendable {
    public static let automatic = ScrollEdgeEffectStyle()
    public static let soft = ScrollEdgeEffectStyle()
    public static let hard = ScrollEdgeEffectStyle()
}
public enum ScrollPhase: Sendable { case idle, tracking, interacting, decelerating, animating }
public struct ScrollGeometry: Equatable, Sendable {
    public var contentOffset: CGPoint
    public var contentSize: CGSize
    public var containerSize: CGSize
}
extension ScrollIndicatorVisibility {
    public static let automatic = ScrollIndicatorVisibility()
}
extension Image {
    public enum TemplateRenderingMode: Sendable { case template, original }
    public func renderingMode(_ mode: TemplateRenderingMode?) -> Image { self }
}
extension DragGesture.Value {
    /// Where the drag would end at its speed: here, where it is.
    public var predictedEndTranslation: CGSize { translation }
    public var predictedEndLocation: CGPoint { location }
}

// MARK: Hover with its place

public enum HoverPhase: Equatable, Sendable {
    case active(CGPoint)
    case ended
}

extension View {
    /// The pointer over the view, told where it is in the view's own space each time it moves.
    public func onContinuousHover(
        coordinateSpace: some Sendable = (), perform action: @escaping @MainActor (HoverPhase) -> Void
    ) -> some View {
        wrapped { node, context in
            let id = context.path + "/continuous-hover"
            return AroundNode(node) { node, rect, canvas in
                canvas.region(id, rect) {
                    $0.hover = { inside in if !inside { action(.ended) } }
                    $0.moved = { point in action(.active(CGPoint(x: point.x - rect.minX, y: point.y - rect.minY))) }
                }
                node.place(rect, &canvas)
            }
        }
    }
}

extension View {
    /// Between a fewest and a most lines: the most is the limit.
    public func lineLimit(_ limits: ClosedRange<Int>) -> some View { lineLimit(limits.upperBound) }
    public func lineLimit(_ limits: PartialRangeFrom<Int>) -> some View { lineLimit(nil) }
    public func lineLimit(_ limits: PartialRangeThrough<Int>) -> some View { lineLimit(limits.upperBound) }
    public func toolbar(removing item: ToolbarDefaultItemKind?) -> some View { environment(changing: { _ in }) }
}
public enum ToolbarDefaultItemKind: Sendable { case title, sidebarToggle }

/// Glass-edged buttons: drawn as the bordered ones.
public struct GlassButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .bordered }
}
public struct GlassProminentButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .prominent }
}
extension PrimitiveButtonStyle where Self == GlassButtonStyle {
    public static var glass: GlassButtonStyle { .init() }
}
extension PrimitiveButtonStyle where Self == GlassProminentButtonStyle {
    public static var glassProminent: GlassProminentButtonStyle { .init() }
}
