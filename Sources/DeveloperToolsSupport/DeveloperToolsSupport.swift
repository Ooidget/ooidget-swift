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

/// A named colour in an app's asset catalog.
public struct ColorResource: Hashable, Sendable {
    public var name: String
    public var bundle: Bundle?
    public init(name: String, bundle: Bundle? = nil) {
        self.name = name
        self.bundle = bundle
    }
}

/// A preview of a view.
public struct Preview {
    public struct ViewTraits {
        public init() {}
    }
    public init() {}
}

/// A trait of a preview.
public struct PreviewTrait<T> {
    public init() {}
}
