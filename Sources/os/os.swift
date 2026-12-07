// os's logger: its messages go to standard error. Its string interpolation takes `privacy:` as the system's does.
public import Foundation

public enum OSLogPrivacy: Sendable { case auto, `public`, `private`, sensitive }

public struct OSLogMessage: ExpressibleByStringInterpolation, ExpressibleByStringLiteral, Sendable {
    public struct StringInterpolation: StringInterpolationProtocol {
        var text = ""
        public init(literalCapacity: Int, interpolationCount: Int) { text.reserveCapacity(literalCapacity) }
        public mutating func appendLiteral(_ literal: String) { text += literal }
        public mutating func appendInterpolation<T>(_ value: @autoclosure () -> T, privacy: OSLogPrivacy = .auto) {
            text += "\(value())"
        }
    }
    let text: String
    public init(stringLiteral value: String) { text = value }
    public init(stringInterpolation: StringInterpolation) { text = stringInterpolation.text }
}

public struct Logger: Sendable {
    let subsystem: String
    let category: String
    public init(subsystem: String, category: String) {
        (self.subsystem, self.category) = (subsystem, category)
    }
    public init() { self.init(subsystem: "", category: "") }
    private func write(_ level: String, _ message: OSLogMessage) {
        FileHandle.standardError.write(Data("[\(level)] \(subsystem):\(category) \(message.text)\n".utf8))
    }
    public func debug(_ message: OSLogMessage) {}
    public func info(_ message: OSLogMessage) {}
    public func notice(_ message: OSLogMessage) { write("notice", message) }
    public func error(_ message: OSLogMessage) { write("error", message) }
    public func warning(_ message: OSLogMessage) { write("warning", message) }
    public func fault(_ message: OSLogMessage) { write("fault", message) }
    public func log(_ message: OSLogMessage) { write("log", message) }
}
