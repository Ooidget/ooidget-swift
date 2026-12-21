public import Foundation
import OoidgetAppKit

// More of SwiftUI's small types and modifiers: animations by name, materials, transactions, hover with
// its place, and those that change nothing drawn here.

// MARK: Toolbars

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

extension NavigationSplitViewVisibility: Decodable {
    public init(from decoder: Decoder) throws {
        let name = try decoder.singleValueContainer().decode(String.self)
        guard let found = [Self.automatic, .all, .doubleColumn, .detailOnly].first(where: { $0.name == name }) else {
            throw DecodingError.dataCorruptedError(
                in: try decoder.singleValueContainer(), debugDescription: "unknown visibility \(name)")
        }
        self = found
    }
}

extension NavigationSplitView {
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>, @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content, @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, content: content, detail: detail)
        visibility = columnVisibility
    }
}
extension NavigationSplitView where Content == EmptyView {
    /// With the columns that show named: a sidebar that is not among them is left out.
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>, @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, detail: detail)
        visibility = columnVisibility
    }
}

extension View {
    public func navigationSubtitle(_ subtitle: Text) -> some View { environment(changing: { _ in }) }
    public func navigationSubtitle(_ subtitleKey: LocalizedStringKey) -> some View { environment(changing: { _ in }) }
    @_disfavoredOverload public func navigationSubtitle(_ subtitleKey: LocalizedStringResource) -> some View {
        environment(changing: { _ in })
    }
    @_disfavoredOverload public func navigationSubtitle<S: StringProtocol>(_ subtitle: S) -> some View {
        environment(changing: { _ in })
    }
}

// MARK: Materials and styles

extension ShapeStyle where Self == Material {
    public static var ultraThinMaterial: Material { .init(.ultraThin) }
    public static var thinMaterial: Material { .init(.thin) }
    public static var regularMaterial: Material { .init(.regular) }
    public static var thickMaterial: Material { .init(.thick) }
    public static var ultraThickMaterial: Material { .init(.ultraThick) }
}

extension Alignment {
    public static let topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom)
    public static let bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom)
}

extension Glass {
    public func interactive(_ isEnabled: Bool = true) -> Glass {
        var copy = self
        copy.isInteractive = isEnabled
        return copy
    }
    public func tint(_ color: Color?) -> Glass {
        var copy = self
        copy.tint = color
        return copy
    }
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
public struct TitleOnlyLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { configuration.title }
}
extension LabelStyle where Self == TitleOnlyLabelStyle {
    public static var titleOnly: TitleOnlyLabelStyle { .init() }
}

// MARK: Letter spacing

extension View {
    /// Room after every character of the words under this view; tracking counts over kerning.
    public func tracking(_ tracking: CGFloat) -> some View { environment(changing: { $0.tracking = tracking }) }
    public func kerning(_ kerning: CGFloat) -> some View { environment(changing: { $0.kerning = kerning }) }
}

// MARK: Views changed by what is said, mostly not drawn here

extension View {
    public func fontWeight(_ weight: Font.Weight?) -> some View {
        environment(changing: { $0.weight = weight?.value })
    }
    public func border<S: ShapeStyle>(_ content: S, width: CGFloat = 1) -> some View {
        overlay { Rectangle().strokeBorder(content, lineWidth: width) }
    }
    public func imageScale(_ scale: Image.Scale) -> some View { environment(changing: { _ in }) }
    public func accessibilityHidden(_ hidden: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View {
        environment(changing: { _ in })
    }
    public func accessibilityRepresentation<V: View>(@ViewBuilder representation: () -> V) -> some View {
        environment(changing: { _ in })
    }
    public func coordinateSpace<T: Hashable>(name: T) -> some View { environment(changing: { _ in }) }
    public func focusEffectDisabled(_ disabled: Bool = true) -> some View { environment(changing: { _ in }) }
    public func scrollContentBackground(_ visibility: Visibility) -> some View { environment(changing: { _ in }) }
    public func scrollEdgeEffectStyle(_ style: ScrollEdgeEffectStyle?, for edges: Edge.Set) -> some View {
        environment(changing: { _ in })
    }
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
public enum VerticalEdge: Int8, CaseIterable, Codable, Equatable, Hashable, RawRepresentable, Sendable {
    case top = 0
    case bottom = 1
}
public enum HorizontalEdge: Int8, CaseIterable, Codable, Equatable, Hashable, RawRepresentable, Sendable {
    case leading = 0
    case trailing = 1
    public struct Set: OptionSet, Hashable, Sendable {
        public typealias Element = HorizontalEdge.Set
        public typealias ArrayLiteralElement = HorizontalEdge.Set.Element
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static var leading: Set { .init(rawValue: 1 << 0) }
        public static var trailing: Set { .init(rawValue: 1 << 1) }
        public static var all: Set { [.leading, .trailing] }
    }
}
public enum ImageScale: Sendable { case small, medium, large }
public struct AccessibilityChildBehavior: Equatable, Hashable, Sendable {
    enum Kind: Sendable { case ignore, contain, combine }
    let kind: Kind
    init(_ kind: Kind) { self.kind = kind }
    public static let ignore = AccessibilityChildBehavior(.ignore)
    public static let contain = AccessibilityChildBehavior(.contain)
    public static let combine = AccessibilityChildBehavior(.combine)
}
public struct ScrollEdgeEffectStyle: Equatable, Hashable, Sendable {
    let value: Int
    public static let automatic = ScrollEdgeEffectStyle(value: 0)
    public static let soft = ScrollEdgeEffectStyle(value: 1)
    public static let hard = ScrollEdgeEffectStyle(value: 2)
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
    private func continuousHover(
        perform action: @escaping @MainActor (HoverPhase) -> Void
    ) -> some View {
        wrapped { node, context in
            let id = context.path + "/continuous-hover"
            let placing = context.placing
            return AroundNode(node) { node, rect, canvas in
                let shown = placing.frame(rect)
                canvas.region(id, shown) {
                    $0.hover = { inside in if !inside { action(.ended) } }
                    $0.moved = { point in action(.active(CGPoint(x: point.x - shown.minX, y: point.y - shown.minY))) }
                }
                node.place(rect, &canvas)
            }
        }
    }
    /// The pointer over the view, told where it is in the view's own space each time it moves.
    @_disfavoredOverload public func onContinuousHover(
        coordinateSpace: CoordinateSpace = .local, perform action: @escaping @MainActor (HoverPhase) -> Void
    ) -> some View {
        continuousHover(perform: action)
    }
    public func onContinuousHover(
        coordinateSpace: some CoordinateSpaceProtocol = .local,
        perform action: @escaping @MainActor (HoverPhase) -> Void
    ) -> some View {
        continuousHover(perform: action)
    }
}

extension View {
    /// Between a fewest and a most lines: the most is the limit.
    public func lineLimit(_ limits: ClosedRange<Int>) -> some View { lineLimit(limits.upperBound) }
    public func lineLimit(_ limits: PartialRangeFrom<Int>) -> some View { lineLimit(nil) }
    public func lineLimit(_ limits: PartialRangeThrough<Int>) -> some View { lineLimit(limits.upperBound) }
}

/// Glass-edged buttons: drawn as the bordered ones.
public struct GlassButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public init(_ glass: Glass) { self.init() }
    public var _kind: ButtonKind { .bordered }
}
public struct GlassProminentButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .prominent }
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension PrimitiveButtonStyle where Self == GlassButtonStyle {
    public static var glass: GlassButtonStyle { .init() }
}
extension PrimitiveButtonStyle where Self == GlassProminentButtonStyle {
    public static var glassProminent: GlassProminentButtonStyle { .init() }
}

/// How glass enters or leaves when its view appears or goes.
public struct GlassEffectTransition: Equatable, Sendable {
    let value: Int
    public static let identity = GlassEffectTransition(value: 0)
    public static let matchedGeometry = GlassEffectTransition(value: 1)
    public static let materialize = GlassEffectTransition(value: 2)
}

/// The shape glass takes when none is given: a capsule.
public struct DefaultGlassEffectShape: Animatable, Shape, Sendable {
    public typealias AnimatableData = EmptyAnimatableData
    public var animatableData = EmptyAnimatableData()
    public init() {}
    public static var role: ShapeRole { .fill }
    public var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    public var _cornerRadius: CGFloat { 100_000 }
    public var _continuousCorners: Bool { true }
    public func path(in rect: CGRect) -> Path { Capsule().path(in: rect) }
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
}

extension View {
    public func backgroundExtensionEffect() -> some View { backgroundExtensionEffect(isEnabled: true) }
    public func backgroundExtensionEffect(isEnabled: Bool) -> some View { self }
    public func glassEffectID(_ id: (some Hashable & Sendable)?, in namespace: Namespace.ID) -> some View { self }
    public func glassEffectTransition(_ transition: GlassEffectTransition) -> some View { self }
    public func glassEffectUnion(id: (some Hashable & Sendable)?, namespace: Namespace.ID) -> some View { self }
    public func luminanceToAlpha() -> some View { self }
    public func materialActiveAppearance(_ appearance: MaterialActiveAppearance) -> some View {
        environment(changing: { $0.materialActiveAppearance = appearance })
    }
    public func scrollEdgeEffectHidden(_ isHidden: Bool = true, for edges: Edge.Set = .all) -> some View {
        environment(changing: { _ in })
    }
    public func safeAreaBar<V: View>(
        edge: HorizontalEdge, alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        safeAreaInset(edge: edge, alignment: alignment, spacing: spacing, content: content)
    }
    public func safeAreaBar<V: View>(
        edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
        @ViewBuilder content: () -> V
    ) -> some View {
        safeAreaInset(edge: edge, alignment: alignment, spacing: spacing, content: content)
    }
}
