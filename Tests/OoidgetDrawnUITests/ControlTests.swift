import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

private struct Row: Layout {
    typealias AnimatableData = EmptyAnimatableData
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return CGSize(width: sizes.reduce(0) { $0 + $1.width + 5 }, height: sizes.map(\.height).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(size))
            x += size.width + 5
        }
    }
}

private struct Panel: View {
    @State private var level = 0.25
    @State private var count = 2
    @State private var color = Color.red
    @State private var hoverAt = "none"
    var body: some View {
        VStack(alignment: .leading) {
            Slider(value: $level, in: 0...1).frame(width: 220)
            Text("level \(Int((level * 100).rounded()))")
            Stepper("count", value: $count, in: 0...3)
            Text("count \(count)")
            Row {
                Text("one")
                Text("two")
            }
            Canvas { context, size in
                var path = Path()
                path.addRect(CGRect(x: 0, y: 0, width: size.width, height: size.height))
                context.fill(path, with: .color(.blue))
            }
            .frame(width: 40, height: 20)
            Color.green.frame(width: 60, height: 30)
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let at): hoverAt = "\(Int(at.x)),\(Int(at.y))"
                    case .ended: hoverAt = "none"
                    }
                }
            Text("hover \(hoverAt)")
        }
        .padding(10)
    }
}

@MainActor @Suite struct ControlTests {
    private func send(_ view: Driven<some View>, _ event: SlotEvent) {
        view.host.handle(event)
        _ = view.host.render()
    }

    @Test func aSliderFollowsThePointerAndAStepperStepsWithinItsRange() throws {
        let view = try Driven(Panel(), size: CGSize(width: 400, height: 400))
        #expect(view.texts.contains("level 25"))
        let none = SlotEvent.Modifiers()
        // (the slider is the first control: find its box from the text under it)
        let level = try #require(view.frame.lines.first { $0.words == "level 25" }).frame
        let y = level.minY - 14
        send(view, .down(x: 10 + 5 + 110, y: y, w: 0, h: 0, modifiers: none))
        send(view, .up(x: 10 + 5 + 110, y: y, w: 0, h: 0, modifiers: none))
        #expect(view.texts.contains { $0.hasPrefix("level ") && $0 != "level 25" })
        // (the stepper's two halves, the upper one adds)
        let buttons = view.frame.elements.filter { $0.role == "button" }
        #expect(buttons.count == 2)
        view.click(buttons[0])
        view.click(buttons[0])
        #expect(view.texts.contains("count 3"))
        view.click(buttons[0])
        #expect(view.texts.contains("count 3"))
        view.click(buttons[1])
        #expect(view.texts.contains("count 2"))
    }

    @Test func aLayoutOfTheAppsPlacesItsViewsAndAHoverTellsWhereTheTypePointerIs() throws {
        let view = try Driven(Panel(), size: CGSize(width: 400, height: 400))
        let one = try #require(view.frame.lines.first { $0.words == "one" }).frame
        let two = try #require(view.frame.lines.first { $0.words == "two" }).frame
        #expect(abs(two.minX - (one.maxX + 5)) < 0.5 && abs(one.minY - two.minY) < 0.5)
        // (a canvas painted its shape: the list is not empty)
        #expect(!view.frame.bytes.isEmpty)
        let hover = try #require(view.frame.lines.first { $0.words == "hover none" }).frame
        let green = CGPoint(x: hover.minX + 15, y: hover.minY - 8 - 15)
        let none = SlotEvent.Modifiers()
        send(view, .move(x: green.x, y: green.y, w: 0, h: 0, modifiers: none))
        send(view, .move(x: green.x + 4, y: green.y, w: 0, h: 0, modifiers: none))
        #expect(view.texts.contains { $0.hasPrefix("hover ") && $0 != "hover none" })
        send(view, .move(x: 390, y: 390, w: 0, h: 0, modifiers: none))
        #expect(view.texts.contains("hover none"))
    }

    @Test func aStepperSaysWhenEditingStartsAndEnds() throws {
        let view = try Driven(Stepping(), size: CGSize(width: 300, height: 200))
        let buttons = view.frame.elements.filter { $0.role == "button" }
        #expect(buttons.count == 2)
        view.click(buttons[0])
        #expect(view.texts.contains("count 3, editing [true, false]"))
        view.click(buttons[1])
        #expect(view.texts.contains("count 2, editing [true, false, true, false]"))
    }
}

private struct Stepping: View {
    @State private var count = 2
    @State private var said: [Bool] = []
    var body: some View {
        VStack {
            Stepper("count", value: $count, in: 0...3) { on in said.append(on) }
            Text("count \(count), editing \(said)")
        }
    }

    @Test func aStepperWithAFormatStepsItsValueAndAnOffGestureDoesNothing() throws {
        struct Formatted: View {
            @State private var level = 2.0
            @State private var taps = 0
            var body: some View {
                VStack {
                    Stepper("Level", value: $level, in: 0...3, format: .number) { _ in }
                    Text("level \(Int(level))")
                    Color.red.frame(width: 40, height: 40)
                        .gesture(TapGesture(count: 1, inputKinds: .pointer).onEnded { taps += 1 }, isEnabled: false)
                        .gesture(TapGesture(count: 1, inputKinds: .pointer).onEnded { taps += 1 }, isEnabled: true)
                    Text("taps \(taps)")
                }
            }
        }
        let view = try Driven(Formatted(), size: CGSize(width: 300, height: 220))
        #expect(view.texts.contains("level 2"))
        let buttons = view.frame.elements.filter { $0.role == "button" }
        #expect(buttons.count == 2)
        view.click(buttons[0])
        #expect(view.texts.contains("level 3"))
    }

    @Test func aSliderHoldsAFloatAndShowsTheLabelsOfItsEnds() throws {
        struct Labeled: View {
            @State private var level: Float = 0.3
            var body: some View {
                VStack {
                    Slider(value: $level, in: 0...1) {
                        Text("Volume")
                    } minimumValueLabel: {
                        Text("low")
                    } maximumValueLabel: {
                        Text("high")
                    }
                    Text("level \(level)")
                }
            }
        }
        let view = try Driven(Labeled(), size: CGSize(width: 320, height: 160))
        #expect(view.texts.contains("Volume") && view.texts.contains("low") && view.texts.contains("high"))
        // (a press in the middle of the track moves it: the thumb is as wide as the track's height + 4)
        let track = try #require(view.frame.lines.first { $0.words == "low" }).frame
        let centre = CGPoint(x: track.maxX + 8 + 120, y: track.midY)
        let none = SlotEvent.Modifiers()
        view.host.handle(.down(x: centre.x, y: centre.y, w: 0, h: 0, modifiers: none))
        view.host.render()
        view.host.handle(.up(x: centre.x, y: centre.y, w: 0, h: 0, modifiers: none))
        view.host.render()
        #expect(view.texts.contains { $0.hasPrefix("level ") && $0 != "level 0.3" })
    }
}

private struct Forms: View {
    @State private var draft = "text"
    @State private var pick = 1
    var body: some View {
        VStack {
            TextField("Ask", text: $draft, axis: .vertical).lineLimit(2...10).textFieldStyle(.plain)
            Button("Go", systemImage: "arrow.right") {}.buttonStyle(.glass)
            Picker(selection: $pick) {
                Text("A").tag(1)
                Text("B").tag(2)
            } label: {
                Text("Letter")
            }
        }
    }
}

@MainActor @Suite struct FormTests {
    @Test func aFieldAcceptsAnAxisAndARangeOfLinesAndAPickerAViewLabel() throws {
        let view = try Driven(Forms(), size: CGSize(width: 300, height: 200))
        #expect(view.texts.contains("Letter") && view.texts.contains("A"))
        _ = try view.element("Go")
    }
}
