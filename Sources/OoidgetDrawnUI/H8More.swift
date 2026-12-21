import Foundation
import OoidgetCoreGraphics

/// The motion a transition applies.
public struct TransitionProperties: Equatable, Sendable {
    public var hasMotion: Bool
    public init(hasMotion: Bool = false) { self.hasMotion = hasMotion }
}

/// When an animation is considered complete.
public struct AnimationCompletionCriteria: Equatable, Hashable, Sendable {
    let value: Int
    public static var removed: AnimationCompletionCriteria { .init(value: 0) }
    public static var logicallyComplete: AnimationCompletionCriteria { .init(value: 1) }
}

/// A key an app declares for a transaction value.
public protocol TransactionKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public protocol CustomAnimation: Equatable, Hashable {
    func animate<T: VectorArithmetic>(value: T, time: TimeInterval, context: inout AnimationContext<T>) -> T?
    func velocity<T: VectorArithmetic>(value: T, time: TimeInterval, context: AnimationContext<T>) -> T?
    func shouldMerge<T: VectorArithmetic>(
        previous: Animation, value: T, time: TimeInterval, context: inout AnimationContext<T>
    ) -> Bool
}
extension CustomAnimation {
    public func velocity<T: VectorArithmetic>(value: T, time: TimeInterval, context: AnimationContext<T>) -> T? { nil }
    public func shouldMerge<T: VectorArithmetic>(
        previous: Animation, value: T, time: TimeInterval, context: inout AnimationContext<T>
    ) -> Bool { false }
}
public struct AnimationContext<Value: VectorArithmetic> {
    public var environment = EnvironmentValues()
    public var isLogicallyComplete = false
    public var state = AnimationState<Value>()
    public init() {}
    public func withState<T: VectorArithmetic>(_ state: AnimationState<T>) -> AnimationContext<T> {
        AnimationContext<T>()
    }
}
public struct AnimationState<Value: VectorArithmetic> {
    public init() {}
}

extension UnitCurve {
    static func make(_ value: Int) -> UnitCurve { UnitCurve(value: value) }
    public static func bezier(startControlPoint: UnitPoint, endControlPoint: UnitPoint) -> UnitCurve { .make(4) }
    public static var easeInEaseOut: UnitCurve { .make(5) }
    public static var circularEaseIn: UnitCurve { .make(6) }
    public static var circularEaseOut: UnitCurve { .make(7) }
    public static var circularEaseInOut: UnitCurve { .make(8) }
    public var inverse: UnitCurve { self }
}

extension Animation {
    public static func smooth(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation {
        smooth(duration: duration)
    }
    public static func snappy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation {
        snappy(duration: duration)
    }
    public static func bouncy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation {
        bouncy(duration: duration)
    }
    public static func interactiveSpring(
        duration: TimeInterval = 0.15, extraBounce: Double = 0.0, blendDuration: TimeInterval = 0.0
    ) -> Animation { interactiveSpring }
    public static func interactiveSpring(
        response: Double = 0.15, dampingFraction: Double = 0.86, blendDuration: TimeInterval = 0.0
    ) -> Animation { spring(response: response, dampingFraction: dampingFraction, blendDuration: blendDuration) }
    public static var interpolatingSpring: Animation { spring }
    public static func interpolatingSpring(
        duration: TimeInterval = 0.5, bounce: Double = 0.0, initialVelocity: Double = 0.0
    ) -> Animation { spring(duration: duration, bounce: bounce) }
    public static func interpolatingSpring(_ spring: Spring, initialVelocity: Double = 0.0) -> Animation {
        interpolatingSpring(stiffness: 100, damping: 10)
    }
    public static func interpolatingSpring(
        mass: Double = 1, stiffness: Double, damping: Double, initialVelocity: Double = 0
    ) -> Animation { interpolatingSpring(stiffness: stiffness, damping: damping) }
    public static func timingCurve(_ curve: UnitCurve, duration: TimeInterval) -> Animation {
        easeInOut(duration: duration)
    }
    public func logicallyComplete(after duration: TimeInterval) -> Animation { self }
    public var description: String { "Animation" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
    public func animate<T: VectorArithmetic>(
        value: T, time: TimeInterval, context: inout AnimationContext<T>
    ) -> T? { nil }
    public func velocity<T: VectorArithmetic>(
        value: T, time: TimeInterval, context: AnimationContext<T>
    ) -> T? { nil }
    public func shouldMerge<T: VectorArithmetic>(
        previous: Animation, value: T, time: TimeInterval, context: inout AnimationContext<T>
    ) -> Bool { false }
}

extension ContentTransition: Equatable {
    public static let identity = ContentTransition()
    public static let interpolate = ContentTransition()
    public static let opacity = ContentTransition()
    public static func numericText(value: Double) -> ContentTransition { ContentTransition() }
    public static var symbolEffect: ContentTransition { ContentTransition() }
    public static func == (a: ContentTransition, b: ContentTransition) -> Bool { true }
}

extension Transaction {
    public mutating func addAnimationCompletion(
        criteria: AnimationCompletionCriteria = .removed, _ completion: @escaping () -> Void
    ) {}
    public subscript<T: TransactionKey>(_ key: T.Type) -> T.Value {
        get { T.defaultValue }
        set {}
    }
}

// MARK: Transitions

public struct IdentityTransition: Transition {
    public init() {}
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> Content { content }
}
public struct OpacityTransition: Transition {
    public init() {}
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> some View { content }
}
public struct OffsetTransition: Transition {
    public var offset: CGSize
    public init(_ offset: CGSize) { self.offset = offset }
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> some View { content }
}
public struct MoveTransition: Transition {
    public var edge: Edge
    public init(edge: Edge) { self.edge = edge }
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> some View { content }
}
public struct ScaleTransition: Transition {
    public var scale: Double
    public var anchor: UnitPoint
    public init(_ scale: Double, anchor: UnitPoint = .center) {
        self.scale = scale
        self.anchor = anchor
    }
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> some View { content }
}
public struct SlideTransition: Transition {
    public init() {}
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> some View { content }
}
public struct PushTransition: Transition {
    public var edge: Edge
    public init(edge: Edge) { self.edge = edge }
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> some View { content }
}
public struct AsymmetricTransition<Insertion: Transition, Removal: Transition>: Transition {
    public var insertion: Insertion
    public var removal: Removal
    public init(insertion: Insertion, removal: Removal) {
        self.insertion = insertion
        self.removal = removal
    }
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> some View { content }
}

extension Transition {
    public static var properties: TransitionProperties { .init() }
    public func animation(_ animation: Animation? = .default) -> some Transition { self }
    public func apply<T: View>(content: T, phase: TransitionPhase) -> some View { content }
    public func combined<T: Transition>(with other: T) -> some Transition { self }
    public static var identity: IdentityTransition { .init() }
    public static var opacity: OpacityTransition { .init() }
    public static var slide: SlideTransition { .init() }
    public static var scale: ScaleTransition { ScaleTransition(1) }
    public static var blurReplace: BlurReplaceTransition { BlurReplaceTransition() }
}
extension Transition where Self == MoveTransition {
    public static func move(edge: Edge) -> Self { Self(edge: edge) }
}
extension Transition where Self == OffsetTransition {
    public static func offset(_ offset: CGSize) -> Self { Self(offset) }
    public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> Self {
        Self(CGSize(width: x, height: y))
    }
}
extension Transition where Self == ScaleTransition {
    public static func scale(_ scale: Double, anchor: UnitPoint = .center) -> Self {
        Self(scale, anchor: anchor)
    }
}
extension Transition where Self == PushTransition {
    public static func push(from edge: Edge) -> Self { Self(edge: edge) }
}
extension Transition where Self == BlurReplaceTransition {
    public static func blurReplace(_ configuration: BlurReplaceTransition.Configuration = .init()) -> Self {
        Self(configuration: configuration)
    }
}

extension AnyTransition {
    public init<T: Transition>(_ transition: T) {
        if transition is IdentityTransition {
            self = .identity
        } else if transition is OpacityTransition {
            self = .opacity
        } else if let move = transition as? MoveTransition {
            self = .move(edge: move.edge)
        } else if let offset = transition as? OffsetTransition {
            self = AnyTransition.offset(x: offset.offset.width, y: offset.offset.height)
        } else if let scale = transition as? ScaleTransition {
            self = AnyTransition.scale(scale: CGFloat(scale.scale), anchor: scale.anchor)
        } else if transition is SlideTransition {
            self = .slide
        } else if let push = transition as? PushTransition {
            self = .move(edge: push.edge)
        } else if transition is BlurReplaceTransition {
            self = .blurReplace
        } else {
            self = .opacity
        }
    }
    public func animation(_ animation: Animation?) -> AnyTransition { self }
    public static func modifier<T: ViewModifier>(active: T, identity: T) -> AnyTransition { .identity }
    public static func offset(_ offset: CGSize) -> AnyTransition {
        AnyTransition.offset(x: offset.width, y: offset.height)
    }
    public static func push(from edge: Edge) -> AnyTransition { move(edge: edge) }
}

extension ScrollTransitionConfiguration.Threshold: Equatable {
    public static func == (a: ScrollTransitionConfiguration.Threshold, b: ScrollTransitionConfiguration.Threshold)
        -> Bool
    {
        a.value == b.value
    }
}
