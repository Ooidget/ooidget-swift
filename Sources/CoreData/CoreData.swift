import Foundation

/// A type that a fetch request can return.
public protocol NSFetchRequestResult {}

/// An object managed by a persistent store.
open class NSManagedObject: NSFetchRequestResult {
    public init() {}
}

/// The description of an entity.
open class NSEntityDescription {
    public init() {}
}

/// A request for objects of a kind.
open class NSFetchRequest<Result: NSFetchRequestResult> {
    public init() {}
}

/// A context in which managed objects live.
open class NSManagedObjectContext {
    public init() {}
}
