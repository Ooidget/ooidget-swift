public import Foundation
public import OpenCombine

extension NSObjectProtocol {
    /// The value of a property now, as Combine's key-value observing publisher sends it first. Later changes are not
    /// sent: there is no key-value observing on this system, so an object's own `willSet` and `didSet` are the way.
    @MainActor public func publisher<Value>(
        for keyPath: KeyPath<Self, Value>
    ) -> Just<Value> {
        Just(self[keyPath: keyPath])
    }
}

extension Publishers {
    /// What two publishers of the same output send, in the order it comes; it finishes once both have, and fails with the
    /// first failure (OpenCombine has no merge).
    public struct Merge<A: Publisher, B: Publisher>: Publisher where A.Output == B.Output, A.Failure == B.Failure {
        public typealias Output = A.Output
        public typealias Failure = A.Failure
        public let a: A
        public let b: B
        public init(_ a: A, _ b: B) { (self.a, self.b) = (a, b) }
        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            [a.eraseToAnyPublisher(), b.eraseToAnyPublisher()].publisher
                .setFailureType(to: Failure.self)
                .flatMap { $0 }
                .receive(subscriber: subscriber)
        }
    }
}

extension Publisher {
    public func merge<P: Publisher>(with other: P) -> Publishers.Merge<Self, P>
    where P.Output == Output, P.Failure == Failure {
        Publishers.Merge(self, other)
    }
}
