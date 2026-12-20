import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

extension VectorArithmetic {
    public func interpolated(towards other: Self, amount: Double) -> Self {
        var result = self
        result.interpolate(towards: other, amount: amount)
        return result
    }
    public mutating func interpolate(towards other: Self, amount: Double) {
        let difference = other - self
        var scaled = difference
        scaled.scale(by: amount)
        self = self + scaled
    }
    public func scaled(by rhs: Double) -> Self {
        var copy = self
        copy.scale(by: rhs)
        return copy
    }
}
extension EmptyAnimatableData {
    public static func += (lhs: inout EmptyAnimatableData, rhs: EmptyAnimatableData) {}
    public static func -= (lhs: inout EmptyAnimatableData, rhs: EmptyAnimatableData) {}
}
extension AnimatablePair {
    public static func += (lhs: inout AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) {
        lhs.first += rhs.first
        lhs.second += rhs.second
    }
    public static func -= (lhs: inout AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) {
        lhs.first -= rhs.first
        lhs.second -= rhs.second
    }
}

public struct AnimatableValues<each Value>: AdditiveArithmetic, VectorArithmetic
where repeat each Value: VectorArithmetic {
    public var value: (repeat each Value)
    public init(_ value: repeat each Value) { self.value = (repeat each value) }
    public init(_ valueType: repeat (each Value).Type) { self.value = (repeat (each Value).zero) }
    public static var zero: AnimatableValues<repeat each Value> { .init(repeat (each Value).zero) }
    public static func + (lhs: Self, rhs: Self) -> Self {
        Self(repeat each lhs.value + each rhs.value)
    }
    public static func - (lhs: Self, rhs: Self) -> Self {
        Self(repeat each lhs.value - each rhs.value)
    }
    public static func += (lhs: inout Self, rhs: Self) {
        lhs = lhs + rhs
    }
    public static func -= (lhs: inout Self, rhs: Self) {
        lhs = lhs - rhs
    }
    public mutating func scale(by rhs: Double) {

    }
    public var magnitudeSquared: Double { 0 }
    public static func == (a: Self, b: Self) -> Bool { true }
}

@MainActor public protocol AnimatableModifier: Animatable, ViewModifier {}

public protocol AnimationStateKey {
    associatedtype Value
    static var defaultValue: Value { get }
}
extension AnimationState {
    public subscript<T: AnimationStateKey>(_ type: T.Type) -> T.Value {
        get { T.defaultValue }
        set {}
    }
}

extension Animation {
    public var base: any CustomAnimation { PlaceholderCustomAnimation() }
    public init<T: CustomAnimation>(_ animation: T) {
        self.init(timing: .curve(x1: 0, y1: 0, x2: 1, y2: 1, duration: 0.3))
    }
}
struct PlaceholderCustomAnimation: CustomAnimation {
    func animate<T: VectorArithmetic>(
        value: T, time: TimeInterval, context: inout AnimationContext<T>
    ) -> T? {
        nil
    }
}

extension BlurReplaceTransition.Configuration {
    public static var downUp: BlurReplaceTransition.Configuration { .init() }
    public static var upUp: BlurReplaceTransition.Configuration { .init() }
}
extension ContentTransition {
    @_disfavoredOverload
    public static func symbolEffect<T: Symbols.ContentTransitionSymbolEffect & Symbols.SymbolEffect>(
        _ effect: T, options: SymbolEffectOptions = .default
    ) -> ContentTransition {
        ContentTransition()
    }
}

public protocol MatchedTransitionSourceConfiguration {
    func background(_ color: Color) -> Self
    func clipShape(_ shape: RoundedRectangle) -> Self
    func shadow(color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) -> Self
}
public struct EmptyMatchedTransitionSourceConfiguration: MatchedTransitionSourceConfiguration {
    public init() {}
    public func background(_ color: Color) -> Self { self }
    public func clipShape(_ shape: RoundedRectangle) -> Self { self }
    public func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> Self { self }
}

public struct PhaseAnimator<Phase: Equatable, Content: View>: View {
    let content: Content
    public init<Phases: Sequence>(
        _ phases: Phases, @ViewBuilder content: @escaping (Phases.Element) -> Content,
        animation: @escaping (Phases.Element) -> Animation? = { _ in nil }
    ) where Phases.Element == Phase {
        guard let first = phases.first(where: { _ in true }) else {
            fatalError("PhaseAnimator needs at least one phase")
        }
        self.content = content(first)
    }
    public init<Phases: Sequence, Trigger: Equatable>(
        _ phases: Phases, trigger: Trigger, @ViewBuilder content: @escaping (Phases.Element) -> Content,
        animation: @escaping (Phases.Element) -> Animation? = { _ in nil }
    ) where Phases.Element == Phase {
        guard let first = phases.first(where: { _ in true }) else {
            fatalError("PhaseAnimator needs at least one phase")
        }
        self.content = content(first)
    }
    public var body: some View { content }
}

@MainActor public struct SymbolEffectTransition: Transition {
    public typealias Body = EmptyView
    public init<T: Symbols.TransitionSymbolEffect & Symbols.SymbolEffect>(
        effect: T, options: SymbolEffectOptions = .default
    ) {}
    public static var properties: TransitionProperties { .init() }
    public func body(content: Content, phase: TransitionPhase) -> EmptyView { EmptyView() }
}
extension Transition where Self == SymbolEffectTransition {
    public static var symbolEffect: SymbolEffectTransition { .init(effect: SymbolEffect()) }
    @_disfavoredOverload
    public static func symbolEffect<
        T: Symbols.TransitionSymbolEffect & Symbols.SymbolEffect
    >(_ effect: T, options: SymbolEffectOptions = .default) -> SymbolEffectTransition {
        SymbolEffectTransition(effect: effect, options: options)
    }
}

extension ViewModifier {
    public func animation(_ animation: Animation?) -> some ViewModifier { self }
    public func transaction(_ body: @escaping (inout Transaction) -> Void) -> some ViewModifier { self }
}
extension View where Self: Equatable {
    public func animation(_ animation: Animation?) -> some View { self }
}
extension View {
    public func animation(_ animation: Animation?) -> some View { self }
    public func animation<T: View>(
        _ animation: Animation?, @ViewBuilder body: @escaping (PlaceholderContentView<Self>) -> T
    )
        -> some View
    {
        body(PlaceholderContentView<Self>())
    }
    public func geometryGroup() -> some View { self }
    public func keyframeAnimator<Value, K: Keyframes, C: View>(
        initialValue: Value, repeating: Bool = true,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Value) -> C,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> K
    ) -> some View where K.Value == Value {
        content(PlaceholderContentView<Self>(), initialValue)
    }
    public func keyframeAnimator<Value, Trigger: Equatable, K: Keyframes, C: View>(
        initialValue: Value, trigger: Trigger,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Value) -> C,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> K
    ) -> some View where K.Value == Value {
        content(PlaceholderContentView<Self>(), initialValue)
    }
    public func matchedTransitionSource<T: Hashable>(id: T, in namespace: Namespace.ID) -> some View { self }
    public func matchedTransitionSource<T: Hashable, C: MatchedTransitionSourceConfiguration>(
        id: T, in namespace: Namespace.ID,
        configuration: @escaping (EmptyMatchedTransitionSourceConfiguration) -> C
    ) -> some View {
        _ = configuration(EmptyMatchedTransitionSourceConfiguration())
        return self
    }
    public func phaseAnimator<Phases: Sequence, C: View>(
        _ phases: Phases,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phases.Element) -> C,
        animation: @escaping (Phases.Element) -> Animation? = { _ in nil }
    ) -> AnyView where Phases.Element: Equatable {
        if let first = phases.first(where: { _ in true }) {
            return AnyView(content(PlaceholderContentView<Self>(), first))
        }
        return AnyView(EmptyView())
    }
    public func phaseAnimator<Phases: Sequence, Trigger: Equatable, C: View>(
        _ phases: Phases, trigger: Trigger,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phases.Element) -> C,
        animation: @escaping (Phases.Element) -> Animation? = { _ in nil }
    ) -> AnyView where Phases.Element: Equatable {
        if let first = phases.first(where: { _ in true }) {
            return AnyView(content(PlaceholderContentView<Self>(), first))
        }
        return AnyView(EmptyView())
    }
    public func symbolEffectsRemoved(_ isRemoved: Bool = true) -> some View { self }
    public func symbolVariableValueMode(_ mode: SymbolVariableValueMode?) -> some View { self }
    public func transaction<T: View>(
        _ body: @escaping (inout Transaction) -> Void,
        @ViewBuilder body content: @escaping (PlaceholderContentView<Self>) -> T
    ) -> some View {
        content(PlaceholderContentView<Self>())
    }
    public func transaction<T: Equatable>(
        value: T, _ body: @escaping (inout Transaction) -> Void
    ) -> some View {
        self
    }
}

@MainActor public func withAnimation<Result>(
    _ animation: Animation? = .default, completionCriteria: AnimationCompletionCriteria = .logicallyComplete,
    _ body: () throws -> Result, completion: @escaping @MainActor () -> Void
) rethrows -> Result {
    let result = try withAnimation(animation, body)
    completion()
    return result
}

extension NSAnimationContext {
    public static func animate(
        _ animation: Animation, changes: () -> Void, completion: (() -> Void)? = nil
    ) {
        changes()
        completion?()
    }
}

extension LinearProgressViewStyle {
    public init(tint: Color) { self.init() }
}
extension LinearGradient {
    public typealias Resolved = Never
}
extension ModifiedContent: Animatable where Content: Animatable, Modifier: Animatable {
    public typealias AnimatableData = AnimatablePair<Content.AnimatableData, Modifier.AnimatableData>
    public var animatableData: AnimatableData {
        get { AnimatablePair(content.animatableData, modifier.animatableData) }
        set {
            content.animatableData = newValue.first
            modifier.animatableData = newValue.second
        }
    }
}
