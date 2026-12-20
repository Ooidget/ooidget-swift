import Combine
import CoreTransferable
import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics
import OoidgetUTType

// MARK: Gesture composition

extension Gesture {
    public func onEnded(_ action: @escaping @MainActor (Value) -> Void) -> _EndedGesture<Self> {
        _EndedGesture(content: self, action: action)
    }
    public func map<T>(_ transform: @escaping @MainActor (Value) -> T) -> _MapGesture<Self, T> {
        _MapGesture(content: self, transform: transform)
    }
    public func updating<State>(
        _ state: GestureState<State>, body: @escaping @MainActor (Value, inout State, inout Transaction) -> Void
    ) -> GestureStateGesture<Self, State> {
        GestureStateGesture(base: self, state: state, body: body)
    }
    public func exclusively<Other: Gesture>(before other: Other) -> ExclusiveGesture<Self, Other> {
        ExclusiveGesture(self, other)
    }
    public func sequenced<Other: Gesture>(before other: Other) -> SequenceGesture<Self, Other> {
        SequenceGesture(self, other)
    }
    public func simultaneously<Other: Gesture>(with other: Other) -> SimultaneousGesture<Self, Other> {
        SimultaneousGesture(self, other)
    }
    public func modifiers(_ modifiers: EventModifiers) -> _ModifiersGesture<Self> {
        _ModifiersGesture(content: self, modifiers: modifiers)
    }
}
extension Gesture where Value: Equatable {
    public func onChanged(_ action: @escaping @MainActor (Value) -> Void) -> _ChangedGesture<Self> {
        _ChangedGesture(content: self, action: action)
    }
}

public struct _EndedGesture<Content: Gesture>: Gesture {
    public typealias Value = Content.Value
    public typealias Body = Never
    let content: Content
    let action: @MainActor (Content.Value) -> Void
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) { content._install(target, memory) }
}
public struct _ChangedGesture<Content: Gesture>: Gesture where Content.Value: Equatable {
    public typealias Value = Content.Value
    public typealias Body = Never
    let content: Content
    let action: @MainActor (Content.Value) -> Void
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) { content._install(target, memory) }
}
public struct _MapGesture<Content: Gesture, Value>: Gesture {
    public typealias Body = Never
    let content: Content
    let transform: @MainActor (Content.Value) -> Value
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) { content._install(target, memory) }
}
public struct _ModifiersGesture<Content: Gesture>: Gesture {
    public typealias Value = Content.Value
    public typealias Body = Never
    let content: Content
    let modifiers: EventModifiers
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) { content._install(target, memory) }
}

public struct AnyGesture<Value>: Gesture {
    public typealias Body = Never
    let install: @MainActor (GestureTarget, GestureMemory) -> Void
    public init<T: Gesture>(_ gesture: T) where Value == T.Value {
        install = { gesture._install($0, $1) }
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) { install(target, memory) }
}

public struct ExclusiveGesture<First: Gesture, Second: Gesture>: Gesture {
    public typealias Body = Never
    public enum Value {
        case first(First.Value)
        case second(Second.Value)
    }
    public var first: First
    public var second: Second
    public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) { first._install(target, memory) }
}
extension ExclusiveGesture.Value: Equatable where First.Value: Equatable, Second.Value: Equatable {
    public static func == (a: ExclusiveGesture<First, Second>.Value, b: ExclusiveGesture<First, Second>.Value) -> Bool {
        switch (a, b) {
        case (.first(let x), .first(let y)): return x == y
        case (.second(let x), .second(let y)): return x == y
        default: return false
        }
    }
}

public struct SequenceGesture<First: Gesture, Second: Gesture>: Gesture {
    public typealias Body = Never
    public enum Value {
        case first(First.Value)
        case second(First.Value, Second.Value?)
    }
    public var first: First
    public var second: Second
    public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {
        first._install(target, memory)
        second._install(target, memory)
    }
}
extension SequenceGesture.Value: Equatable where First.Value: Equatable, Second.Value: Equatable {
    public static func == (a: SequenceGesture<First, Second>.Value, b: SequenceGesture<First, Second>.Value) -> Bool {
        switch (a, b) {
        case (.first(let x), .first(let y)): return x == y
        case (.second(let x, let sx), .second(let y, let sy)): return x == y && sx == sy
        default: return false
        }
    }
}

public struct SimultaneousGesture<First: Gesture, Second: Gesture>: Gesture {
    public typealias Body = Never
    public struct Value {
        public var first: First.Value?
        public var second: Second.Value?
    }
    public var first: First
    public var second: Second
    public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {
        first._install(target, memory)
        second._install(target, memory)
    }
}
extension SimultaneousGesture.Value: Equatable where First.Value: Equatable, Second.Value: Equatable {
    public static func == (
        a: SimultaneousGesture<First, Second>.Value, b: SimultaneousGesture<First, Second>.Value
    ) -> Bool {
        a.first == b.first && a.second == b.second
    }
}
extension SimultaneousGesture.Value: Hashable where First.Value: Hashable, Second.Value: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(first)
        hasher.combine(second)
    }
    public var hashValue: Int {
        var hasher = Hasher()
        hash(into: &hasher)
        return hasher.finalize()
    }
}

public struct GestureStateGesture<Base: Gesture, State>: Gesture {
    public typealias Value = Base.Value
    public typealias Body = Never
    public var base: Base
    public var state: GestureState<State>
    public var body: @MainActor (GestureStateGesture<Base, State>.Value, inout State, inout Transaction) -> Void
    public init(
        base: Base, state: GestureState<State>,
        body: @escaping @MainActor (GestureStateGesture<Base, State>.Value, inout State, inout Transaction) -> Void
    ) {
        self.base = base
        self.state = state
        self.body = body
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) { base._install(target, memory) }
}

// MARK: Gestures

public struct LongPressGesture: Gesture {
    public typealias Value = Bool
    public typealias Body = Never
    public var minimumDuration: Double
    public var maximumDistance: CGFloat
    public init(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10) {
        self.minimumDuration = minimumDuration
        self.maximumDistance = maximumDistance
    }
    public init(minimumDuration: Double = 0.5) {
        self.minimumDuration = minimumDuration
        self.maximumDistance = 10
    }
    public init(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10, inputKinds: GestureInputKinds = .all) {
        self.minimumDuration = minimumDuration
        self.maximumDistance = maximumDistance
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {
        final class Press { var start: Date? }
        let press = Press()
        let duration = minimumDuration
        target.downs.append { _ in press.start = Date() }
        target.ups.append { _ in
            if let start = press.start, Date().timeIntervalSince(start) >= duration {
                memory.longPresses += 1
            }
            press.start = nil
        }
    }
}

public struct MagnifyGesture: Gesture {
    public typealias Body = Never
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var magnification: CGFloat
        public var velocity: CGFloat
        public var startAnchor: UnitPoint
        public var startLocation: CGPoint
        public static func == (a: Value, b: Value) -> Bool {
            a.time == b.time && a.magnification == b.magnification && a.velocity == b.velocity
                && a.startAnchor == b.startAnchor && a.startLocation == b.startLocation
        }
    }
    public var minimumScaleDelta: CGFloat
    public init(minimumScaleDelta: CGFloat = 0.01) { self.minimumScaleDelta = minimumScaleDelta }
    public init(minimumScaleDelta: CGFloat = 0.01, inputKinds: GestureInputKinds = .all) {
        self.minimumScaleDelta = minimumScaleDelta
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {}
}

public struct MagnificationGesture: Gesture {
    public typealias Value = CGFloat
    public typealias Body = Never
    public var minimumScaleDelta: CGFloat
    public init(minimumScaleDelta: CGFloat = 0.01) { self.minimumScaleDelta = minimumScaleDelta }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {}
}

public struct RotateGesture: Gesture {
    public typealias Body = Never
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var rotation: Angle
        public var velocity: Angle
        public var startAnchor: UnitPoint
        public var startLocation: CGPoint
        public static func == (a: Value, b: Value) -> Bool {
            a.time == b.time && a.rotation == b.rotation && a.velocity == b.velocity
                && a.startAnchor == b.startAnchor && a.startLocation == b.startLocation
        }
    }
    public var minimumAngleDelta: Angle
    public init(minimumAngleDelta: Angle = .degrees(1)) { self.minimumAngleDelta = minimumAngleDelta }
    public init(minimumAngleDelta: Angle = .degrees(1), inputKinds: GestureInputKinds = .all) {
        self.minimumAngleDelta = minimumAngleDelta
    }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {}
}

public struct RotationGesture: Gesture {
    public typealias Value = Angle
    public typealias Body = Never
    public var minimumAngleDelta: Angle
    public init(minimumAngleDelta: Angle = .degrees(1)) { self.minimumAngleDelta = minimumAngleDelta }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {}
}

public struct SpatialEventGesture: Gesture {
    public typealias Value = SpatialEventCollection
    public typealias Body = Never
    public let coordinateSpace: CoordinateSpace
    public init(coordinateSpace: any CoordinateSpaceProtocol = .local) {
        self.coordinateSpace = coordinateSpace._coordinateSpace
    }
    public init() { coordinateSpace = .local }
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {}
}

// MARK: Paste button

public struct PasteButton: View {
    let action: @MainActor ([NSItemProvider]) -> Void
    public init(
        supportedContentTypes: [UTType], payloadAction: @escaping @MainActor ([NSItemProvider]) -> Void
    ) {
        action = payloadAction
    }
    public init<Payload>(
        supportedContentTypes: [UTType], validator: @escaping @MainActor ([NSItemProvider]) -> Payload?,
        payloadAction: @escaping @MainActor (Payload) -> Void
    ) {
        action = { providers in
            if let payload = validator(providers) { payloadAction(payload) }
        }
    }
    public init<T: Transferable>(payloadType: T.Type, onPaste: @escaping @MainActor ([T]) -> Void) {
        action = { _ in onPaste([]) }
    }
    public init(supportedTypes: [String], payloadAction: @escaping @MainActor ([NSItemProvider]) -> Void) {
        action = payloadAction
    }
    public init<Payload>(
        supportedTypes: [String], validator: @escaping @MainActor ([NSItemProvider]) -> Payload?,
        payloadAction: @escaping @MainActor (Payload) -> Void
    ) {
        action = { providers in
            if let payload = validator(providers) { payloadAction(payload) }
        }
    }
    public var body: some View { Button("Paste") { action([]) } }
}

@MainActor public struct ItemProviderTableRowModifier: _TableRowContentModifier {
    public var body: some _TableRowContentModifier { fatalError("ItemProviderTableRowModifier has no body") }
    public init() {}
}
