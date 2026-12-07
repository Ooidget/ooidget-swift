// os's logger: its messages go to standard error.
public import Foundation

public struct Logger: Sendable {
    let subsystem: String
    let category: String
    public init(subsystem: String, category: String) {
        (self.subsystem, self.category) = (subsystem, category)
    }
    public init() { self.init(subsystem: "", category: "") }
    private func write(_ level: String, _ message: String) {
        FileHandle.standardError.write(Data("[\(level)] \(subsystem):\(category) \(message)\n".utf8))
    }
    public func debug(_ message: @autoclosure () -> String) {}
    public func info(_ message: @autoclosure () -> String) {}
    public func notice(_ message: @autoclosure () -> String) { write("notice", message()) }
    public func error(_ message: @autoclosure () -> String) { write("error", message()) }
    public func warning(_ message: @autoclosure () -> String) { write("warning", message()) }
    public func fault(_ message: @autoclosure () -> String) { write("fault", message()) }
    public func log(_ message: @autoclosure () -> String) { write("log", message()) }
}
