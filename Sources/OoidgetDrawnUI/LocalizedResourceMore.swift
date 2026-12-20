import Foundation

/// A localizable string identified by its key in a resource table.
public struct LocalizedStringResource: Hashable, Sendable, ExpressibleByStringLiteral, ExpressibleByStringInterpolation
{
    public struct StringInterpolation: StringInterpolationProtocol {
        var value: String
        public init(literalCapacity: Int, interpolationCount: Int) { value = "" }
        public mutating func appendLiteral(_ literal: String) { value += literal }
        public mutating func appendInterpolation<T>(_ value: T) { self.value += String(describing: value) }
    }
    public var key: String
    public init(_ key: String) { self.key = key }
    public init(stringLiteral value: String) { key = value }
    public init(stringInterpolation: StringInterpolation) { key = stringInterpolation.value }
}
extension Text {
    @_disfavoredOverload public init(_ resource: LocalizedStringResource) {
        self.init(verbatim: resource.key)
    }
}
extension LocalizedStringKey {
    @_disfavoredOverload public init(_ resource: LocalizedStringResource) {
        self.init(resource.key)
    }
}
