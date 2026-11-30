import Foundation

/// A folder of a test's own under the system's temporary folder, deleted with the value.
public final class TemporaryFolder {
    public let url: URL

    /// - Parameter prefix: what its name starts with (whose tests left it, should they be cut short).
    public init(prefix: String) throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("\(prefix)-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }
}
