/// One of a bundle's token sets, read by dotted name (`page.p.size`), references (`{font.ui}`) followed.
public struct BundleTokens {
    private let set: JSON?
    private static let maxReferences = 8

    public init(_ bundle: JSON, set name: String) { set = bundle["tokens"]?[name] }

    public func number(_ name: String) -> Double? { value(name)?.number }
    public func string(_ name: String) -> String? { value(name)?.string }

    private func value(_ name: String) -> JSON? {
        var current = name
        for _ in 0..<Self.maxReferences {
            var node = set
            for part in current.split(separator: ".") { node = node?[String(part)] }
            guard let value = node?["$value"] else { return nil }
            guard let text = value.string, text.hasPrefix("{"), text.hasSuffix("}") else { return value }
            current = String(text.dropFirst().dropLast())
        }
        return nil
    }
}
