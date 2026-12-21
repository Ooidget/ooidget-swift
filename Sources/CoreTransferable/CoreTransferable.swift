import Foundation
public import UniformTypeIdentifiers

/// A value that may be shared or transferred between apps.
public protocol Transferable {
    associatedtype Representation: TransferRepresentation
    static var transferRepresentation: Representation { get }
}

/// A way a transferable value is written and read.
public protocol TransferRepresentation {}

/// A representation that transfers nothing.
public struct _EmptyTransferRepresentation: TransferRepresentation {
    public init() {}
}

/// A file that is handed to another app or service.
public struct SentTransferredFile {
    public var file: URL
    public var allowAccessingOriginalFile: Bool
    public init(_ file: URL, allowAccessingOriginalFile: Bool = false) {
        self.file = file
        self.allowAccessingOriginalFile = allowAccessingOriginalFile
    }
}

/// A file written for a transfer.
public struct FileRepresentation<Item>: TransferRepresentation {
    public init(
        exportedContentType: UTType,
        exporting: @escaping @Sendable (Item) async throws -> SentTransferredFile
    ) {}
    public func suggestedFileName(_ fileName: @escaping @Sendable (Item) -> String) -> FileRepresentation<Item> {
        self
    }
}

extension Never: Transferable {
    public typealias Representation = _EmptyTransferRepresentation
    public static var transferRepresentation: Representation { _EmptyTransferRepresentation() }
}
extension String: Transferable {
    public typealias Representation = _EmptyTransferRepresentation
    public static var transferRepresentation: Representation { _EmptyTransferRepresentation() }
}
extension URL: Transferable {
    public typealias Representation = _EmptyTransferRepresentation
    public static var transferRepresentation: Representation { _EmptyTransferRepresentation() }
}
