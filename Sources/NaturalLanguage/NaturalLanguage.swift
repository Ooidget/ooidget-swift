// Natural Language's language recognizer, which recognizes none.
public import Foundation

public struct NLLanguage: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let english = NLLanguage(rawValue: "en")
    public static let undetermined = NLLanguage(rawValue: "und")
}

public final class NLLanguageRecognizer: NSObject, @unchecked Sendable {
    public private(set) var dominantLanguage: NLLanguage?
    public override init() { super.init() }
    public func processString(_ string: String) {}
    public func reset() { dominantLanguage = nil }
}
