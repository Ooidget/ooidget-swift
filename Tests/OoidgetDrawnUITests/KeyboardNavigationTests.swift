import Foundation
import Testing

@testable import OoidgetDrawnUI

@MainActor private final class Presses { var made: [String] = [] }

private struct Ringed: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Face(label: AnyView(configuration.label)) }
    struct Face: View {
        let label: AnyView
        @Environment(\.isFocused) private var focused
        var body: some View {
            HStack(spacing: 0) {
                label
                if focused { Text("ring") }
            }
        }
    }
}

private struct Buttons: View {
    let presses: Presses
    var keyboard = true
    @State private var isOpen = true
    var body: some View {
        VStack(spacing: 10) {
            Button("One") { presses.made.append("one") }
            if isOpen {
                Button("Two") {
                    presses.made.append("two")
                    isOpen = false
                }
            }
            Color.clear.frame(width: 50, height: 20)
                .focusable(true, interactions: .activate)
                .onKeyPress(.space) {
                    presses.made.append("view")
                    return .handled
                }
        }
        .buttonStyle(Ringed())
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable()
        .onKeyPress(.escape) {
            presses.made.append("escape")
            return .handled
        }
        .keyboardNavigation(keyboard)
    }
}

@MainActor struct KeyboardNavigationTests {
    private func press(_ code: Int, _ shown: Driven<Buttons>) {
        shown.host.handle(.key(key: code, modifiers: .init()))
        _ = shown.frame
    }

    @Test func tabGoesToButtonsAndSpaceOrReturnPressesThem() throws {
        let presses = Presses()
        let shown = try Driven(Buttons(presses: presses))
        _ = shown.frame
        press(VirtualKey.tab, shown)
        #expect(shown.texts.filter { $0 == "ring" }.count == 1)
        press(VirtualKey.space, shown)
        press(VirtualKey.enter, shown)
        #expect(presses.made == ["one", "one"])
        press(VirtualKey.tab, shown)
        press(VirtualKey.tab, shown)
        press(VirtualKey.space, shown)
        #expect(presses.made == ["one", "one", "view"])
    }

    @Test func aButtonThatGoesLeavesTheKeysToTheViewRoundIt() throws {
        let presses = Presses()
        let shown = try Driven(Buttons(presses: presses))
        _ = shown.frame
        press(VirtualKey.tab, shown)
        press(VirtualKey.tab, shown)
        press(VirtualKey.enter, shown)
        press(VirtualKey.escape, shown)
        #expect(presses.made == ["two", "escape"])
    }

    @Test func aClickTakesTheFocusFromAButton() throws {
        let presses = Presses()
        let shown = try Driven(Buttons(presses: presses))
        _ = shown.frame
        press(VirtualKey.tab, shown)
        let two = try shown.element("Two", role: "button").frame
        shown.host.click(CGPoint(x: two.midX, y: two.midY))
        #expect(!shown.texts.contains("ring"))
        press(VirtualKey.enter, shown)
        #expect(presses.made == ["two"])
    }

    @Test func returnIsTheFocusedButtonsBeforeTheDefaultOnes() throws {
        let presses = Presses()
        let shown = try Driven(
            VStack {
                Button("Cancel") { presses.made.append("cancel") }
                Button("OK") { presses.made.append("ok") }.keyboardShortcut(.defaultAction)
            }
            .keyboardNavigation())
        _ = shown.frame
        for key in [VirtualKey.enter, VirtualKey.tab, VirtualKey.enter] {
            shown.host.handle(.key(key: key, modifiers: .init()))
            _ = shown.frame
        }
        #expect(presses.made == ["ok", "cancel"])
    }

    @Test func withoutItTabLeavesButtonsAlone() throws {
        let presses = Presses()
        let shown = try Driven(Buttons(presses: presses, keyboard: false))
        _ = shown.frame
        press(VirtualKey.tab, shown)
        press(VirtualKey.space, shown)
        #expect(presses.made == ["view"])
    }
}
