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
