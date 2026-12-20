import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

private struct TickDocument: View {
    @State private var level = 0.4
    var body: some View {
        VStack {
            Slider(value: $level, in: 0...1, neutralValue: 0.5) {
                Text("Level")
            } currentValueLabel: {
                Text("40%")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("1")
            } ticks: {
                SliderTick(0.0)
                SliderTick(0.5)
                SliderTick(1.0)
            }
            Text("value \(level)")
        }
    }
}

private struct Timed: View {
    var body: some View {
        TimelineView(.periodic(from: Date(), by: 1)) { context in
            Text("tick \(context.cadence == .seconds || context.cadence == .live)")
        }
    }
}

private struct FixedDetent: CustomPresentationDetent {
    typealias Context = PresentationDetent.Context
    static func height(in context: Context) -> CGFloat? { context.maxDetentValue * 0.5 }
}

private struct Gesture: NSGestureRecognizerRepresentable {
    typealias NSGestureRecognizerType = NSGestureRecognizer
    typealias Context = NSGestureRecognizerRepresentableContext<Gesture>
    func makeNSGestureRecognizer(context: Context) -> NSGestureRecognizer { NSGestureRecognizer() }
    func updateNSGestureRecognizer(_ recognizer: NSGestureRecognizer, context: Context) {}
    func handleNSGestureRecognizerAction(_ recognizer: NSGestureRecognizer, context: Context) {}
    var body: some View { Color.clear.frame(width: 10, height: 10) }
}

private struct Weight: TextAttribute { let value: Int }

@MainActor private struct PreviewStyle: PreviewModifier {
    func body(content: Content, context: Void) -> some View { content }
}

private struct FormattedField: View {
    @State private var count = 3
    @State private var edits: [Bool] = []
    @State private var commits = 0
    @State private var selection: TextSelection? = TextSelection(ranges: [0..<1])

    var body: some View {
        VStack {
            TextField("Count", value: $count, format: .number)
            TextField(text: .constant("Ada"), selection: $selection) {
                Text("Person")
            }
            TextField(
                "Edits", text: .constant(""),
                onEditingChanged: { edits.append($0) },
                onCommit: { commits += 1 })
            Text("count \(count) edits \(edits.count) commits \(commits)")
            Text("style \(Text.LineStyle.single.pattern == .solid ? "solid" : "other")")
        }
    }
}

@MainActor @Suite struct MoreAPIsTests {
    @Test func sliderWithTicksAndTimelineAndDetentsWork() throws {
        let slider = try Driven(TickDocument(), size: CGSize(width: 340, height: 160))
        #expect(slider.texts.contains("Level") && slider.texts.contains { $0.hasPrefix("value ") })
        #expect(SliderTick(0.2) < SliderTick(0.8) && SliderTick(0.5).id == SliderTick(0.5).id)
        let timeline = try Driven(Timed(), size: CGSize(width: 200, height: 80))
        #expect(timeline.texts.contains("tick true"))
        #expect(PresentationDetent.medium != .large && PresentationDetent.fraction(0.3) == .fraction(0.3))
        let custom = PresentationDetent.custom(FixedDetent.self)
        #expect(custom != .medium)
        #expect(FixedDetent.height(in: .init(maxDetentValue: 400)) == 200)
        let context = PresentationDetent.Context(maxDetentValue: 300)
        #expect(context.maxDetentValue == 300)
        _ = (Anchor<CGRect>.Source.bounds, PopoverAttachmentAnchor.rect(.bounds), PopoverAttachmentAnchor.point(.top))
        _ = Gesture()
        _ = PreviewStyle()
    }

    @Test func springAndTransitionTypesCompute() {
        let spring = Spring(duration: 0.5, bounce: 0.3)
        #expect(abs(spring.bounce - 0.3) < 0.01 && spring.duration > 0)
        #expect(abs(spring.value(target: 1, initialVelocity: 0, time: 0) - 0) < 0.001)
        #expect(
            abs(
                spring.value(
                    target: 1, initialVelocity: 0,
                    time: spring.value(target: 1, initialVelocity: 0, time: 10) > 0 ? 10 : 10) - 1) < 0.01)
        let smooth = Spring.smooth(duration: 0.4)
        #expect(smooth.bounce == 0)
        _ = Animation.spring(spring)
        #expect(TransitionPhase.identity.value == 1 && !TransitionPhase.willAppear.isIdentity)
        let transition = BlurReplaceTransition()
        #expect(transition.configuration == BlurReplaceTransition.Configuration())
        #expect(AnyTransition.blurReplace == .opacity)
    }
}

@MainActor private struct TryPreview {
    static func tryContext() { () }
    @Test func aTextLayoutIsACollectionOfLinesRunsAndSlices() {
        let layout = Text.Layout(text: "hello world", width: 80, height: 30)
        #expect(layout.count == 2 && layout.startIndex == 0 && layout.endIndex == 2)
        #expect(!layout.isTruncated && layout.lines.count == 2)
        let line = layout[0]
        let run = try? #require(line.first)
        #expect(run != nil && line.first?.first?.run.text == "hello world")
        #expect(layout == Text.Layout(text: "hello world", width: 80, height: 30))
        #expect(layout[...].count == 2)
        let index = Text.Layout.CharacterIndex(value: 2)
        #expect(index.advanced(by: 3).distance(to: index) == -3 && index < index.advanced(by: 1))
        var bounds = Text.Layout.TypographicBounds()
        bounds.origin = CGPoint(x: 2, y: 10)
        bounds.ascent = 8
        bounds.descent = 2
        bounds.width = 30
        #expect(bounds.rect == CGRect(x: 2, y: 2, width: 30, height: 10))
        #expect(Text.Layout.DrawingOptions.disablesSubpixelQuantization.rawValue == 1)
        #expect(Text.LayoutKey.defaultValue.isEmpty)
        struct Fade: Transition {
            func body(content: Content, phase: TransitionPhase) -> some View { EmptyView() }
        }
        let fade = Fade()
        _ = fade.body(content: PlaceholderContentView<Fade>(), phase: .identity)
    }

    @Test func textFieldsTakeValuesLabelsAndReportEditing() throws {
        let view = try Driven(FormattedField(), size: CGSize(width: 320, height: 240))
        #expect(view.texts.contains("count 3 edits 0 commits 0"))
        #expect(view.texts.contains("style solid"))
        #expect(view.texts.contains("Person"))
        view.click(try view.element("Count"))
        view.type("5")
        #expect(view.texts.contains("count 35 edits 0 commits 0"))
        view.click(try view.element("Edits"))
        view.type("x")
        view.press(VirtualKey.enter)
        #expect(view.texts.contains("count 35 edits 2 commits 1"))
        #expect(Font.TextStyle.body == .body && Font.TextStyle.allCases.count == 11)
        #expect(Text.LineStyle(pattern: .dash, color: .red) != .single)
        #expect(Text.LineStyle.Pattern.dashDot != .dashDotDot)
        var attributed = AttributedString("Hi")
        attributed[AttributeScopes.SwiftUIAttributes.TrackingAttribute.self] = 2
        #expect(attributed[AttributeScopes.SwiftUIAttributes.TrackingAttribute.self] == 2)
        #expect(AttributeScopes.SwiftUIAttributes.FontAttribute.name == "SwiftUI.Font")
        _ = AttributedString.AdaptiveImageGlyph(contentIdentifier: "glyph")
        _ = Text("Hi").customAttribute(Weight(value: 2))
    }

}
