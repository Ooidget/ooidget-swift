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
    public init<S: StringProtocol>(_ title: S, _ value: V) {
        self.value = value
        self.title = String(title)
    }
    public init(_ titleKey: LocalizedStringKey, _ value: V) {
        self.value = value
        title = titleKey.key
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
    public typealias Body = [SliderTick<V>]
    let ticks: [SliderTick<V>]
    public var body: [SliderTick<V>] { ticks }
}

/// Builds a slider's ticks from the ticks and tick contents written in it.
@resultBuilder public struct SliderTickBuilder<V: BinaryFloatingPoint> {
    public static func buildBlock() -> [SliderTick<V>] { [] }
    public static func buildBlock<T: SliderTickContent>(_ content: T) -> T.Body where T.Value == V { content.body }
    public static func buildBlock(_ first: [SliderTick<V>], _ rest: [SliderTick<V>]...) -> [SliderTick<V>] {
        first + rest.flatMap { $0 }
    }
    public static func buildExpression<T: SliderTickContent>(_ content: T) -> T.Body where T.Value == V {
        content.body
    }
    public static func buildExpression(_ tick: SliderTick<V>) -> [SliderTick<V>] { [tick] }
    public static func buildOptional(_ content: [SliderTick<V>]?) -> [SliderTick<V>] { content ?? [] }
    public static func buildEither<T: SliderTickContent>(first: T) -> T.Body where T.Value == V { first.body }
    public static func buildEither<T: SliderTickContent>(second: T) -> T.Body where T.Value == V { second.body }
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
