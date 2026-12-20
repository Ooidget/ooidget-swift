public import Foundation
import OoidgetAppKit

/// Content that may be longer than its place: clipped to it and moved by the wheel.
final class ScrollNode: Wrapper {
    let id: String
    let axis: Axis
    private let graph: Graph
    private let behavior: ScrollBehavior
    /// What moves it, its clip and its wheel's place with what it shows.
    private let mover: Mover
    /// The change in force where the view is: what an offset that moves with it goes by.
    private let animation: Animation?
    /// How large it is to what it holds.
    private let container: ContainerSize
    init(id: String, axis: Axis, context: OoidgetDrawnUI.Context, container: ContainerSize? = nil, _ content: Node) {
        self.container = container ?? ContainerSize(Proposal(width: nil, height: nil))
        self.id = id
        self.axis = axis
        graph = context.graph
        context.graph.lives()
        behavior = context.environment.scrolling
        animation = context.animation
        mover = context.placing
        let margins = behavior.margins
        super.init(
            margins == EdgeInsets()
                ? content
                : PaddingNode(
                    content, top: Double(margins.top), leading: Double(margins.leading),
                    bottom: Double(margins.bottom), trailing: Double(margins.trailing)))
    }

    /// The margins along an axis, before what it shows and after.
    private func margins(_ axis: Axis) -> (before: Double, after: Double) {
        let all = behavior.margins
        return axis == .vertical
            ? (Double(all.top), Double(all.bottom)) : (Double(all.leading), Double(all.trailing))
    }
    private func withoutMargins(_ size: Proposal) -> Proposal {
        func less(_ length: Double?, _ axis: Axis) -> Double? {
            length.map { max(0, $0 - margins(axis).before - margins(axis).after) }
        }
        return Proposal(width: less(size.width, .horizontal), height: less(size.height, .vertical))
    }

    // (what it holds is laid out in it, and passes no line on)
    override var hasGuides: Bool { false }

    private func inner(_ size: Proposal, _ measure: TextMeasuring) -> CGSize {
        container.become(withoutMargins(size), around: content)
        return content.size(Proposal(axis, along: nil, across: size.across(axis)), measure)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let inner = inner(proposal, measure)
        let along = proposal.along(axis).map { $0.isFinite ? $0 : .infinity } ?? inner.along(axis)
        let across = inner.across(axis)
        return axis == .vertical
            ? CGSize(width: proposal.width.map { $0.isFinite ? $0 : across } ?? across, height: along)
            : CGSize(width: along, height: across)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        // (where it is laid out, which is what a `scrollTo` goes by)
        let laid = rect.offsetBy(dx: -canvas.shift.x, dy: -canvas.shift.y)
        mover.container(rect, &canvas, as: .viewport) { show(rect.size, laidOutIn: laid, at: $0, &$1) }
    }

    /// The content, scrolled, in a view `size` large that is shown in `shown`.
    private func show(_ size: CGSize, laidOutIn laid: CGRect, at shown: CGRect, _ canvas: inout PaintCanvas) {
        let rect = CGRect(origin: shown.origin, size: size)
        // (across, what it was offered when it came to this size: its content may take a share of that)
        var offered = Proposal(size)
        if container.isAsked, let across = offer(giving: size, canvas.measure).across(axis), across.isFinite {
            offered = Proposal(axis, along: size.along(axis), across: across)
        }
        let inner = inner(offered, canvas.measure)
        let length = inner.along(axis)
        let furthest = max(0, length - rect.size.along(axis))
        let interaction = canvas.interaction
        anchor(rect.size.along(axis), length, interaction)
        let asIs = interaction.scrolled(id, axis)
        let stored = min(max(asIs, 0), furthest)
        // (a `scrollTo` says how to get there; an anchor or a shorter content moves it with the change in force)
        let asked = interaction.scrollAnimations.removeValue(forKey: id)
        let offset = graph.value(id + Self.offsetKey, going: [stored], by: asked ?? animation)[0]
        // (content shorter than the view lies where the alignment anchor says)
        let lead = max(0, rect.size.along(axis) - length) * along(behavior.alignment ?? .topLeading)
        let shift = lead - offset
        let origin =
            axis == .vertical
            ? CGPoint(x: rect.minX, y: rect.minY + shift) : CGPoint(x: rect.minX + shift, y: rect.minY)
        let size =
            axis == .vertical
            ? CGSize(width: Double(rect.width), height: length) : CGSize(width: length, height: Double(rect.height))
        let id = id
        let axis = axis
        let observers = canvas.claim(behavior.observers)
        let notch = behavior.notch
        let followsWheel = observers.contains { $0.followsPhases }
        // (before the content's regions: they lie over it)
        canvas.region(id, shown) {
            $0.scroll = { dx, dy in
                // (+ is up, so toward the start)
                let notches = axis == .vertical ? dy : -dx
                let eased = interaction.easesWheel && notches != 0 && notches == notches.rounded()
                // (one more notch adds to where the last is going, so that several in a row go the whole way)
                // (as do a touchpad's that come before the next frame)
                let goes = eased || interaction.scrolled(id, axis) != asIs
                let from = goes ? min(max(interaction.scrolled(id, axis), 0), furthest) : offset
                let moved = min(max(from - notch * notches, 0), furthest)
                guard moved != from else { return offset != from }
                interaction.scroll(id, axis, to: moved)
                if eased { interaction.scrollAnimations[id] = Self.wheelEase }
                // (the next frame says until when)
                if followsWheel { interaction.wheeled[id] = .infinity }
                interaction.turned()
                return true
            }
        }
        canvas.scrollViews.append(
            EnclosingScroll(
                id: id, axis: axis, viewport: CGRect(origin: clear(laid.origin), size: clear(laid.size)),
                shown: offset, furthest: furthest))
        // (the layout's motion is of the layout alone: what the offset moves is not taken for a move of its own)
        let outside = graph.layout.scrolled
        if axis == .vertical { graph.layout.scrolled.y -= offset } else { graph.layout.scrolled.x -= offset }
        canvas.clipped(shown) { canvas in content.place(CGRect(origin: origin, size: size), &canvas) }
        graph.layout.scrolled = outside
        canvas.scrollViews.removeLast()
        observe(
            ScrollGeometry(
                contentOffset: CGPoint(
                    x: (axis == .vertical ? 0 : -shift) - Double(behavior.margins.leading),
                    y: (axis == .vertical ? -shift : 0) - Double(behavior.margins.top)),
                contentSize: clear(size), contentInsets: behavior.margins, containerSize: clear(rect.size)),
            to: observers, moving: offset != stored, &canvas)
    }

    private func clear(_ size: CGSize) -> CGSize {
        let room = withoutMargins(Proposal(size))
        return CGSize(width: room.width ?? 0, height: room.height ?? 0)
    }
    private func clear(_ corner: CGPoint) -> CGPoint {
        CGPoint(x: corner.x + behavior.margins.leading, y: corner.y + behavior.margins.top)
    }

    private func along(_ anchor: UnitPoint) -> Double { Double(axis == .vertical ? anchor.y : anchor.x) }

    /// `defaultScrollAnchor`: a new scroll view starts at the initial anchor, and one that is at the anchor of size
    /// changes stays there as its content or its room changes.
    private func anchor(_ container: Double, _ length: Double, _ interaction: Interaction) {
        guard behavior.initial != nil || behavior.sizeChanges != nil else { return }
        let memory = graph.storage(id + "/~anchored", initial: ScrollMemory()).value
        let furthest = max(0, length - container)
        if let before = memory.furthest {
            if before != furthest, let anchor = behavior.sizeChanges,
                abs(interaction.scrolled(id, axis) - before * along(anchor)) < 0.5
            {
                interaction.scroll(id, axis, to: furthest * along(anchor))
            }
        } else if let anchor = behavior.initial {
            interaction.scroll(id, axis, to: furthest * along(anchor))
        }
        memory.furthest = furthest
    }

    /// What `onScrollPhaseChange` and `onScrollGeometryChange` are told, once the frame has come to rest.
    private func observe(
        _ geometry: ScrollGeometry, to observers: [ScrollObserver], moving: Bool, _ canvas: inout PaintCanvas
    ) {
        let interaction = canvas.interaction
        if interaction.wheeled[id] == .infinity { interaction.wheeled[id] = graph.now + Self.wheelRest }
        if let until = interaction.wheeled[id], until <= graph.now { interaction.wheeled[id] = nil }
        let phase: ScrollPhase = interaction.wheeled[id] != nil ? .interacting : moving ? .animating : .idle
        for (index, observer) in observers.enumerated() {
            canvas.scrollObservations.append(observer.observe(graph, "\(id)/~observer \(index)", geometry, phase))
        }
    }

    /// (a name of its own: `/~offset` is the modifier's)
    static let offsetKey = "/~scrolled"
    /// A wheel has no end of its own: the scrolling is over when no notch has come for this long, in seconds.
    private static let wheelRest = 0.15
    private static let wheelEase = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.17)
}

/// The size a scroll view's content had beyond its room at the last frame, for the anchors.
@MainActor final class ScrollMemory {
    var furthest: Double?
}

// MARK: What a scroll view says of itself

/// What `defaultScrollAnchor` and the scroll callbacks ask of the scroll view under them.
struct ScrollBehavior {
    var initial: UnitPoint?
    var sizeChanges: UnitPoint?
    var alignment: UnitPoint?
    var margins = EdgeInsets()
    /// How far a wheel's notch moves it.
    var notch = 40.0
    /// The innermost first, as declared.
    var observers: [ScrollObserver] = []
}

/// A callback: given a frame's geometry and phase, what to run once that frame has come to rest. One of each
/// modifier at each frame, so that only one scroll view under it takes it.
final class ScrollObserver {
    let followsPhases: Bool
    let observe: @MainActor (Graph, _ key: String, ScrollGeometry, ScrollPhase) -> @MainActor () -> Void
    init(
        followsPhases: Bool,
        observe: @escaping @MainActor (Graph, String, ScrollGeometry, ScrollPhase) -> @MainActor () -> Void
    ) {
        self.followsPhases = followsPhases
        self.observe = observe
    }
}

extension PaintCanvas {
    /// Those of `observers` no scroll view placed before has: as SwiftUI, a callback is of the first one found.
    mutating func claim(_ observers: [ScrollObserver]) -> [ScrollObserver] {
        observers.filter { observer in
            if claimedObservers.insert(ObjectIdentifier(observer)).inserted { return true }
            if !interaction.saidSecondScrollView {
                interaction.saidSecondScrollView = true
                _Desktop._report("a scroll callback is over several scroll views: only the first is told of")
            }
            return false
        }
    }
}

/// The value a callback was last given.
@MainActor final class LastSeen<Value> {
    var value: Value
    init(_ value: Value) { self.value = value }
}

public struct ScrollGeometry: Equatable, Sendable {
    public var contentOffset: CGPoint
    public var contentSize: CGSize
    public var contentInsets: EdgeInsets
    public var containerSize: CGSize
    public init(contentOffset: CGPoint, contentSize: CGSize, contentInsets: EdgeInsets, containerSize: CGSize) {
        self.contentOffset = contentOffset
        self.contentSize = contentSize
        self.contentInsets = contentInsets
        self.containerSize = containerSize
    }
    public var visibleRect: CGRect { CGRect(origin: contentOffset, size: containerSize) }
    public var bounds: CGRect { CGRect(origin: contentOffset, size: containerSize) }
}

public enum ScrollPhase: Equatable, Sendable {
    case idle, tracking, interacting, decelerating, animating
    public var isScrolling: Bool { self != .idle }
}

public struct ScrollPhaseChangeContext {
    public let geometry: ScrollGeometry
}

public struct ScrollAnchorRole: Hashable, Sendable {
    private let name: String
    public static let initialOffset = ScrollAnchorRole(name: "initialOffset")
    public static let sizeChanges = ScrollAnchorRole(name: "sizeChanges")
    public static let alignment = ScrollAnchorRole(name: "alignment")
}

extension View {
    /// How far one notch of a mouse's wheel moves the scroll views in the view, in points. (Not of SwiftUI: a Mac has
    /// this in its settings.)
    public func scrollWheelNotch(_ points: CGFloat) -> some View {
        environment(changing: { $0.scrolling.notch = Double(points) })
    }

    public func defaultScrollAnchor(_ anchor: UnitPoint?) -> some View {
        environment(changing: {
            $0.scrolling.initial = anchor
            $0.scrolling.sizeChanges = anchor
            $0.scrolling.alignment = anchor
        })
    }

    public func defaultScrollAnchor(_ anchor: UnitPoint?, for role: ScrollAnchorRole) -> some View {
        environment(changing: {
            switch role {
            case .initialOffset: $0.scrolling.initial = anchor
            case .sizeChanges: $0.scrolling.sizeChanges = anchor
            default: $0.scrolling.alignment = anchor
            }
        })
    }

    /// `action` when what `transform` makes of the scroll view's geometry changes.
    public func onScrollGeometryChange<T: Equatable>(
        for type: T.Type, of transform: @escaping (ScrollGeometry) -> T, action: @escaping (T, T) -> Void
    ) -> some View {
        observingScroll(followsPhases: false) { graph, key, geometry, _ in
            let last = graph.storage(key, initial: LastSeen<T?>(nil)).value
            let value = transform(geometry)
            return {
                // (the first time too, the value as both: macOS 27.2, tango's oracle, `h7_scroll_geometry_first`)
                let old = last.value
                last.value = value
                if old != value { action(old ?? value, value) }
            }
        }
    }

    public func onScrollPhaseChange(_ action: @escaping (ScrollPhase, ScrollPhase) -> Void) -> some View {
        onScrollPhaseChange { old, new, _ in action(old, new) }
    }

    public func onScrollPhaseChange(_ action: @escaping (ScrollPhase, ScrollPhase, ScrollPhaseChangeContext) -> Void)
        -> some View
    {
        observingScroll(followsPhases: true) { graph, key, geometry, phase in
            let last = graph.storage(key, initial: LastSeen(ScrollPhase.idle)).value
            return {
                let old = last.value
                last.value = phase
                if old != phase { action(old, phase, ScrollPhaseChangeContext(geometry: geometry)) }
            }
        }
    }

    private func observingScroll(
        followsPhases: Bool,
        _ observe: @escaping @MainActor (Graph, String, ScrollGeometry, ScrollPhase) -> @MainActor () -> Void
    ) -> some View {
        // (the modifier outside comes here first: what is declared first goes in front)
        let observer = ScrollObserver(followsPhases: followsPhases, observe: observe)
        return environment(changing: { $0.scrolling.observers.insert(observer, at: 0) })
    }
}

public struct ScrollIndicatorVisibility: Equatable, Sendable {
    let value: Int
    public static let automatic = ScrollIndicatorVisibility(value: 0)
    public static let never = ScrollIndicatorVisibility(value: 1)
    public static let hidden = ScrollIndicatorVisibility(value: 2)
    public static let visible = ScrollIndicatorVisibility(value: 3)
}

public struct ScrollView<Content: View>: Primitive {
    public var axis: Axis
    public var content: Content
    public var showsIndicators: Bool
    public var axes: Axis.Set {
        get { axis == .vertical ? .vertical : .horizontal }
        set { axis = newValue.contains(.vertical) ? .vertical : .horizontal }
    }
    public init(_ axes: Axis.Set = .vertical, @ViewBuilder content: () -> Content) {
        axis = axes.contains(.vertical) ? .vertical : .horizontal
        self.content = content()
        showsIndicators = true
    }
    public init(
        _ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content
    ) {
        axis = axes.contains(.vertical) ? .vertical : .horizontal
        self.content = content()
        self.showsIndicators = showsIndicators
    }
    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("scroll")
        inner.environment.stackAxis = axis
        inner.environment.scrolling = ScrollBehavior()
        let container = ContainerSize(Proposal(width: nil, height: nil))
        inner.environment.container = container
        let parts = inner.resolve(content)
        let stack = StackNode(axis: axis, spacing: 8, alignment: .center, children: parts)
        return [ScrollNode(id: context.path, axis: axis, context: context, container: container, stack)]
    }
}

// MARK: Scrolling to a view

// A `scrollTo` is met by the next frame: the views with the id asked for are marked as they are resolved, say where
// they are put, and the scroll views around one move to show it. That frame is then made again.

/// A `scrollTo` waiting for its frame.
struct ScrollRequest {
    /// The id as a step of a path, as `ForEach` and `.id()` name theirs.
    let name: String
    let anchor: UnitPoint?
    let animation: Animation?
    /// The path of the `ScrollViewReader` asked: only views within it are found.
    let reader: String
}

/// A scroll view around what is being placed, as it shows in this frame.
struct EnclosingScroll {
    let id: String
    let axis: Axis
    let viewport: CGRect
    let shown: Double
    let furthest: Double
}

/// Where a view asked for was put, and the scroll views around it, outermost first.
public struct ScrollTarget: Equatable, Hashable, @unchecked Sendable {
    public var rect: CGRect
    let within: [EnclosingScroll]
    public var anchor: UnitPoint?
    init(rect: CGRect, within: [EnclosingScroll], anchor: UnitPoint? = nil) {
        self.rect = rect
        self.within = within
        self.anchor = anchor
    }
    public init(rect: CGRect = .zero, anchor: UnitPoint? = nil) {
        self.rect = rect
        within = []
        self.anchor = anchor
    }
    public static func == (a: ScrollTarget, b: ScrollTarget) -> Bool {
        a.rect == b.rect && a.anchor == b.anchor
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(rect.origin.x)
        hasher.combine(rect.origin.y)
        hasher.combine(rect.width)
        hasher.combine(rect.height)
        hasher.combine(anchor)
    }
}

/// A view a `scrollTo` asks for: it says where it is put.
final class ScrollTargetNode: Wrapper {
    let requests: [Int]
    init(_ content: Node, requests: [Int]) {
        self.requests = requests
        super.init(content)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        canvas.foundScrollTarget(requests, rect)
        content.place(rect, &canvas)
    }
}

extension Context {
    /// `nodes`, which this place holds under the id `name`, marked if a `scrollTo` asks for it.
    func scrollTargets(_ nodes: [Node], named name: String) -> [Node] {
        let requests = interaction.seeking.indices.filter {
            interaction.seeking[$0].name == name && path.hasPrefix(interaction.seeking[$0].reader + "/")
        }
        guard !requests.isEmpty else { return nodes }
        // (not around what a container takes apart)
        return nodes.map {
            // (a section says where it is put by its container, which takes it apart)
            if let section = $0 as? SectionNode { section.scrollRequests = requests }
            return $0 is SectionNode || $0 is TabNode || $0 is GridRowNode || $0 is ItemNode
                ? $0 : ScrollTargetNode($0, requests: requests)
        }
    }
}

extension PaintCanvas {
    /// The first view found for a request is the one scrolled to.
    mutating func foundScrollTarget(_ requests: [Int], _ rect: CGRect) {
        for request in requests where scrollTargets[request] == nil {
            let laid = rect.offsetBy(dx: -shift.x, dy: -shift.y)
            scrollTargets[request] = ScrollTarget(rect: laid, within: scrollViews)
        }
    }
}

extension Interaction {
    func scrolled(_ id: String, _ axis: Axis) -> Double {
        let stored = scrolls[id] ?? .zero
        return Double(axis == .vertical ? stored.y : stored.x)
    }

    func scroll(_ id: String, _ axis: Axis, to offset: Double) {
        scrolls[id] = axis == .vertical ? CGPoint(x: 0, y: offset) : CGPoint(x: offset, y: 0)
    }

    /// Moves the scroll views around each target found, the innermost first, each to show it where that leaves it.
    /// True when one is to move.
    func meetScrollRequests(_ targets: [Int: ScrollTarget]) -> Bool {
        var moved = false
        for (index, request) in seeking.enumerated() {
            guard let target = targets[index] else { continue }
            var rect = target.rect
            for scroll in target.within.reversed() {
                let stored = min(max(scrolled(scroll.id, scroll.axis), 0), scroll.furthest)
                let offset = Self.offset(showing: rect, in: scroll, from: stored, anchor: request.anchor)
                let shift = offset - scroll.shown
                rect =
                    scroll.axis == .vertical ? rect.offsetBy(dx: 0, dy: -shift) : rect.offsetBy(dx: -shift, dy: 0)
                guard offset != stored else { continue }
                self.scroll(scroll.id, scroll.axis, to: offset)
                // (kept though it is nil, which says at once)
                scrollAnimations.updateValue(request.animation, forKey: scroll.id)
                moved = true
            }
        }
        return moved
    }

    /// The anchor's point of the target on the anchor's point of the scroll view; with no anchor, the least way from
    /// `stored` that shows all of the target (or fills the view with it).
    private static func offset(
        showing rect: CGRect, in scroll: EnclosingScroll, from stored: Double, anchor: UnitPoint?
    ) -> Double {
        let vertical = scroll.axis == .vertical
        let start = Double(vertical ? rect.minY - scroll.viewport.minY : rect.minX - scroll.viewport.minX)
        // (in the content, so that where the view is on its way to does not matter)
        let top = start + scroll.shown
        let spare = scroll.viewport.size.along(scroll.axis) - rect.size.along(scroll.axis)
        let offset: Double
        if let anchor {
            offset = top - Double(vertical ? anchor.y : anchor.x) * spare
        } else {
            offset = min(max(stored, min(top, top - spare)), max(top, top - spare))
        }
        return min(max(offset, 0), scroll.furthest)
    }
}

/// Scrolls to a view by its id.
@MainActor public struct ScrollViewProxy {
    let interaction: Interaction
    let graph: Graph
    let reader: String

    /// Scrolls every scroll view around the view with this id (`.id()`, or a `ForEach`'s element) to show it: its
    /// `anchor` point on theirs, or with none as little as shows it. Animated inside `withAnimation`.
    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {
        interaction.scrollRequests.append(
            ScrollRequest(
                name: Context.step(String(reflecting: id)), anchor: anchor, animation: Transactions.animation,
                reader: reader))
        graph.invalidate()
    }
}

public struct ScrollViewReader<Content: View>: Primitive {
    public var content: (ScrollViewProxy) -> Content
    public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) { self.content = content }
    func nodes(_ context: Context) -> [Node] {
        let inner = context.child("reader")
        let proxy = ScrollViewProxy(interaction: context.interaction, graph: context.graph, reader: inner.path)
        return inner.child("content").resolve(content(proxy))
    }
}
