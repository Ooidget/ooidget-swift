import CoreTransferable
public import Foundation
import OoidgetAppKit
import OoidgetUTType

// SwiftUI's forms the Welcome window and the lists write.

public struct ContainerBackgroundPlacement: Equatable, Hashable, Sendable {
    let value: Int
    public static let window = ContainerBackgroundPlacement(value: 0)
}
public enum CoordinateSpace: Hashable {
    case local, global
    case named(AnyHashable)
    public var isLocal: Bool { self == .local }
    public var isGlobal: Bool { self == .global }
}
public struct NamedCoordinateSpace: Hashable, Sendable, CoordinateSpaceProtocol {
    let name: String?
    init(name: String? = nil) { self.name = name }
    /// The nearest scroll view's, from the corner of what it shows.
    public static let scrollView = NamedCoordinateSpace()
}

public struct ContextMenuSelection {}

extension View {
    /// A scene's window background (`placement` is `.window`): the window is filled with `style` behind its views.
    /// A material is the opaque colour the Mac showed for it over its own desktop (tango tasks/mac/windows/r9), as a
    /// Wayland client cannot blur a desktop it cannot see.
    public func containerBackground<S: ShapeStyle>(_ style: S, for placement: ContainerBackgroundPlacement)
        -> AnyView
    {
        guard placement == .window else { return AnyView(self) }
        return AnyView(attached("containerBackground") { $0.pass.windowBackground = AnyShapeStyle(style) })
    }
    public func containerBackground<V: View>(
        for placement: ContainerBackgroundPlacement, alignment: Alignment = .center, @ViewBuilder content: () -> V
    ) -> some View {
        background(alignment: alignment, content: content)
    }
    /// What the view draws, blurred as one picture. The radius is the Gaussian's standard deviation, as measured on the
    /// Mac (tango tasks/mac/glass-probe/radius.py).
    public func blur(radius: CGFloat, opaque: Bool = false) -> some View {
        wrapped { node, context in
            let radius = context.mover("blur").value(Double(radius))
            return AroundNode(node) { node, rect, canvas in
                guard radius > 0 else { return node.place(rect, &canvas) }
                canvas.painter.pushBlur(sigma: radius)
                node.place(rect, &canvas)
                canvas.painter.popBlur()
            }
        }
    }
    public func focusable(_ isFocusable: Bool = true) -> some View {
        focusable(isFocusable, tabs: false, stop: false)
    }
    /// The view can have the keyboard focus, for `onKeyPress`: by `focused`, or a press on it.
    @_disfavoredOverload public func focusable(
        _ isFocusable: Bool = true, onFocusChange: @escaping (Bool) -> Void = { _ in }
    ) -> some View {
        focusable(isFocusable, tabs: false, stop: false)
    }
    /// The same, and Tab comes to it: for a view that is activated as a button is, or that takes keys.
    public func focusable(_ isFocusable: Bool = true, interactions: FocusInteractions) -> some View {
        focusable(isFocusable, tabs: !interactions.isEmpty, stop: interactions == .activate)
    }
    private func focusable(_ isFocusable: Bool, tabs: Bool, stop: Bool) -> some View {
        wrapped { node, context in
            let id = context.path + "/focusable"
            let placing = context.placing
            return AroundNode(node) { node, rect, canvas in
                // (before the content's parts: they lie over it)
                if isFocusable {
                    let shown = placing.frame(rect)
                    canvas.region(id, shown) { $0.keys = KeyTaker(key: { _, _, _ in false }, tabs: tabs, stop: stop) }
                }
                node.place(rect, &canvas)
            }
        }
    }
    public func coordinateSpace(_ name: NamedCoordinateSpace) -> some View { environment(changing: { _ in }) }

    /// `action` with what the view's size comes to, the first frame and each time it changes.
    public func onGeometryChange<T: Equatable>(
        for type: T.Type, of transform: @escaping (GeometryProxy) -> T, action: @escaping @MainActor (T) -> Void
    ) -> some View {
        wrapped { node, context in
            let last: GeometryMemory<T> = context.graph.storage(
                context.path + "/geometry", initial: GeometryMemory<T>()
            ).value
            let graph = context.graph
            return AroundNode(node) { node, rect, canvas in
                node.place(rect, &canvas)
                let now = transform(GeometryProxy(rect, in: canvas.scrollViews, shift: canvas.shift))
                if last.value != now {
                    last.value = now
                    graph.afterRender.append { action(now) }
                }
            }
        }
    }
    public func onGeometryChange<T: Equatable>(
        for type: T.Type, of transform: @escaping (GeometryProxy) -> T,
        action: @escaping (_ oldValue: T, _ newValue: T) -> Void
    ) -> some View {
        wrapped { node, context in
            let last: GeometryMemory<T> = context.graph.storage(
                context.path + "/geometry", initial: GeometryMemory<T>()
            ).value
            let graph = context.graph
            return AroundNode(node) { node, rect, canvas in
                node.place(rect, &canvas)
                let now = transform(GeometryProxy(rect, in: canvas.scrollViews, shift: canvas.shift))
                if last.value != now {
                    let old = last.value ?? now
                    last.value = now
                    graph.afterRender.append { action(old, now) }
                }
            }
        }
    }

    public func task<ID: Equatable>(
        id: ID, priority: TaskPriority = .userInitiated, _ action: @escaping @MainActor () async -> Void
    ) -> some View {
        taskWithID(id: id, priority: priority, action: action)
    }
    func taskWithID<ID: Equatable>(
        id: ID, priority: TaskPriority, action: @escaping @MainActor () async -> Void
    ) -> some View {
        attached("taskID") { context in
            // (a view only measured starts nothing: its task would run on, writing the state of the one shown)
            guard !context.graph.measuring else { return }
            let kept: TaskMemory<ID> = context.graph.storage(context.path + "/taskID", initial: TaskMemory<ID>()).value
            context.graph.presence(context.path + "/taskID gone", appeared: nil) {
                kept.task?.cancel()
                // (a view that comes back with what it kept starts it again)
                kept.id = nil
            }
            guard kept.id != id else { return }
            kept.task?.cancel()
            kept.id = id
            kept.task = Task(priority: priority) { await action() }
        }
    }
}
@MainActor private final class GeometryMemory<T: Equatable> { var value: T? }
@MainActor private final class TaskMemory<ID: Equatable> {
    var id: ID?
    var task: Task<Void, Never>?
}

@MainActor public protocol DynamicViewContent<Data>: View {
    associatedtype Data
    var data: Data { get }
}
extension DynamicViewContent {
    public func onDelete(perform action: ((IndexSet) -> Void)?) -> some DynamicViewContent { self }
    public func onInsert(of types: [String], perform action: @escaping (Int, [NSItemProvider]) -> Void)
        -> some DynamicViewContent
    {
        self
    }
    public func onInsert(of types: [UTType], perform action: @escaping (Int, [NSItemProvider]) -> Void)
        -> some DynamicViewContent
    {
        self
    }
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> some DynamicViewContent { self }
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping ([T], Int) -> Void
    ) -> some DynamicViewContent {
        self
    }
    public func reorderable() -> some DynamicViewContent<Data> { self }
    public func reorderable(collectionID: some Hashable & Sendable) -> some DynamicViewContent<Data> { self }
}
extension ForEach where Content: View {
    /// Rows that can be dragged to other places among these, in a list.
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> some DynamicViewContent {
        MovableRows(content: self, count: data.count, action: action)
    }
}
struct MovableRows<Content: View>: Primitive, DynamicViewContent {
    typealias Data = [Any]
    var data: [Any] { [] }
    let content: Content
    let count: Int
    let action: ((IndexSet, Int) -> Void)?
    func nodes(_ context: Context) -> [Node] {
        let nodes = context.child("rows").resolve(content)
        // (an element that is not one row has no place of its own to be dragged to)
        guard let action, nodes.count == count else { return nodes }
        return nodes.enumerated().map { index, node in
            RowTraitNode(node) { $0.move = RowMove(site: context.path, index: index, action: action) }
        }
    }
}
extension ForEach: DynamicViewContent where Content: View {}

extension View {
    public func zIndex(_ value: Double) -> some View { environment(changing: { _ in }) }
}

extension NSHostingView {
    /// What of the content's size the view reports: kept, the view is sized by whoever places it.
    public var sizingOptions: NSHostingSizingOptions {
        get { _sizing }
        set { _sizing = newValue }
    }
}

extension GraphicsContext.GradientOptions {
    public static var `repeat`: GraphicsContext.GradientOptions { .init(rawValue: 1 << 2) }
}

extension GraphicsContext.Shading {
    /// A place in the canvas as shares of its sides, which is how a gradient has it.
    private static func share(_ point: CGPoint, _ size: CGSize) -> UnitPoint {
        UnitPoint(x: point.x / max(size.width, 0.001), y: point.y / max(size.height, 0.001))
    }
    // (the Mac blends these two in the colours' own numbers, not as it does a view's gradients: pictures of it, tango
    //  tasks/linux/oracle, `h2_gradient_canvas_*`)
    public static func linearGradient(
        _ gradient: Gradient, startPoint: CGPoint, endPoint: CGPoint,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        let gradient = gradient.colorSpace(.device)
        return GraphicsContext.Shading(
            style: { AnyShapeStyle(LinearGradient(gradient, share(startPoint, $0), share(endPoint, $0))) },
            isOfCanvas: true)
    }
    public static func linearGradient(
        _ gradient: AnyGradient, startPoint: CGPoint, endPoint: CGPoint,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        linearGradient(Gradient(stops: gradient.stops), startPoint: startPoint, endPoint: endPoint, options: options)
    }
    public static func radialGradient(
        _ any: AnyGradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        radialGradient(
            Gradient(stops: any.stops), center: center, startRadius: startRadius, endRadius: endRadius, options: options
        )
    }
    public static func radialGradient(
        _ gradient: Gradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        let gradient = gradient.colorSpace(.device)
        return GraphicsContext.Shading(
            style: { AnyShapeStyle(RadialGradient(gradient, share(center, $0), startRadius, endRadius)) },
            isOfCanvas: true)
    }
    public static func radialGradient(
        _ any: AnyGradient, startCenter: CGPoint, startRadius: CGFloat, endCenter: CGPoint, endRadius: CGFloat,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        radialGradient(
            Gradient(stops: any.stops), startCenter: startCenter, startRadius: startRadius, endCenter: endCenter,
            endRadius: endRadius, options: options)
    }
    public static func radialGradient(
        _ gradient: Gradient, startCenter: CGPoint, startRadius: CGFloat, endCenter: CGPoint, endRadius: CGFloat,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        let gradient = gradient.colorSpace(.device)
        return GraphicsContext.Shading(
            style: { AnyShapeStyle(RadialGradient(gradient, share(startCenter, $0), startRadius, endRadius)) },
            isOfCanvas: true)
    }
    public static func conicGradient(
        _ any: AnyGradient, center: CGPoint, angle: Angle = .zero,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        conicGradient(Gradient(stops: any.stops), center: center, angle: angle, options: options)
    }
    public static func conicGradient(
        _ gradient: Gradient, center: CGPoint, angle: Angle = .zero,
        options: GraphicsContext.GradientOptions = .init()
    ) -> GraphicsContext.Shading {
        let gradient = gradient.colorSpace(.device)
        return GraphicsContext.Shading(
            style: { AnyShapeStyle(AngularGradient(gradient, share(center, $0), angle, angle + .degrees(360))) },
            isOfCanvas: true)
    }
    public static func color(
        _ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1
    ) -> GraphicsContext.Shading {
        .color(Color(colorSpace, red: red, green: green, blue: blue, opacity: opacity))
    }
    public static func color(
        _ colorSpace: Color.RGBColorSpace = .sRGB, white: Double, opacity: Double = 1
    ) -> GraphicsContext.Shading {
        .color(Color(colorSpace, white: white, opacity: opacity))
    }
    public static var foreground: GraphicsContext.Shading { .color(.primary) }
    public static var backdrop: GraphicsContext.Shading { .style(Color.clear) }
    public static func meshGradient(_ mesh: MeshGradient) -> GraphicsContext.Shading { .style(mesh) }
    public static func palette(_ palettes: [GraphicsContext.Shading]) -> GraphicsContext.Shading {
        GraphicsContext.Shading { size in
            palettes.first?.style(size) ?? AnyShapeStyle(Color.clear)
        }
    }
    public static func shader(_ shader: Shader, bounds: CGRect = .zero) -> GraphicsContext.Shading {
        .style(shader)
    }
    public static func tiledImage(
        _ image: Image, origin: CGPoint = .zero, sourceRect: CGRect = .zero, scale: CGFloat = 1
    ) -> GraphicsContext.Shading {
        .style(Color.clear)
    }
}

extension DragGesture {
    @_disfavoredOverload public init(minimumDistance: CGFloat = 10, coordinateSpace: CoordinateSpace = .local) {
        self.init(minimumDistance: minimumDistance)
    }
    public init(minimumDistance: CGFloat = 10, inputKinds: GestureInputKinds) {
        self.init(minimumDistance: minimumDistance)
    }
    public init(minimumDistance: CGFloat = 10, coordinateSpace: some CoordinateSpaceProtocol = .local) {
        self.init(minimumDistance: minimumDistance)
    }
    public init(
        minimumDistance: CGFloat = 10, coordinateSpace: some CoordinateSpaceProtocol = .local,
        inputKinds: GestureInputKinds = .all
    ) {
        self.init(minimumDistance: minimumDistance)
    }
}

/// What a view says about itself to assistive technology: kept, nothing here reads it yet.
public struct AccessibilityTraits: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let isButton = AccessibilityTraits(rawValue: 1)
    public static let isHeader = AccessibilityTraits(rawValue: 2)
    public static let isSelected = AccessibilityTraits(rawValue: 4)
    public static let isImage = AccessibilityTraits(rawValue: 8)
    public static let isLink = AccessibilityTraits(rawValue: 16)
    public static let isStaticText = AccessibilityTraits(rawValue: 32)
    public static let updatesFrequently = AccessibilityTraits(rawValue: 64)
}
extension View {
    public func accessibilityAddTraits(_ traits: AccessibilityTraits)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier()) }
    public func accessibilityRemoveTraits(_ traits: AccessibilityTraits)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    { ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier()) }
}

/// What a focusable view does with the focus.
public struct FocusInteractions: OptionSet, Sendable {
    public var rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    /// It is pressed, as a button is.
    public static let activate = FocusInteractions(rawValue: 1)
    /// It takes keys, as a field or a list does.
    public static let edit = FocusInteractions(rawValue: 2)
    public static let automatic: FocusInteractions = [.activate, .edit]
}
