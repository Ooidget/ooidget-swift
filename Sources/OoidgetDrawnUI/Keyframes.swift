import Foundation

public struct _ResolvedKeyframes<Value> {
    public init() {}
}
public struct _ResolvedKeyframeTrackContent<Value> where Value: Animatable {
    public init() {}
}

public protocol Keyframes<Value> {
    associatedtype Value
    associatedtype Body: Keyframes
    @KeyframesBuilder<Self.Value> var body: Self.Body { get }
    func _resolve(
        into resolved: inout _ResolvedKeyframes<Self.Value>, initialValue: Self.Value, initialVelocity: Self.Value?)
}

public protocol KeyframeTrackContent<Value> {
    associatedtype Value: Animatable
    associatedtype Body: KeyframeTrackContent
    @KeyframeTrackContentBuilder<Self.Value> var body: Self.Body { get }
    func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<Self.Value>)
}

public struct KeyframeTrack<Root, Value, Content: KeyframeTrackContent>: Keyframes where Content.Value == Value {
    public typealias Body = KeyframeTrack<Root, Value, Content>
    let keyPath: WritableKeyPath<Root, Value>?
    let content: Content
    public init(@KeyframeTrackContentBuilder<Value> content: () -> Content) where Root == Value {
        self.keyPath = nil
        self.content = content()
    }
    public init(
        _ keyPath: WritableKeyPath<Root, Value>,
        @KeyframeTrackContentBuilder<Value> content: () -> Content
    ) {
        self.keyPath = keyPath
        self.content = content()
    }
    public var body: KeyframeTrack<Root, Value, Content> { self }
    public func _resolve(
        into resolved: inout _ResolvedKeyframes<Root>, initialValue: Root, initialVelocity: Root?
    ) {}
}

public struct MoveKeyframe<Value: Animatable>: KeyframeTrackContent {
    public typealias Body = MoveKeyframe<Value>
    public let to: Value
    public init(_ to: Value) { self.to = to }
    public var body: MoveKeyframe<Value> { self }
    public func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<Value>) {}
}

public struct LinearKeyframe<Value: Animatable>: KeyframeTrackContent {
    public typealias Body = LinearKeyframe<Value>
    public let to: Value
    public let duration: TimeInterval
    public let timingCurve: UnitCurve
    public init(_ to: Value, duration: TimeInterval, timingCurve: UnitCurve = .linear) {
        self.to = to
        self.duration = duration
        self.timingCurve = timingCurve
    }
    public var body: LinearKeyframe<Value> { self }
    public func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<Value>) {}
}

public struct SpringKeyframe<Value: Animatable>: KeyframeTrackContent {
    public typealias Body = SpringKeyframe<Value>
    public let to: Value
    public let duration: TimeInterval?
    public let spring: Spring
    public init(_ to: Value, duration: TimeInterval? = nil, spring: Spring = Spring(), startVelocity: Value? = nil) {
        self.to = to
        self.duration = duration
        self.spring = spring
    }
    public var body: SpringKeyframe<Value> { self }
    public func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<Value>) {}
}

public struct CubicKeyframe<Value: Animatable>: KeyframeTrackContent {
    public typealias Body = CubicKeyframe<Value>
    public let to: Value
    public let duration: TimeInterval
    public init(_ to: Value, duration: TimeInterval, startVelocity: Value? = nil, endVelocity: Value? = nil) {
        self.to = to
        self.duration = duration
    }
    public var body: CubicKeyframe<Value> { self }
    public func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<Value>) {}
}

struct _EmptyKeyframeTrackContent<Value: Animatable>: KeyframeTrackContent {
    typealias Body = _EmptyKeyframeTrackContent<Value>
    var body: _EmptyKeyframeTrackContent<Value> { self }
    func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<Value>) {}
}

struct _EmptyKeyframes<Value>: Keyframes {
    typealias Body = _EmptyKeyframes<Value>
    var body: _EmptyKeyframes<Value> { self }
    func _resolve(into resolved: inout _ResolvedKeyframes<Value>, initialValue: Value, initialVelocity: Value?) {}
}

public struct KeyframeTimeline<Value> {
    let initialValue: Value
    public init(initialValue: Value, @KeyframesBuilder<Value> content: () -> some Keyframes<Value>) {
        self.initialValue = initialValue
        _ = content()
    }
    public var duration: TimeInterval { 0 }
    public func value(time: Double) -> Value { initialValue }
    public func value(progress: Double) -> Value { initialValue }
}

public struct KeyframeAnimator<Value, KeyframePath: Keyframes, Content: View>: View
where Value == KeyframePath.Value {
    let content: Content
    public init(
        initialValue: Value, trigger: some Equatable, @ViewBuilder content: @escaping (Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> KeyframePath
    ) {
        self.content = content(initialValue)
        _ = keyframes(initialValue)
    }
    public init(
        initialValue: Value, repeating: Bool = true, @ViewBuilder content: @escaping (Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> KeyframePath
    ) {
        self.content = content(initialValue)
        _ = keyframes(initialValue)
    }
    public var body: some View { content }
}

@resultBuilder public struct KeyframeTrackContentBuilder<Value: Animatable> {
    public struct Conditional<ConditionalValue, First: KeyframeTrackContent, Second: KeyframeTrackContent>:
        KeyframeTrackContent
    where
        ConditionalValue == First.Value, First.Value == Second.Value,
        ConditionalValue: Animatable
    {
        public typealias Body = Conditional<ConditionalValue, First, Second>
        public typealias Value = ConditionalValue
        let first: First?
        let second: Second?
        public var body: Conditional<ConditionalValue, First, Second> { self }
        public func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<ConditionalValue>) {}
    }
    public static func buildExpression<K: KeyframeTrackContent>(_ expression: K) -> K where Value == K.Value {
        expression
    }
    public static func buildArray(_ components: [any KeyframeTrackContent<Value>]) -> some KeyframeTrackContent<Value> {
        _EmptyKeyframeTrackContent<Value>()
    }
    public static func buildEither<First: KeyframeTrackContent, Second: KeyframeTrackContent>(first component: First)
        -> Conditional<Value, First, Second>
    where Value == First.Value, First.Value == Second.Value {
        Conditional(first: component, second: nil)
    }
    public static func buildEither<First: KeyframeTrackContent, Second: KeyframeTrackContent>(second component: Second)
        -> Conditional<Value, First, Second>
    where Value == First.Value, First.Value == Second.Value {
        Conditional(first: nil, second: component)
    }
    public static func buildPartialBlock<K: KeyframeTrackContent>(first: K) -> K where Value == K.Value { first }
    public static func buildPartialBlock<A: KeyframeTrackContent, B: KeyframeTrackContent>(
        accumulated: A, next: B
    ) -> some KeyframeTrackContent<Value> where A.Value == Value, B.Value == Value {
        _EmptyKeyframeTrackContent<Value>()
    }
    public static func buildBlock() -> some KeyframeTrackContent<Value> {
        _EmptyKeyframeTrackContent<Value>()
    }
}

@resultBuilder public struct KeyframesBuilder<Value> {
    public static func buildExpression<K: KeyframeTrackContent>(_ expression: K) -> K where Value == K.Value {
        expression
    }
    public static func buildArray(_ components: [any KeyframeTrackContent<Value>])
        -> some KeyframeTrackContent<Value> where Value: Animatable
    {
        _EmptyKeyframeTrackContent<Value>()
    }
    public static func buildEither<First: KeyframeTrackContent, Second: KeyframeTrackContent>(first component: First)
        -> KeyframeTrackContentBuilder<Value>.Conditional<Value, First, Second>
    where Value: Animatable, Value == First.Value, First.Value == Second.Value {
        KeyframeTrackContentBuilder<Value>.Conditional(first: component, second: nil)
    }
    public static func buildEither<First: KeyframeTrackContent, Second: KeyframeTrackContent>(second component: Second)
        -> KeyframeTrackContentBuilder<Value>.Conditional<Value, First, Second>
    where Value: Animatable, Value == First.Value, First.Value == Second.Value {
        KeyframeTrackContentBuilder<Value>.Conditional(first: nil, second: component)
    }
    public static func buildPartialBlock<K: KeyframeTrackContent>(first: K) -> K where Value == K.Value { first }
    public static func buildPartialBlock<A: KeyframeTrackContent, B: KeyframeTrackContent>(
        accumulated: A, next: B
    ) -> some KeyframeTrackContent<Value> where Value: Animatable, A.Value == Value, B.Value == Value {
        _EmptyKeyframeTrackContent<Value>()
    }
    public static func buildBlock() -> some KeyframeTrackContent<Value> where Value: Animatable {
        _EmptyKeyframeTrackContent<Value>()
    }
    public static func buildFinalResult<Content: KeyframeTrackContent>(_ component: Content)
        -> KeyframeTrack<Value, Value, Content> where Value == Content.Value
    {
        KeyframeTrack(content: { component })
    }
    public static func buildExpression<Content: Keyframes>(_ expression: Content) -> Content
    where Value == Content.Value { expression }
    public static func buildPartialBlock<Content: Keyframes>(first: Content) -> Content
    where Value == Content.Value { first }
    public static func buildPartialBlock<A: Keyframes, B: Keyframes>(accumulated: A, next: B)
        -> some Keyframes<Value> where A.Value == Value, B.Value == Value
    {
        _EmptyKeyframes<Value>()
    }
    public static func buildBlock() -> some Keyframes<Value> { _EmptyKeyframes<Value>() }
    public static func buildFinalResult<Content: Keyframes>(_ component: Content) -> Content
    where Value == Content.Value { component }
}

extension Spring {
    public init() { self.init(duration: 0.5, bounce: 0) }
}

extension Double: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= rhs }
    public var magnitudeSquared: Double { self * self }
}
extension Double: Animatable {
    public var animatableData: Double {
        get { self }
        set { self = newValue }
    }
}
extension CGFloat: Animatable {
    public var animatableData: CGFloat {
        get { self }
        set { self = newValue }
    }
}
extension Float: Animatable {
    public var animatableData: Float {
        get { self }
        set { self = newValue }
    }
}
