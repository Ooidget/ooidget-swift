import Foundation

/// Ticks along a slider: values with names, or the content that makes them.
public protocol SliderTickContent<Value> {
    associatedtype Value: BinaryFloatingPoint
    associatedtype Body: RandomAccessCollection where Body.Element == SliderTick<Value>
    var body: Self.Body { get }
}

/// One mark along a slider's track.
public struct SliderTick<V>: SliderTickContent, Identifiable, Comparable where V: BinaryFloatingPoint {
    public typealias Value = V
    public typealias Body = [SliderTick<V>]
    public struct ID: Hashable {
        let value: V
        public static func == (a: ID, b: ID) -> Bool { a.value == b.value }
        public func hash(into hasher: inout Hasher) { hasher.combine(value) }
    }
    public let value: V
    let title: String?
    public init(_ value: V) {
        self.value = value
        title = nil
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, _ value: V) {
        self.value = value
        self.title = String(title)
    }
    public init(_ titleKey: LocalizedStringKey, _ value: V) {
        self.value = value
        title = titleKey.key
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, _ value: V) {
        self.value = value
        title = titleResource.key
    }
    public init(_ value: V, @ViewBuilder label: () -> some View) {
        self.value = value
        title = nil
    }
    public var id: ID { ID(value: value) }
    public var body: [SliderTick<V>] { [self] }
    public static func < (a: SliderTick<V>, b: SliderTick<V>) -> Bool { a.value < b.value }
    public static func == (a: SliderTick<V>, b: SliderTick<V>) -> Bool { a.value == b.value }
}

/// A collection of ticks made together.
public struct TupleSliderTickContent<V: BinaryFloatingPoint, T>: SliderTickContent {
    public typealias Value = V
    public typealias TicksCollection = [SliderTick<V>]
    public typealias Body = [SliderTick<V>]
    public var value: T
    let ticks: [SliderTick<V>]
    init(_ value: T) {
        self.value = value
        self.ticks = []
    }
    init(ticks: [SliderTick<V>]) where T == Void {
        self.value = ()
        self.ticks = ticks
    }
    public var body: [SliderTick<V>] { ticks }
}

/// Builds a slider's ticks from the ticks and tick contents written in it.
@resultBuilder public struct SliderTickBuilder<V: BinaryFloatingPoint> {
    public static func buildBlock() -> some SliderTickContent<V> { CombinedSliderTickContent<V>() }
    public static func buildBlock(_ content: some SliderTickContent<V>) -> some SliderTickContent<V> { content }
    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent>(_ c0: C0, _ c1: C1)
        -> some SliderTickContent<V>
    where C0.Value == V, C1.Value == V {
        CombinedSliderTickContent<V>()
    }
    public static func buildExpression(_ content: some SliderTickContent<V>) -> some SliderTickContent<V> {
        content
    }
    public static func buildEither<T: SliderTickContent, F: SliderTickContent>(first: T) -> _ConditionalContent<T, F>
    where V == T.Value, T.Body == F.Body {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<T: SliderTickContent, F: SliderTickContent>(second: F) -> _ConditionalContent<T, F>
    where V == T.Value, T.Body == F.Body {
        _ConditionalContent(branch: .second(second))
    }
}

extension _ConditionalContent: SliderTickContent
where First: SliderTickContent, Second: SliderTickContent, First.Body == Second.Body {
    public typealias Value = First.Value
    public typealias Body = First.Body
    public var body: First.Body {
        switch branch {
        case .first(let content): content.body
        case .second(let content): content.body
        }
    }
}

extension SliderTick: Hashable where V: Hashable {}
extension Optional: SliderTickContent where Wrapped: SliderTickContent {
    public typealias Value = Wrapped.Value
    public typealias TicksCollection = [SliderTick<Wrapped.Value>]
    public typealias Body = [SliderTick<Wrapped.Value>]
    public var body: [SliderTick<Wrapped.Value>] { self.map { Array($0.body) } ?? [] }
}
extension SliderTickContent where Body == [SliderTick<Value>] {
    public var body: [SliderTick<Value>] { [SliderTick<Value>]() }
}
