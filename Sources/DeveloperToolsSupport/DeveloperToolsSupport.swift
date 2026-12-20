import Foundation

/// A named image in an app's asset catalog.
public struct ImageResource: Hashable, Sendable {
    public var name: String
    public var bundle: Bundle?
    public init(name: String, bundle: Bundle? = nil) {
        self.name = name
        self.bundle = bundle
    }
}
