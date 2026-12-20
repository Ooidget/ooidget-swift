import Foundation

/// A value that may be shared or transferred between apps.
public protocol Transferable {}

/// A way a transferable value is written and read.
public protocol TransferRepresentation {}

extension Never: Transferable {}
extension String: Transferable {}
extension URL: Transferable {}
