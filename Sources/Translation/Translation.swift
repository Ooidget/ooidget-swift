// Translation without installed languages: nothing is supported, so nothing is translated.
public import Foundation

public final class LanguageAvailability: @unchecked Sendable {
    public enum Status: Sendable { case installed, supported, unsupported }
    public init() {}
    public func status(from source: Locale.Language, to target: Locale.Language?) async -> Status { .unsupported }
}

public final class TranslationSession: @unchecked Sendable {
    public struct Response: Sendable {
        public let sourceText: String
        public let targetText: String
    }
    public init(installedSource: Locale.Language, target: Locale.Language?) {}
    public func translate(_ string: String) async throws -> Response { throw CocoaError(.featureUnsupported) }
}
