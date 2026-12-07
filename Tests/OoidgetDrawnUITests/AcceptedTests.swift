import Foundation
import Testing

@testable import OoidgetDrawnUI

@MainActor private final class Counts {
    var escapes = 0
    var downs = 0
}

private struct Keyed: View {
    let counts: Counts
    @State private var typed = ""
    var body: some View {
        VStack {
            TextField("Search", text: $typed)
                .onKeyPress(.escape) {
                    counts.escapes += 1
                    return .handled
                }
                .onKeyPress(keys: [.downArrow]) { _ in
                    counts.downs += 1
                    return .ignored
                }
            Text("Typed: \(typed)")
                .rotationEffect(.degrees(90))
                .transition(.opacity.combined(with: .move(edge: .bottom)))
                .layoutPriority(1)
        }
        .padding(10)
    }
}

@MainActor @Suite struct AcceptedTests {
    @Test func aFieldsKeysAreOfferedToItsKeyPressHandlersFirst() throws {
        let counts = Counts()
        let view = try Driven(Keyed(counts: counts))
        view.click(try view.element("Search"))
        view.press(VirtualKey.escape)
        #expect(counts.escapes == 1)
        // (ignored: the editor still takes it)
        view.press(VirtualKey.down)
        #expect(counts.downs == 1)
        view.type("a")
        #expect(view.texts.contains("Typed: a"))
    }
}
