// Speech's analyzer, which has no model: no locale is supported, so nothing is transcribed.
public import AVFoundation
public import CoreMedia
public import Foundation

public protocol SpeechModule: AnyObject {}
public protocol LocaleDependentSpeechModule: SpeechModule {
    static func supportedLocale(equivalentTo locale: Locale) async -> Locale?
}

public final class SpeechTranscriber: LocaleDependentSpeechModule, @unchecked Sendable {
    public struct Preset: Sendable { public static let transcription = Preset() }
    public struct Result: Sendable { public let text: AttributedString }
    public struct Results: AsyncSequence, Sendable {
        public typealias Element = Result
        public struct AsyncIterator: AsyncIteratorProtocol {
            public mutating func next() async throws -> Result? { nil }
        }
        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator() }
    }
    public let results = Results()
    public init(locale: Locale, preset: Preset) {}
    public static func supportedLocale(equivalentTo locale: Locale) async -> Locale? { nil }
}

public final class AssetInstallationRequest: @unchecked Sendable {
    public func downloadAndInstall() async throws { throw CocoaError(.featureUnsupported) }
}
public final class AssetInventory: @unchecked Sendable {
    public static func assetInstallationRequest(supporting modules: [any SpeechModule]) async throws
        -> AssetInstallationRequest?
    { nil }
}

public actor SpeechAnalyzer {
    public init(modules: [any SpeechModule]) {}
    public func analyzeSequence(from file: AVAudioFile) async throws -> CMTime? {
        throw CocoaError(.featureUnsupported)
    }
    public func finalizeAndFinish(through time: CMTime) async throws {}
    public func cancelAndFinishNow() async {}
}
