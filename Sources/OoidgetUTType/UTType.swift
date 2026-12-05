@_exported public import Foundation

/// A kind of file, by identifier: as much of Apple's as file panels ask for. There is no system table behind it.
public struct UTType: Hashable, Sendable {
    public let identifier: String
    public let conforming: [String]

    public init(exportedAs identifier: String, conformingTo parent: UTType? = nil) {
        self.identifier = identifier
        conforming = parent.map { [$0.identifier] + $0.conforming } ?? []
    }

    public func conforms(to other: UTType) -> Bool {
        identifier == other.identifier || conforming.contains(other.identifier)
    }

    public static let item = UTType(exportedAs: "public.item")
    public static let directory = UTType(exportedAs: "public.directory", conformingTo: .item)
    public static let folder = UTType(exportedAs: "public.folder", conformingTo: .directory)
    public static let package = UTType(exportedAs: "com.apple.package", conformingTo: .directory)
}
