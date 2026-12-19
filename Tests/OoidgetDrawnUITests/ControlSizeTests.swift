import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// The controls are as large as the Mac's at each control size, and lie in a form's rows as there (tango
/// tasks/linux/oracle, the `h4_*` and `h5_form_row_*` cases). Words are measured, not counted on: the face is another.
@MainActor @Suite struct ControlSizeTests {
    private static let sizes: [ControlSize] = [.mini, .small, .regular, .large, .extraLarge]

    private func ideal<V: View>(_ view: V) throws -> CGSize { try Driven(view.fixedSize()).host.idealSize() }
    /// Words in the face a control of this size sets them in.
    private func words(_ text: String, _ size: ControlSize) throws -> CGSize {
        let font: Font = size == .mini ? .system(size: 9) : size == .small ? .subheadline : .body
        return try ideal(Text(text).font(font))
    }
    private func expect(_ size: CGSize, _ width: Double, _ height: Double, _ what: String) {
        #expect(
            abs(size.width - width) < 0.01 && abs(size.height - height) < 0.01, "\(what): \(size) \(width) \(height)")
    }

    @Test(arguments: 0..<5) func aCheckboxIsItsBoxAndItsWords(_ index: Int) throws {
        let size = Self.sizes[index]
        let box = [12.0, 14, 16, 18, 18][index]
        let gap = [1.0, 4, 5, 5, 5][index]
        let shown = try ideal(Toggle("Wi-Fi", isOn: .constant(true)).toggleStyle(.checkbox).controlSize(size))
        expect(shown, Double(try words("Wi-Fi", size).width) + box + gap, box, "\(size)")
    }

    @Test(arguments: 0..<5) func aButtonAndAToggleLikeOneAreAlike(_ index: Int) throws {
        let size = Self.sizes[index]
        let text = try words("Wi-Fi", size)
        let width = Double(text.width) + 2 * [8.0, 10, 12, 14, 18][index]
        let height = [13.0, 20, 24, 28, 36][index]
        expect(try ideal(Button("Wi-Fi") {}.controlSize(size)), width, height, "button \(size)")
        for on in [true, false] {
            let toggle = Toggle("Wi-Fi", isOn: .constant(on)).toggleStyle(.button).controlSize(size)
            expect(try ideal(toggle), width, height, "toggle \(size) \(on)")
        }
    }

    @Test(arguments: 0..<5) func aMenuAndAPopUpPickerAreAsLarge(_ index: Int) throws {
        let size = Self.sizes[index]
        let added = [31.5, 39.5, 47.5, 55.5, 69.5][index]
        let height = [16.0, 20, 24, 28, 36][index]
        let menu = Menu("Options") { Button("A") {} }
        let text = try words("Options", size)
        expect(try ideal(menu.controlSize(size)), Double(text.width) + added, height, "menu \(size)")
        expect(
            try ideal(menu.menuStyle(.borderlessButton).controlSize(size)), Double(text.width) + 19.5,
            Double(text.height), "bare \(size)")
        // (a picker's title is as large at every size)
        let picker = Picker("Kind", selection: .constant(1)) { Text("One").tag(1) }
        let title = try words("Kind", .regular)
        let value = try words("One", size)
        expect(
            try ideal(picker.controlSize(size)), Double(title.width + value.width) + 8 + added, height, "picker \(size)"
        )
    }

    @Test func aPlainButtonMenuIsItsWordsAlone() throws {
        let text = try words("Options", .regular)
        let menu = Menu("Options") { Button("A") {} }.menuStyle(.button).buttonStyle(.plain)
        expect(try ideal(menu), Double(text.width), Double(text.height), "plain")
    }

    @Test(arguments: 0..<5) func aSegmentIsItsHeightWiderThanItsWords(_ index: Int) throws {
        let size = Self.sizes[index]
        let height = [16.0, 20, 24, 28, 36][index]
        let picker = Picker("", selection: .constant(1)) { Text("Two").tag(1) }
            .labelsHidden().pickerStyle(.segmented)
        expect(
            try ideal(picker.controlSize(size)), Double(try words("Two", size).width) + height, height, "\(size)")
    }

    @Test(arguments: 0..<5) func aSliderAndAStepperAreAsTall(_ index: Int) throws {
        let size = Self.sizes[index]
        let slider = try ideal(Slider(value: .constant(0.4)).controlSize(size))
        #expect(Double(slider.height) == [12.0, 14, 16, 20, 20][index])
        let stepped = Slider(value: .constant(3), in: 0...10, step: 1)
        #expect(Double(try ideal(stepped.controlSize(size)).height) == [18.0, 18, 16, 20, 20][index])
        let stepper = try ideal(Stepper("Count", value: .constant(1), in: 0...5).controlSize(size))
        let label = try words("Count", .regular)
        let width = [13.0, 17, 20, 23, 30][index]
        let height = [16.0, 20, 24, 28, 36][index]
        expect(stepper, Double(label.width) + 8 + width, height, "stepper \(size)")
    }

    private struct Level: View {
        @State private var level = 0.0
        var body: some View {
            VStack(spacing: 0) {
                Slider(value: $level).labelsHidden()
                Text("at \(Int((level * 100).rounded()))")
            }
        }
    }
    @Test func aSliderGoesWhereItIsPressed() throws {
        let view = try Driven(Level(), size: CGSize(width: 220, height: 32))
        // (its knob is 20 wide, so its middle goes from 10 to 210)
        #expect(view.texts == ["at 0"])
        for (x, shown) in [(110.0, "at 50"), (10, "at 0"), (210, "at 100"), (60, "at 25")] {
            view.host.handle(.down(x: x, y: 8, w: 0, h: 0, modifiers: .init()))
            view.host.handle(.up(x: x, y: 8, w: 0, h: 0, modifiers: .init()))
            _ = view.host.render()
            #expect(view.texts.contains(shown), "\(x): \(view.texts)")
        }
    }

    private struct Radio: View {
        @State private var pick = 1
        var body: some View {
            VStack(spacing: 0) {
                Picker("Kind", selection: $pick) {
                    Text("One").tag(1)
                    Text("Two").tag(2)
                    Text("Three").tag(3).selectionDisabled()
                }
                .pickerStyle(.radioGroup)
                Text("picked \(pick)")
            }
        }
    }
    @Test func aRadioGroupShowsItsOptionsAndTakesTheOnePressed() throws {
        let view = try Driven(Radio(), size: CGSize(width: 300, height: 200))
        let options = view.frame.elements.filter { $0.role == "radio" }
        #expect(options.map(\.label) == ["One", "Two", "Three"] && options.map(\.selected) == [true, false, false])
        #expect(options.map(\.enabled) == [true, true, false])
        guard options.count == 3 else { return }
        #expect(options[1].frame.minY - options[0].frame.minY == 22.5 && options[0].frame.minX == options[1].frame.minX)
        // (the title stands beside the first)
        let title = try #require(view.frame.lines.first { $0.words == "Kind" }).frame
        #expect(abs(title.midY - options[0].frame.midY) < 1)
        view.click(options[1])
        #expect(view.texts.contains("picked 2"))
        view.click(options[2])
        #expect(view.texts.contains("picked 2"))
    }

    @Test func labeledContentHugsWhatItHoldsButInAForm() throws {
        let name = try words("Name", .regular)
        let value = try words("Ada", .regular)
        expect(try ideal(LabeledContent("Name", value: "Ada")), Double(name.width + value.width) + 8, 16, "alone")
        let view = try Driven(LabeledContent("Name", value: "Ada"), size: CGSize(width: 300, height: 40))
        let lines = view.frame.lines
        #expect(abs(lines[0].frame.minX + lines[1].frame.maxX - 300) < 1.5 && lines[0].frame.minX > 50)
        let inForm = try row(LabeledContent("Name", value: "Ada")).view
        #expect(try title(inForm, "Name").minX == 30 && abs(title(inForm, "Ada").maxX - 270) < 1)
    }

    @Test func aGroupBoxIsItsContentAndFiveRoundIt() throws {
        let text = try words("Content", .regular)
        expect(try ideal(GroupBox { Text("Content") }), Double(text.width) + 10, 26, "bare")
        #expect(try ideal(GroupBox("Title") { Text("Content") }).height == 43)
    }

    @Test func aColorPickerAndFieldsAreAsLarge() throws {
        let picker = ColorPicker("Color", selection: .constant(.blue))
        expect(try ideal(picker), Double(try words("Color", .regular).width) + 56, 24, "color")
        expect(try ideal(picker.labelsHidden()), 48, 24, "hidden")
        let field = TextField("Name", text: .constant("Ada"))
        for (size, height) in zip(Self.sizes, [19.0, 21, 24, 24, 24]) {
            #expect(Double(try ideal(field.controlSize(size)).height) == height)
        }
    }

    // MARK: In a form

    private struct Rows<Row: View>: View {
        let row: Row
        var body: some View {
            Form {
                row
                Text("Next")
            }
            .formStyle(.grouped)
        }
    }
    /// The form with this row over another, and how tall the row's content counts: what "Next" is moved down by.
    private func row<V: View>(_ row: V) throws -> (view: Driven<Rows<V>>, height: Double) {
        let view = try Driven(Rows(row: row), size: CGSize(width: 300, height: 200))
        let next = try #require(view.frame.lines.first { $0.words == "Next" }).frame
        return (view, Double(next.minY) - 51)
    }
    private func title(_ view: Driven<some View>, _ words: String) throws -> CGRect {
        try #require(view.frame.lines.first { $0.words == words }).frame
    }

    @Test func aRowsControlIsAtItsEndAndStandsOutOfItsTop() throws {
        let one = Picker("Kind", selection: .constant(1)) {
            Text("One").tag(1)
            Text("Two").tag(2)
        }
        for (size, control, height) in [(ControlSize.regular, 24.0, 17.0), (.small, 20, 16)] {
            let picker = try row(one.controlSize(size))
            let popup = try picker.view.element("One", role: "popup").frame
            #expect(picker.height == height && Double(popup.height) == control && popup.maxX == 270)
            #expect(try title(picker.view, "Kind").minX == 30 && popup.minY < 30)
        }
        let menu = try row(LabeledContent("Kind") { Menu("Options") { Button("A") {} } })
        #expect(menu.height == 17)
        #expect(try menu.view.element("Options", role: "popup").frame.maxX == 270)
        for (size, height) in [(ControlSize.regular, 20.0), (.small, 19)] {
            let segments = try row(one.pickerStyle(.segmented).controlSize(size))
            #expect(segments.height == height)
            #expect(try segments.view.element("Kind", role: "segmented").frame.maxX == 270)
            let stepper = try row(Stepper("Count", value: .constant(2), in: 0...5).controlSize(size))
            #expect(stepper.height == height)
            #expect(stepper.view.frame.elements.filter { $0.role == "button" }.allSatisfy { $0.frame.maxX == 270 })
        }
        // (a stepper within a row stands before its words)
        let count = try row(LabeledContent("Count") { Stepper("2", value: .constant(2), in: 0...5) })
        let up = try #require(count.view.frame.elements.first { $0.role == "button" }).frame
        let gap = Double(try title(count.view, "2").minX - up.maxX)
        // (the words are in a box of half points)
        #expect(abs(gap - 5) < 0.5 && abs(count.height - 20) < 0.01, "\(gap) \(count.height)")
        // (beside something else the pop-up counts to its bottom)
        #expect(
            try row(
                LabeledContent("Kind") {
                    HStack {
                        one.labelsHidden()
                        Text("Two")
                    }
                }
            ).height == 20)
    }

    @Test func aRowsOptionsLieSideBySide() throws {
        for style in [true, false] {
            let picker = Picker("Kind", selection: .constant(1)) {
                Text("One").tag(1)
                Text("Two").tag(2)
            }
            let shown =
                style
                ? try row(AnyView(picker.pickerStyle(.radioGroup))) : try row(AnyView(picker.pickerStyle(.inline)))
            let options = shown.view.frame.elements.filter { $0.role == "radio" }
            #expect(shown.height == 16.5 && options.count == 2)
            guard options.count == 2 else { continue }
            #expect(options[1].frame.maxX == 270 && options[1].frame.minX - options[0].frame.maxX == 16)
        }
    }

    @Test func aRowsColorWellAndSliderAreAtItsEnd() throws {
        let color = try row(ColorPicker("Color", selection: .constant(.blue)))
        #expect(color.height == 24)
        #expect(try #require(color.view.frame.elements.first { $0.role == "button" }).frame.maxX == 270)
        let slider = try row(Slider(value: .constant(0.4)) { Text("Size") })
        #expect(slider.height == 16)
        // (55 of a hundred of the row's 240, all of it the track)
        let fills = Drawn.read(slider.view.frame.bytes).fills.map(\.0)
        #expect(fills.contains { abs($0.minX - 138) < 0.01 && abs($0.width - 132) < 0.01 && $0.height == 6 })
    }

    @Test func whatDoesNotFitBesideItsTitleGoesUnderIt() throws {
        let long = "A value with far more words than a row has room for"
        let menu = try row(LabeledContent("Kind") { Menu(long) { Button("A") {} } })
        let popup = try #require(menu.view.frame.elements.first { $0.role == "popup" }).frame
        #expect(popup.minX == 30 && popup.maxX == 270 && popup.minY == 54 && menu.height == 48)
        let picker = Picker("Kind", selection: .constant(1)) {
            Text("First option").tag(1)
            Text("Second option").tag(2)
            Text("Third option").tag(3)
        }
        let radio = try row(picker.pickerStyle(.radioGroup))
        let options = radio.view.frame.elements.filter { $0.role == "radio" }
        #expect(options.map(\.frame.minX) == [30, 30, 30] && radio.height == 85.5)
    }

    @Test func aRowCountsAllOfWhatIsTallerThanItsControl() throws {
        let menu = Menu("Options") { Button("A") {} }
        let beside = try row(
            LabeledContent("Kind") {
                HStack {
                    Color.red.frame(width: 60, height: 60)
                    menu
                }
            })
        #expect(beside.height == 60)
        let under = try row(
            LabeledContent("Kind") {
                VStack {
                    Color.red.frame(width: 60, height: 60)
                    menu
                }
            })
        #expect(under.height == 92)
        #expect(try under.view.element("Options", role: "popup").frame.minY == 98)
    }

    @Test func aControlWithAnEmptyTitleIsTheControlAlone() throws {
        let stepper = Stepper(value: .constant(2), in: 0...5) { EmptyView() }
        expect(try ideal(stepper), 20, 24, "alone")
        #expect(try row(stepper).height == 24)
    }

    @Test func aControlWithinATitleKeepsTheFaceOfItsSize() throws {
        let content = LabeledContent {
            Text("One")
        } label: {
            HStack {
                Button("Plain") {}.buttonStyle(.plain)
                Button("Reset") {}
            }
        }
        let view = try Driven(content.controlSize(.small))
        #expect(try view.element("Reset", role: "button").frame.height == 20)
        #expect(try view.element("Plain", role: "button").frame.height == 16)
        // (and a size within another is its own)
        expect(
            try ideal(Button("Wi-Fi") {}.controlSize(.regular).controlSize(.small)),
            Double(try words("Wi-Fi", .regular).width) + 24, 24, "nested")
    }

    @Test func aSliderHasAMarkForEachStepAndIsDrawnWhereItIsWhenNarrow() throws {
        let stepped = try Driven(
            Slider(value: .constant(0), in: 0...0.7, step: 0.1), size: CGSize(width: 220, height: 40))
        let marks = Drawn.read(stepped.frame.bytes).fills.filter { $0.0.width == 1 && $0.0.height == 1 }
        #expect(marks.count == 8)
        let narrow = try Driven(Slider(value: .constant(0.5)).frame(width: 16), size: CGSize(width: 220, height: 40))
        let fills = Drawn.read(narrow.frame.bytes).fills.map(\.0)
        #expect(!fills.isEmpty && fills.allSatisfy { $0.minX >= 0 && $0.maxX <= 220 }, "\(fills)")
    }

    @Test func aRowsControlStandsOutByItselfAlone() throws {
        let menu = Menu("Options") { Button("A") {} }
        // (over something taller, and beside words whose line is lower)
        let over = try row(
            LabeledContent("Kind") {
                VStack {
                    menu
                    Color.red.frame(width: 60, height: 60)
                }
            })
        #expect(over.height == 88)
        #expect(try over.view.element("Options", role: "popup").frame.minY == 26)
        let beside = try row(
            LabeledContent("Kind") {
                HStack {
                    Text("Two").font(.system(size: 15))
                    menu
                }
            })
        #expect(beside.height == 20)
        // (words before it are level with the title)
        let words = try row(
            LabeledContent("Kind") {
                VStack(spacing: 8) {
                    Text("Two")
                    menu
                }
            })
        #expect(words.height == 48)
        #expect(try title(words.view, "Two").minY == title(words.view, "Kind").minY)
        // (a long title is broken, and the menu stays beside it)
        let long = try row(LabeledContent("A title that takes most of the row") { menu })
        #expect(long.height == 32)
        #expect(try long.view.element("Options", role: "popup").frame.minY == 26)
        let untitled = Picker(selection: .constant(1)) {
            Text("One").tag(1)
        } label: {
            EmptyView()
        }
        #expect(try row(untitled).height == 21)
        let empty = Picker(selection: .constant(1)) {
            Text("One").tag(1)
        } label: {
            Text("")
        }
        #expect(try row(empty).height == 17)
        let radio = Picker("A title that takes most of it", selection: .constant(1)) {
            Text("One").tag(1)
            Text("Two").tag(2)
        }
        let two = try row(radio.pickerStyle(.radioGroup)).height
        #expect(abs(two - 32) <= 0.5, "\(two)")
    }

    @Test func aMenuWithLessRoomCutsItsWords() throws {
        let menu = Menu("Many options") { Button("A") {} }
        let view = try Driven(menu.frame(width: 80), size: CGSize(width: 220, height: 60))
        #expect(try view.element("Many options", role: "popup").frame.width == 80)
        let drawn = view.frame.lines.map(\.words)
        #expect(drawn.count == 1 && drawn.first?.hasSuffix("…") == true, "\(drawn)")
    }

    private struct Changing: View {
        @State private var pick = 1
        @State private var all = false
        var body: some View {
            Form {
                Button("Go") {
                    withAnimation(.linear(duration: 1)) {
                        pick = 2
                        all = true
                    }
                }
                Picker("Kind", selection: $pick) {
                    Text("One").tag(1)
                    Text("A longer value").tag(2)
                }
                Picker("Way", selection: .constant(1)) {
                    Text("Up").tag(1)
                    Text("On").tag(2)
                    if all { Text("In").tag(3) }
                }
                .pickerStyle(.radioGroup)
            }
            .formStyle(.grouped)
        }
    }
    @Test func aControlOnItsWayIsLaidOutForWhereItGoes() throws {
        let view = try Driven(Changing(), size: CGSize(width: 320, height: 240))
        var now = 100.0
        view.host.clock = { now }
        _ = view.frame
        view.click(try view.element("Go", role: "button"))
        now = 100.1
        let drawn = view.frame.lines.map(\.words)
        #expect(drawn.contains("A longer value"), "\(drawn)")
        let options = view.frame.elements.filter { $0.role == "radio" }
        #expect(options.count == 3 && options.allSatisfy { $0.frame.minY == options[0].frame.minY })
        let onItsWay = try view.element("A longer value", role: "popup").frame.width
        now = 102
        #expect(try view.element("A longer value", role: "popup").frame.width > onItsWay + 1)
    }
}
