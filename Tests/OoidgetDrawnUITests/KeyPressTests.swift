import Foundation
import Testing

@testable import OoidgetDrawnUI

private struct TypedOver: View {
    let takes: CharacterSet
    let heard: (String) -> Void
    @State private var text = ""
    var body: some View {
        TextField("Name", text: $text)
            .onKeyPress(characters: takes) { press in
                heard(press.characters)
                return .handled
            }
    }
}

private struct FocusedByAButton: View {
    @State private var text = "abc"
    @FocusState private var focused: Bool
    var body: some View {
        VStack {
            TextField("Name", text: $text).focused($focused)
            Text("Is \(text)")
            Button("Edit") { focused = true }
        }
    }
}

@MainActor struct NamedFontTests {
    @Test func interIsSetAtItsOwnWidth() throws {
        let words = "Desert Eagle | Printstream"
        let shown = try Driven(
            VStack {
                Text(words).font(.custom("Inter", size: 20))
                Text(words).font(.system(size: 20))
                Text(words).font(.custom("Not there", size: 20))
            }, size: CGSize(width: 500, height: 200))
        let widths = shown.frame.lines.map { Double($0.frame.width) }
        let own = try Driven<Text>.application().textWidth(words, family: "", size: 20, weight: 400)
        #expect(widths.count == 3 && abs(widths[0] - Double(own)) < 0.5)
        #expect(widths[0] > widths[1] && widths[1] == widths[2])
    }
}

private struct Phased: View {
    let phases: KeyPress.Phases
    let heard: () -> Void
    @State private var text = ""
    var body: some View {
        TextField("Name", text: $text)
            .onKeyPress(characters: .letters, phases: phases) { _ in
                heard()
                return .handled
            }
    }
}

@MainActor struct KeyPressTests {
    @Test func charactersThatAreHandledAreNotTyped() throws {
        var heard: [String] = []
        let shown = try Driven(TypedOver(takes: .decimalDigits) { heard.append($0) })
        let field = try #require(shown.frame.elements.first).frame
        shown.host.click(CGPoint(x: field.midX, y: field.midY))
        for letter in ["a", "1", "b"] {
            shown.host.handle(.char(text: letter, modifiers: .init()))
            shown.host.render()
        }
        #expect(heard == ["1"])
        #expect(shown.texts.contains("ab"))
    }

    @Test func aFieldGivenTheKeysStartsAtItsEnd() throws {
        let shown = try Driven(FocusedByAButton())
        let button = try shown.element("Edit", role: "button").frame
        shown.host.click(CGPoint(x: button.midX, y: button.midY))
        shown.host.render()
        shown.host.handle(.char(text: "d", modifiers: .init()))
        #expect(shown.texts.contains("Is abcd"))
    }
    @Test func aKeyPressToldOnlyOfTheKeyGoingUpIsNotHandledOnTheWayDown() throws {
        var up = 0
        let lifted = try Driven(Phased(phases: [.up]) { up += 1 })
        let field = try #require(lifted.frame.elements.first).frame
        lifted.host.click(CGPoint(x: field.midX, y: field.midY))
        lifted.host.handle(.char(text: "a", modifiers: .init()))
        #expect(lifted.frame.texts.contains("a") && up == 0)
        var down = 0
        let pressed = try Driven(Phased(phases: [.down]) { down += 1 })
        let other = try #require(pressed.frame.elements.first).frame
        pressed.host.click(CGPoint(x: other.midX, y: other.midY))
        pressed.host.handle(.char(text: "a", modifiers: .init()))
        #expect(down == 1 && !pressed.frame.texts.contains("a"))
    }

}
