import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

private struct Typing: View {
    @State private var typed = ""

    var body: some View {
        VStack {
            TextField("Name", text: $typed)
            Text("[\(typed)]")
        }
        .padding(10)
    }
}

@MainActor @Suite struct EditingTests {
    @Test func theCaretMovesSelectsAndErases() throws {
        let view = try Driven(Typing(), size: CGSize(width: 200, height: 100))
        view.click(try view.element("Name"))
        view.type("abcd")
        view.press(VirtualKey.left)
        view.press(VirtualKey.backspace)
        #expect(view.texts.contains("[abd]"))
        view.press(VirtualKey.home)
        view.press(VirtualKey.delete)
        #expect(view.texts.contains("[bd]"))
        view.press(VirtualKey.a, ctrl: true)
        view.type("x")
        #expect(view.texts.contains("[x]"))
        view.press(VirtualKey.a, ctrl: true)
        view.press(VirtualKey.c, ctrl: true)
        view.press(VirtualKey.end)
        view.press(VirtualKey.v, ctrl: true)
        #expect(view.texts.contains("[xx]"))
    }

    @Test func pathDataIsReadRelativeRepeatedAndWithExponents() {
        let path = SVGPath.parse("M1 1h2v2 l-2 0zm1e0 0L3e-0 4", scale: 2, origin: .zero)
        #expect(
            path.verbs == [
                .move(2, 2), .line(6, 2), .line(6, 6), .line(2, 6), .close, .move(4, 2), .line(6, 8),
            ])
    }

    @Test func inlineMarkdownMarksItsRuns() throws {
        let text = try AttributedString(markdown: "a **b** `c_d` [e](https://example.org) snake_case_name")
        #expect(String(text.characters) == "a b c_d e snake_case_name")
        let marked = text.runs.map { run in
            (String(text[run.range].characters), run.inlinePresentationIntent, run.link?.absoluteString)
        }
        #expect(marked.contains { $0.0 == "b" && $0.1 == .stronglyEmphasized })
        #expect(marked.contains { $0.0 == "c_d" && $0.1 == .code })
        #expect(marked.contains { $0.0 == "e" && $0.2 == "https://example.org" })
    }
}
