import Foundation
import OoidgetAppKit
import Testing

@testable import OoidgetDrawnUI

private struct Modes: View {
    @State private var mode = 0
    @State private var disabled = false
    @FocusState private var focused: Bool
    var off = false

    var body: some View {
        VStack {
            Picker("Mode", selection: $mode) {
                Text("One").tag(0)
                Text("Two").tag(1)
                Text("Three").tag(2).selectionDisabled(off)
                Text("Four").tag(3)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .focused($focused)
            Text("Mode \(mode)")
            Button("Focus") { focused = true }
        }
        .disabled(disabled)
    }
}

/// The control at one size with two words, as `tasks/mac/r6/controls.json` measures AppKit's.
private struct Sized: View {
    let size: ControlSize

    var body: some View {
        Picker("", selection: .constant(0)) {
            Text("One").tag(0)
            Text("Two").tag(1)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(size)
    }
}

private struct Untagged: View {
    @State private var chosen = "b"

    var body: some View {
        Picker("Untagged", selection: $chosen) {
            ForEach(["a", "b"], id: \.self) { Text($0) }
            ForEach(["c"], id: \.self) { Text($0).tag("tagged") }
        }
        .pickerStyle(SegmentedPickerStyle())
        .labelsHidden()
        Text("Chosen \(chosen)")
    }
}

/// Three segments in a toolbar, the second of which cannot be chosen.
private struct InToolbar: View {
    @State private var mode = 0

    var body: some View {
        NavigationSplitView {
            Text("side")
        } detail: {
            Text("Mode \(mode)")
        }
        .toolbar {
            ToolbarItem {
                Picker("Mode", selection: $mode) {
                    Text("One").tag(0)
                    Text("Two").tag(1).selectionDisabled()
                    Text("Three").tag(2)
                }
                .pickerStyle(.segmented)
            }
        }
    }
}

/// A field and a segmented picker with a segment that cannot be chosen, in a scroll view.
private struct Scrolled: View {
    @State private var mode = 0
    @State private var typed = ""

    var body: some View {
        ScrollView {
            VStack {
                TextField("Field", text: $typed)
                Picker("Mode", selection: $mode) {
                    Text("One").tag(0)
                    Text("Two").tag(1).selectionDisabled()
                }
                .pickerStyle(.segmented)
                Text("Typed \(typed)")
                Color.clear.frame(height: 600)
            }
        }
    }
}

private struct Icons: View {
    var body: some View {
        Picker("Sidebar", selection: .constant(1)) {
            Label("Viewer", systemImage: "iphone").tag(0)
            Label("Inspector", systemImage: "slider.horizontal.3").tag(1)
            Label("Views", systemImage: "square.3.layers.3d").tag(2)
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
        .labelsHidden()
    }
}

/// The grey the solid fill of `box` comes to over the grey `behind`.
private func composited(_ list: [Drawn], _ box: CGRect, over behind: Double) -> Double? {
    // (the list keeps its numbers in 32 bits, the frames in 64: equal to a hundredth of a point)
    func same(_ a: CGRect, _ b: CGRect) -> Bool {
        [a.minX - b.minX, a.minY - b.minY, a.width - b.width, a.height - b.height].allSatisfy { abs($0) < 0.01 }
    }
    for case (let drawn, .solid(let paint)) in list.fills where same(drawn, box) {
        let alpha = Double(paint & 255) / 255
        return behind * (1 - alpha) + Double(paint >> 24) * alpha
    }
    return nil
}

@MainActor private func accentRed(dark: Bool) -> Double {
    Color.accentColor.resolve(dark ? ._dark : ._light, tint: nil).red
}

@MainActor private func selection<Root: View>(_ view: Driven<Root>) throws -> CGRect {
    try #require(view.frame.boxes.first { $0.role == "segment-selection" }).frame
}

@MainActor @Suite struct SegmentedTests {
    @Test func aClickSelectsAndTheSelectionIsDrawnUnderIt() throws {
        let view = try Driven(Modes())
        #expect(try selection(view) == view.element("One", role: "segment").frame)
        view.click(try view.element("Three", role: "segment"))
        #expect(view.texts.contains("Mode 2"))
        let chosen = try view.element("Three", role: "segment")
        #expect(chosen.selected)
        #expect(try selection(view) == chosen.frame)
        let widths = try ["One", "Two", "Three", "Four"].map { try view.element($0, role: "segment").frame.width }
        #expect(widths.allSatisfy { abs($0 - widths[0]) < 0.001 })
    }

    @Test(arguments: [false, true]) func theTrackAndTheSelectionComeOutAsTheMacs(dark: Bool) throws {
        let view = try Driven(Modes(), size: CGSize(width: 360, height: 320))
        let list = Drawn.read(view.host.render(size: CGSize(width: 360, height: 320), isDark: dark).bytes)
        let track = try view.element("Mode", role: "segmented").frame
        let chosen = try selection(view)
        // (tango's r10/drawing.json, "Picker segmented": the window and the track; the selected segment is the accent in
        //  a key window, tango tasks/linux/oracle's h4_picker_segmented_*: here its red)
        let (window, mac): (Double, Double) = dark ? (40, 56) : (255, 235)
        let selected = (accentRed(dark: dark) * 255).rounded()
        let behind = try #require(composited(list, track, over: window))
        #expect(behind.rounded() == mac, "\(behind)")
        let front = try #require(composited(list, chosen, over: behind.rounded()))
        #expect(front.rounded() == selected, "\(front)")
        // (r3's line between two unselected neighbours, on its track of the same ink: here between the second and the
        //  third, and the third and the fourth)
        let lines = list.fills.filter { $0.0.width == 1 }.map(\.0)
        let third = try view.element("Three", role: "segment").frame
        #expect(lines.count == 2 && abs((lines.first?.midX ?? 0) - third.minX) < 0.01, "\(lines)")
        let line = try #require(lines.first.flatMap { composited(list, $0, over: dark ? 48 : 235) })
        #expect(abs(line - (dark ? 100 : 180)) <= 1, "\(line)")
    }

    @Test func aDisabledSegmentAndTheToolbarsEdgesGiveTheControlNoFocus() throws {
        let view = try Driven(InToolbar(), size: CGSize(width: 900, height: 400))
        let control = try view.element("Mode", role: "segmented").frame
        let first = try view.element("One", role: "segment").frame
        let points = [
            // (the disabled segment, the gap after the selected one, the edges beside and above it)
            CGPoint(x: try view.element("Two", role: "segment").frame.midX, y: control.midY),
            CGPoint(x: first.maxX + 1, y: control.midY),
            CGPoint(x: control.minX + 1, y: control.midY),
            CGPoint(x: first.midX, y: control.minY + 1),
        ]
        for point in points {
            view.host.click(point)
            _ = view.frame
            view.press(VirtualKey.right)
            #expect(view.texts.contains("Mode 0"), "\(point)")
            let list = Drawn.read(view.host.render(size: CGSize(width: 900, height: 400), isDark: false).bytes)
            #expect(!list.strokes.contains { $0.1 == 2 }, "a focus ring after \(point)")
        }
        // (the edges are the neighbouring segment's)
        view.host.click(CGPoint(x: control.maxX - 1, y: control.midY))
        #expect(view.texts.contains("Mode 2"))
    }

    @Test func aDisabledSegmentLetsTheWheelScrollAndLeavesAFieldItsFocus() throws {
        let view = try Driven(Scrolled())
        view.click(try view.element("Field"))
        let before = try view.element("Two", role: "segment").frame
        let middle = CGPoint(x: before.midX, y: before.midY)
        view.host.click(middle)
        view.type("a")
        #expect(view.texts.contains("Typed a"), "\(view.texts)")
        // (a notch toward the end)
        view.host.handle(.wheel(x: middle.x, y: middle.y, w: 0, h: 0, dx: 0, dy: -1, modifiers: .init()))
        #expect(try view.element("Two", role: "segment").frame.minY != before.minY)
    }

    @Test func aForEachTagsItsSegmentsWithItsElements() throws {
        let view = try Driven(Untagged())
        #expect(try view.element("b", role: "segment").selected)
        view.click(try view.element("a", role: "segment"))
        #expect(view.texts.contains("Chosen a"))
        // (a tag of the content's own goes before the element's)
        view.click(try view.element("c", role: "segment"))
        #expect(view.texts.contains("Chosen tagged"))
    }

    @Test func theArrowsMoveTheSelectionOfAFocusedControlAndPassADisabledSegment() throws {
        let view = try Driven(Modes(off: true))
        view.press(VirtualKey.right)
        #expect(view.texts.contains("Mode 0"))
        // (a click gives the control no focus, as on a Mac without full keyboard access)
        view.click(try view.element("Two", role: "segment"))
        view.press(VirtualKey.right)
        #expect(view.texts.contains("Mode 1"))
        view.click(try view.element("Focus"))
        // (the next frame gives the control the focus the app asks for)
        _ = view.frame
        view.press(VirtualKey.right)
        #expect(view.texts.contains("Mode 3"))
        view.press(VirtualKey.right)
        #expect(view.texts.contains("Mode 3"))
        view.press(VirtualKey.left)
        #expect(view.texts.contains("Mode 1"))
    }

    @Test func aDisabledSegmentIsNotSelected() throws {
        let view = try Driven(Modes(off: true))
        let off = try view.element("Three", role: "segment")
        #expect(!off.enabled)
        view.click(off)
        #expect(view.texts.contains("Mode 0"))
    }

    @Test(arguments: [
        (ControlSize.mini, 68.0, 16.0), (.small, 83, 20), (.regular, 98, 24), (.large, 106, 28),
        (.extraLarge, 122, 36),
    ])
    func theControlIsAsLargeAsAppKits(size: ControlSize, width: Double, height: Double) throws {
        let view = try Driven(Sized(size: size))
        let box = try view.element("", role: "segmented").frame
        // (a point for Inter's words; mini's are set in the small face here, see README, "Fitted to macOS 27")
        #expect(abs(box.width - width) <= (size == .mini ? 6 : 1), "\(box.width) for \(width)")
        #expect(Double(box.height) == height)
    }

    @Test func iconsAloneMakeNarrowSegments() throws {
        let view = try Driven(Icons())
        let box = try view.element("Sidebar", role: "segmented").frame
        // (r3's sidebar picker: three of 26)
        #expect(abs(box.width - 78) <= 2, "\(box)")
        #expect(!view.texts.contains("Viewer"))
        #expect(try view.element("Inspector", role: "segment").selected)
    }
}
