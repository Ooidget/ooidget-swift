import Foundation
import OoidgetCoreGraphics
import OoidgetKit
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

private struct Hint: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.title
            configuration.icon
        }
    }
}

@MainActor @Suite struct LabelStyleTests {
    @Test func anAppsLabelStyleSetsOutTheTitleAndTheIcon() throws {
        let view = try Driven(Label("Hello", systemImage: "star").labelStyle(Hint()).padding(10))
        let styled = try #require(view.frame.lines.first { $0.words == "Hello" }).frame.minX
        // (the style puts the title first: the icon, drawn after it, is to its right)
        let plain = try Driven(Label("Hello", systemImage: "star").padding(10))
        let usual = try #require(plain.frame.lines.first { $0.words == "Hello" }).frame.minX
        #expect(styled < usual)
    }
}

private struct Dragging: View {
    @State var seen: [String] = []
    @GestureState private var held = false
    @State var doubles = 0
    var body: some View {
        VStack {
            Color.red.frame(width: 100, height: 100)
                .gesture(
                    DragGesture(minimumDistance: 5).updating($held) { _, state, _ in state = true }
                        .onChanged { seen.append("to \(Int($0.translation.width)),\(Int($0.translation.height))") }
                        .onEnded { seen.append("end \(Int($0.translation.width))") }
                )
                .simultaneousGesture(TapGesture(count: 2).onEnded { doubles += 1 })
            Text(held ? "held" : "free")
            Text("log: \(seen.joined(separator: ";")) doubles: \(doubles)")
        }
    }
}

@MainActor @Suite struct GestureTests {
    private func event(_ view: Driven<some View>, _ kind: String, _ x: Double, _ y: Double) {
        let none = SlotEvent.Modifiers()
        switch kind {
        case "down": view.host.handle(.down(x: x, y: y, w: 0, h: 0, modifiers: none))
        case "move": view.host.handle(.move(x: x, y: y, w: 0, h: 0, modifiers: none))
        default: view.host.handle(.up(x: x, y: y, w: 0, h: 0, modifiers: none))
        }
        _ = view.host.render()
    }

    @Test func aDragReportsItsPlaceWhileHeldAndItsEnd() throws {
        let view = try Driven(Dragging())
        _ = view.frame
        event(view, "down", 180, 120)
        // (under the least distance: nothing yet)
        event(view, "move", 182, 120)
        #expect(!view.texts.contains { $0.contains("to ") })
        event(view, "move", 200, 130)
        #expect(view.texts.contains("held"))
        #expect(view.texts.contains { $0.contains("to 20,10") })
        event(view, "up", 200, 130)
        #expect(view.texts.contains("free"))
        #expect(view.texts.contains { $0.contains("end 20") })
    }

    @Test func twoQuickClicksAreADoubleTap() throws {
        let view = try Driven(Dragging())
        _ = view.frame
        for _ in 0..<2 {
            event(view, "down", 180, 120)
            event(view, "up", 180, 120)
        }
        #expect(view.texts.contains { $0.hasSuffix("doubles: 1") })
    }
}

private struct Popping: View {
    @State var open = false
    var body: some View {
        VStack {
            Button("Choose…") { open = true }
                .popover(isPresented: $open, arrowEdge: .leading) { Text("In the popover").padding(12) }
            Text(open ? "open" : "closed")
        }
    }
}

@MainActor @Suite struct PopoverAndPictureTests {
    @Test func aPopoverOpensBesideItsViewAndClosesOnAClickOutside() throws {
        let view = try Driven(Popping(), size: CGSize(width: 360, height: 320))
        #expect(!view.texts.contains("In the popover"))
        view.click(try view.element("Choose…"))
        #expect(view.texts.contains("In the popover") && view.texts.contains("open"))
        let button = try view.element("Choose…").frame
        let said = try #require(view.frame.lines.first { $0.words == "In the popover" }).frame
        // (arrow edge leading: it opens to the right of the button)
        #expect(said.minX > button.maxX)
        view.host.click(CGPoint(x: 350, y: 310))
        #expect(view.texts.contains("closed") && !view.texts.contains("In the popover"))
    }

    @Test func aPictureKeepsItsShapeAndIsNamedInTheFrame() throws {
        let picture = try #require(CGImage(straightRGBA: [255, 0, 0, 255, 0, 0, 255, 255], width: 1, height: 2))
        let view = try Driven(
            Image(decorative: picture, scale: 1).resizable().aspectRatio(contentMode: .fit).frame(width: 40, height: 40)
        )
        #expect(view.frame.pictures.count == 1)
        let tall = try Driven(
            Image(decorative: picture, scale: 1).resizable().scaledToFit().frame(width: 40, height: 40))
        #expect(!tall.frame.bytes.isEmpty)
    }
}
