import Foundation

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
