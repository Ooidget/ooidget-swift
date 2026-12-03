import Foundation
import OoidgetKit
import Testing

/// A module compiled and not run (`Application.checkModule`).
@Suite struct ModuleCheckTests {
    private func problem(_ source: String) throws -> Application.ModuleProblem? {
        try host.with { app, _ in app.checkModule(name: "m", source: source) }
    }

    @Test func aModuleThatCompilesHasNoProblem() throws {
        #expect(try problem("export function f(x) { return x + 1; }\n") == nil)
        #expect(try problem("import { g } from \"./nowhere.js\";\nexport const k = () => g();\n") == nil)
    }

    @Test func aSyntaxErrorSaysItsLineAndUTF16Column() throws {
        let found = try #require(try problem("export const a = 1;\nconst s = \"\u{1F642}\u{E9}\"; x +;\n"))
        #expect(found.message == "SyntaxError: unexpected token in expression: ';'")
        // (`const s = "` is 11 units, the emoji two, the e-acute one, `"; x +` six: the ';' is the 21st)
        #expect(found.line == 2 && found.column == 21)
    }

    @Test func nothingOfAModuleRuns() throws {
        let start = Date()
        #expect(try problem("while (true) {}\nthrow new Error(\"boom\");\n") == nil)
        #expect(Date().timeIntervalSince(start) < 2)
    }

    @Test func anErrorTheEngineCannotPlaceHasNoLine() throws {
        let found = try #require(try problem("export { nothing };\n"))
        #expect(found.message.contains("nothing") && found.line == nil && found.column == nil)
    }

    @Test func aNULIsAProblemNotTheEndOfTheText() throws {
        let found = try #require(try problem("export const a = 1;\n  \0 x +;"))
        #expect(found.line == 2 && found.column == 3)
    }

    @Test func itNeedsNoUIThread() async throws {
        let found = try await Task.detached { try problem("x +;") }.value
        #expect(found?.line == 1 && found?.column == 4)
    }
}
