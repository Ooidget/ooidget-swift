public import Foundation
import OoidgetAppKit

/// What the gestures on a view add up to: the pointer's presses, moves and releases, in the view's own space.
@MainActor public final class GestureTarget {
    var downs: [@MainActor (CGPoint) -> Void] = []
    var moves: [@MainActor (CGPoint) -> Void] = []
    var ups: [@MainActor (CGPoint) -> Void] = []
    nonisolated init() {}
}

@MainActor public protocol Gesture {
    associatedtype Value
    associatedtype Body: Gesture = Never
    var body: Body { get }
    func _install(_ target: GestureTarget, _ memory: GestureMemory)
}
extension Gesture where Body == Never {
    public var body: Never { fatalError("Never has no gesture body") }
}
extension Never: Gesture {
    public typealias Value = Never
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {}
}
extension Optional: Gesture where Wrapped: Gesture {
    public typealias Value = Wrapped.Value
    public typealias Body = Never
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {
        self?._install(target, memory)
    }
}

/// What a gesture keeps from one frame to the next (the views are made again each frame).
@MainActor public final class GestureMemory {
    var taps = 0
    var lastTap = Date.distantPast
    var longPresses = 0
    nonisolated init() {}
}

/// A drag: the pointer pressed on the view and moved.
public struct DragGesture: Gesture {
    public typealias Body = Never
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var location: CGPoint
        public var startLocation: CGPoint
        public var translation: CGSize {
            CGSize(width: location.x - startLocation.x, height: location.y - startLocation.y)
        }
        public var velocity: CGSize { .zero }
    }

    public var minimumDistance: CGFloat
    public var coordinateSpace: CoordinateSpace = .local
    private var changes: [@MainActor (Value) -> Void] = []
    private var ends: [@MainActor (Value) -> Void] = []
    private var resets: [@MainActor () -> Void] = []

    init(minimumDistance: CGFloat = 10) { self.minimumDistance = minimumDistance }

    /// Writes a gesture state while the drag goes on; it returns to its start when the drag ends.
    public func updating<State>(
        _ state: GestureState<State>,
        body: @escaping @MainActor (Value, inout State, inout Transaction) -> Void
    ) -> DragGesture {
        var copy = self
        copy.changes.append { value in
            var current = state.wrappedValue
            var transaction = Transaction()
            body(value, &current, &transaction)
            state._set(current)
        }
        copy.resets.append { state._reset() }
        return copy
    }
    public func onChanged(_ action: @escaping @MainActor (Value) -> Void) -> DragGesture {
        var copy = self
        copy.changes.append(action)
        return copy
    }
    public func onEnded(_ action: @escaping @MainActor (Value) -> Void) -> DragGesture {
        var copy = self
        copy.ends.append(action)
        return copy
    }

    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {
        final class Drag {
            var start: CGPoint?
            var began = false
        }
        let drag = Drag()
        let (least, changes, ends, resets) = (Double(minimumDistance), changes, ends, resets)
        target.downs.append { point in
            drag.start = point
            drag.began = false
        }
        target.moves.append { point in
            guard let start = drag.start else { return }
            if !drag.began {
                guard hypot(Double(point.x - start.x), Double(point.y - start.y)) >= least else { return }
                drag.began = true
            }
            let value = Value(time: Date(), location: point, startLocation: start)
            for change in changes { change(value) }
        }
        target.ups.append { point in
            defer {
                drag.start = nil
                drag.began = false
            }
            guard let start = drag.start, drag.began else { return }
            let value = Value(time: Date(), location: point, startLocation: start)
            for end in ends { end(value) }
            for reset in resets { reset() }
        }
    }
}

/// Which gestures of a view and the views around it take a pointer's events.
public struct GestureMask: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let none: GestureMask = []
    /// The gesture itself.
    public static let gesture = GestureMask(rawValue: 1 << 0)
    /// The gestures of the views in it.
    public static let subviews = GestureMask(rawValue: 1 << 1)
    public static let all: GestureMask = [.gesture, .subviews]
}

/// What may make a gesture: fingers, a pencil, a mouse or another pointer.
public struct GestureInputKinds: OptionSet, Sendable {
    public let rawValue: Int8
    public init(rawValue: Int8) { self.rawValue = rawValue }
    public static let directTouch = GestureInputKinds(rawValue: 1 << 0)
    public static let indirectTouch = GestureInputKinds(rawValue: 1 << 1)
    public static let pencil = GestureInputKinds(rawValue: 1 << 2)
    public static let pointer = GestureInputKinds(rawValue: 1 << 3)
    public static let all: GestureInputKinds = [.directTouch, .indirectTouch, .pencil, .pointer]
}

/// A place a gesture's coordinates are measured in.
public protocol CoordinateSpaceProtocol {
    var _coordinateSpace: CoordinateSpace { get }
}
extension CoordinateSpace: CoordinateSpaceProtocol {
    public var _coordinateSpace: CoordinateSpace { self }
}

/// A click, or a number of them in quick succession.
public struct TapGesture: Gesture {
    public typealias Value = Void
    public typealias Body = Never
    public var count: Int
    private var ends: [@MainActor () -> Void] = []
    public init(count: Int = 1) { self.count = count }
    public init(count: Int = 1, inputKinds: GestureInputKinds = .all) { self.count = count }
    public func onEnded(_ action: @escaping @MainActor () -> Void) -> TapGesture {
        var copy = self
        copy.ends.append(action)
        return copy
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {
        _tap(target, memory, count: count) { _ in
            for end in ends { end() }
        }
    }
}

/// A tap that tells where it was, in the view's own space.
public struct SpatialTapGesture: Gesture {
    public typealias Body = Never
    public struct Value: Equatable, Sendable { public var location: CGPoint }
    public var count: Int
    public var coordinateSpace: CoordinateSpace = .local
    private var ends: [@MainActor (Value) -> Void] = []
    public init(count: Int = 1) { self.count = count }
    @_disfavoredOverload public init(count: Int = 1, coordinateSpace: CoordinateSpace = .local) {
        self.count = count
        self.coordinateSpace = coordinateSpace
    }
    public init(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local) {
        self.count = count
        self.coordinateSpace = coordinateSpace._coordinateSpace
    }
    public init(
        count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local,
        inputKinds: GestureInputKinds = .all
    ) {
        self.count = count
        self.coordinateSpace = coordinateSpace._coordinateSpace
    }
    public func onEnded(_ action: @escaping @MainActor (Value) -> Void) -> SpatialTapGesture {
        var copy = self
        copy.ends.append(action)
        return copy
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {
        _tap(target, memory, count: count) { point in
            for end in ends { end(Value(location: point)) }
        }
    }
}

/// A press and release that stay put make a tap; `count` of them within half a second make the gesture.
@MainActor private func _tap(
    _ target: GestureTarget, _ memory: GestureMemory, count: Int, _ fire: @escaping @MainActor (CGPoint) -> Void
) {
    final class Press { var start: CGPoint? }
    let press = Press()
    target.downs.append { press.start = $0 }
    target.ups.append { point in
        defer { press.start = nil }
        guard let start = press.start, hypot(Double(point.x - start.x), Double(point.y - start.y)) <= 10 else { return }
        let now = Date()
        memory.taps = now.timeIntervalSince(memory.lastTap) < 0.5 ? memory.taps + 1 : 1
        memory.lastTap = now
        if memory.taps >= count {
            memory.taps = 0
            fire(point)
        }
    }
}

/// A view that takes the pointer for the gestures on it. Its part sits under what the view holds, so a button or a field
/// in it is pressed first.
final class GestureNode: Wrapper {
    let id: String
    let target = GestureTarget()
    private let mover: Mover
    init(_ content: Node, id: String, mover: Mover) {
        self.id = id
        self.mover = mover
        super.init(content)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let target = target
        let shown = mover.frame(rect)
        let origin = shown.origin
        func local(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x - origin.x, y: point.y - origin.y) }
        canvas.region(id, shown) {
            $0.down = { point in for down in target.downs { down(local(point)) } }
            $0.drag = { point in for move in target.moves { move(local(point)) } }
            $0.up = { point in for up in target.ups { up(local(point)) } }
        }
        content.place(rect, &canvas)
    }
}

extension View {
    private func gestured<G: Gesture>(_ gesture: G) -> some View {
        wrapped { node, context in
            let holder =
                node as? GestureNode ?? GestureNode(node, id: context.path + "/gesture", mover: context.placing)
            let memory: GestureMemory = context.graph.storage(
                context.path + "/gesture-memory", initial: GestureMemory()
            ).value
            gesture._install(holder.target, memory)
            return holder
        }
    }
    public func gesture<G: Gesture>(_ gesture: G) -> some View { gestured(gesture) }
    /// `mask` says which of the gesture and those around it see the pointer; here the gesture does.
    public func gesture<G: Gesture>(_ gesture: G, including mask: GestureMask = .all) -> some View {
        mask == .gesture ? AnyView(gestured(gesture)) : AnyView(self)
    }
    @ViewBuilder public func gesture<G: Gesture>(_ gesture: G, isEnabled: Bool) -> some View {
        if isEnabled { gestured(gesture) } else { self }
    }
    /// (the name a test or an accessibility tool would find it by is not kept)
    @ViewBuilder public func gesture<G: Gesture>(_ gesture: G, name: String, isEnabled: Bool = true) -> some View {
        if isEnabled { gestured(gesture) } else { self }
    }
    public func simultaneousGesture<G: Gesture>(_ gesture: G, including mask: GestureMask = .all) -> some View {
        gestured(gesture)
    }
    public func highPriorityGesture<G: Gesture>(_ gesture: G, including mask: GestureMask = .all) -> some View {
        gestured(gesture)
    }

    public func onTapGesture(count: Int = 1, perform action: @escaping @MainActor () -> Void) -> some View {
        gestured(TapGesture(count: count).onEnded(action))
    }
    public func onTapGesture(count: Int = 1, perform action: @escaping @MainActor (CGPoint) -> Void) -> some View {
        gestured(SpatialTapGesture(count: count).onEnded { action($0.location) })
    }
}

extension View {

    public func popover<Content: View>(
        isPresented: Binding<Bool>, arrowEdge: Edge = .top, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        popoverBody(isPresented, arrowEdge, content)
    }

    private func popoverBody<Content: View>(
        _ isPresented: Binding<Bool>, _ edge: Edge, _ content: @escaping () -> Content
    )
        -> some View
    {
        Popover(base: self, isPresented: isPresented, edge: edge, content: content)
    }

    public func popover<Item: Identifiable, Content: View>(
        item: Binding<Item?>, arrowEdge: Edge = .top, @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        Popover(
            base: self,
            isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } }),
            edge: arrowEdge
        ) {
            if let shown = item.wrappedValue { content(shown) }
        }
    }
}

/// A view and the popover it holds.
private struct Popover<Base: View, Content: View>: Primitive {
    let base: Base
    let isPresented: Binding<Bool>
    let edge: Edge
    @ViewBuilder let content: () -> Content

    func nodes(_ context: Context) -> [Node] {
        let box: AnchorBox = context.graph.storage(context.path + "/popover-anchor", initial: AnchorBox()).value
        let node = context.child("base").single(base)
        if isPresented.wrappedValue {
            let binding = isPresented
            let anchor = Presentation.Anchor(box: box, edge: edge)
            context.present(
                "popover", anchor: anchor, close: { binding.wrappedValue = false }, content: { $0.single(content()) })
        }
        return [
            AroundNode(node) { node, rect, canvas in
                box.rect = rect
                node.place(rect, &canvas)
            }
        ]
    }
}

extension View {
    /// A popover hanging from `attachmentAnchor` (here where the view is; the anchor is accepted for the API).
    @_disfavoredOverload public func popover<Content: View>(
        isPresented: Binding<Bool>, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        popoverBody(isPresented, arrowEdge ?? .top, content)
    }
    @_disfavoredOverload public func popover<Item: Identifiable, Content: View>(
        item: Binding<Item?>, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds), arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        Popover(
            base: self,
            isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } }),
            edge: arrowEdge ?? .top, content: { if let item = item.wrappedValue { content(item) } })
    }
}
