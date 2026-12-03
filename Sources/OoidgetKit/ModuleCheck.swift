import COoidgetApp
import Foundation

extension Application {
    /// Why a module's source does not compile.
    public struct ModuleProblem: Equatable, Sendable {
        /// The engine's words, "SyntaxError: ...".
        public var message: String
        /// The line, from 1; nil, as `column` is, where the engine names no place (an export of a name nothing declares).
        public var line: Int?
        /// The column, from 1, in UTF-16 units (what an editor's caret is counted in).
        public var column: Int?

        public init(message: String, line: Int? = nil, column: Int? = nil) {
            self.message = message
            self.line = line
            self.column = column
        }

        /// The host's answer (`oo_check_module`'s JSON); text that is none still reads as a problem, in its own words.
        init(answer: String) {
            let json = JSON(text: answer)
            self.init(
                message: json?["message"]?.string ?? answer, line: json?["line"]?.number.map { Int($0) },
                column: json?["column"]?.number.map { Int($0) })
        }
    }

    /// Whether `source` compiles as the ES module `name`: nil when it does. Nothing of the module runs - no top-level
    /// statement, so no side effect and no loop that never ends - and what it imports is not looked for: an unknown
    /// module or name, and anything thrown at its top level, are found only as `call` loads it. Callable from any thread.
    public func checkModule(name: String, source: String) -> ModuleProblem? {
        // (the host reads C strings: what follows a NUL would go unchecked)
        if let nul = source.unicodeScalars.firstIndex(of: "\0") {
            let before = source.unicodeScalars[..<nul]
            let lines = String(String.UnicodeScalarView(before)).split(
                omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            return ModuleProblem(
                message: "SyntaxError: the source holds a NUL character", line: lines.count,
                column: (lines.last?.utf16.count ?? 0) + 1)
        }
        return oo_check_module(name, source).map { ModuleProblem(answer: String(cString: $0)) }
    }
}
