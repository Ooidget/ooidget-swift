// swift-format-ignore-file: AlwaysUseLowerCamelCase

// Foundation Models without a model: it is never available, so a session answers nothing and the app says why.
public import CoreGraphics
public import Foundation

// MARK: Prompts

public protocol PromptRepresentable { var promptRepresentation: Prompt { get } }
public struct Prompt: PromptRepresentable, Sendable {
    let text: String
    public init(_ text: String) { self.text = text }
    public init(@PromptBuilder _ content: () throws -> Prompt) rethrows { self = try content() }
    public var promptRepresentation: Prompt { self }
}
extension String: PromptRepresentable { public var promptRepresentation: Prompt { Prompt(self) } }
public struct Attachment: PromptRepresentable, @unchecked Sendable {
    let image: CGImage
    public init(_ image: CGImage) { self.image = image }
    public var promptRepresentation: Prompt { Prompt("") }
}
@resultBuilder public enum PromptBuilder {
    public static func buildBlock(_ components: any PromptRepresentable...) -> Prompt {
        Prompt(components.map { $0.promptRepresentation.text }.joined(separator: "\n"))
    }
    public static func buildExpression(_ expression: any PromptRepresentable) -> any PromptRepresentable { expression }
}
public struct GenerationOptions: Sendable { public init() {} }
public struct ContextOptions: Sendable { public init(includeSchemaInPrompt: Bool = true) {} }

// MARK: Generated content and schemas

public protocol Generable {}
extension String: Generable {}
extension Double: Generable {}
extension Int: Generable {}
extension Bool: Generable {}
public protocol ConvertibleToGeneratedContent {}

public struct GeneratedContent: Sendable {
    public var jsonString: String { "{}" }
}

public struct GenerationSchema: Sendable {
    public init(root: DynamicGenerationSchema, dependencies: [DynamicGenerationSchema]) throws {}
}
public final class DynamicGenerationSchema: @unchecked Sendable {
    public struct Property: Sendable {
        public init(name: String, description: String? = nil, schema: DynamicGenerationSchema, isOptional: Bool = false)
        {}
    }
    public init(type: any Generable.Type) {}
    public init(name: String, anyOf choices: [String]) {}
    public init(arrayOf element: DynamicGenerationSchema, minimumElements: Int? = nil, maximumElements: Int? = nil) {}
    public init(name: String, description: String? = nil, properties: [Property]) {}
}

// MARK: Transcripts

public struct Transcript: Sendable {
    public struct TextSegment: Sendable {
        public init(content: String) {}
    }
    public enum Segment: Sendable { case text(TextSegment) }
    public struct Instructions: Sendable {
        public init(segments: [Segment], toolDefinitions: [String]) {}
    }
    public struct Prompt: Sendable {
        public init(segments: [Segment]) {}
    }
    public struct Response: Sendable {
        public init(assetIDs: [String], segments: [Segment]) {}
    }
    public enum Entry: Sendable, Identifiable, Equatable {
        case instructions(Instructions)
        case prompt(Prompt)
        case response(Response)
        public var id: String { "" }
        public static func == (a: Entry, b: Entry) -> Bool { false }
    }
    public init(entries: [Entry]) {}
}

// MARK: The model and its sessions

public final class SystemLanguageModel: @unchecked Sendable {
    public enum Availability: Sendable {
        public enum UnavailableReason: Sendable { case deviceNotEligible, appleIntelligenceNotEnabled, modelNotReady }
        case available
        case unavailable(UnavailableReason)
    }
    public struct Variant: Sendable { public var displayName: String { "" } }
    public static let `default` = SystemLanguageModel()
    public var availability: Availability { .unavailable(.deviceNotEligible) }
    public var variant: Variant { Variant() }
    public var contextSize: Int { 0 }
    public func tokenCount(for prompt: Prompt) async throws -> Int { throw LanguageModelError.unsupportedCapability }
    public func tokenCount(for transcript: Transcript) async throws -> Int {
        throw LanguageModelError.unsupportedCapability
    }
}

public enum LanguageModelError: LocalizedError, Sendable {
    case contextSizeExceeded, guardrailViolation, refusal, unsupportedLanguageOrLocale, unsupportedCapability
    case unsupportedTranscriptContent, unsupportedGenerationGuide, timeout, rateLimited
    public var errorDescription: String? { "The on-device model is not available." }
}

public final class LanguageModelSession: @unchecked Sendable {
    public enum Error: Swift.Error, Equatable, Sendable { case concurrentRequests }

    public struct ResponseStream<Content>: AsyncSequence, @unchecked Sendable {
        public struct Snapshot: @unchecked Sendable {
            public let content: Content
            public let rawContent: GeneratedContent
        }
        public typealias Element = Snapshot
        public struct AsyncIterator: AsyncIteratorProtocol {
            public mutating func next() async throws -> Snapshot? { throw LanguageModelError.unsupportedCapability }
        }
        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator() }
    }

    public init(transcript: Transcript) {}
    public init() {}

    public func streamResponse(to prompt: Prompt, options: GenerationOptions = GenerationOptions())
        -> sending ResponseStream<String>
    {
        ResponseStream()
    }
    public func streamResponse(
        options: GenerationOptions = GenerationOptions(), @PromptBuilder prompt: () throws -> Prompt
    )
        rethrows -> sending ResponseStream<String>
    { ResponseStream() }
    public func streamResponse(
        to prompt: Prompt, schema: GenerationSchema, includeSchemaInPrompt: Bool = true,
        options: GenerationOptions = GenerationOptions()
    ) -> sending ResponseStream<GeneratedContent> { ResponseStream() }
    public func streamResponse(
        schema: GenerationSchema, includeSchemaInPrompt: Bool = true, options: GenerationOptions = GenerationOptions(),
        @PromptBuilder prompt: () throws -> Prompt
    ) rethrows -> sending ResponseStream<GeneratedContent> { ResponseStream() }
}
