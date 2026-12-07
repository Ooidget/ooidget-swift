import Combine
import Foundation
import Testing

@testable import OoidgetDrawnUI

/// A view shown by a modifier once it has appeared, in one branch of a switch and then in another.
private struct FadeIn: ViewModifier {
    @State private var visible = false
    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .onAppear { withAnimation { visible = true } }
    }
}

@MainActor private final class FadeMode: ObservableObject {
    @Published var second = false
}

private struct Switching: View {
    @ObservedObject var mode: FadeMode
    var body: some View {
        VStack {
            ZStack {
                if mode.second {
                    Text("second").modifier(FadeIn())
                } else {
                    Text("first").modifier(FadeIn())
                }
            }
        }
    }
}

@Suite @MainActor struct FadeInTests {
    @Test func whatFadesInOnAppearingIsShownAfterASwitchToo() throws {
        let mode = FadeMode()
        let view = try Driven(Switching(mode: mode))
        _ = view.texts
        #expect(view.texts.contains("first"))
        mode.second = true
        _ = view.texts
        #expect(view.texts.contains("second"))
    }
}
