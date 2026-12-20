import Foundation
import Observation
import OoidgetAppKit
import OoidgetCoreGraphics
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

@Observable private final class Switched {
    var isOn = false
}

/// Text as wide and as tall as macOS 27 sets it. The numbers are the Mac's, of lines its table was not made from (tango's
/// tasks/mac/text-widths/measure.swift).
@MainActor @Suite struct TextFitTests {
    @Test func reusedLinesFollowTheCurrentStyle() throws {
        let measure = HostTextMeasure(try Driven<EmptyView>.application())
        var style = EnvironmentValues()
        style.lineLimit = 1
        func lines() -> [String] {
            TextNode(spans: [Span(text: "first middle last")], environment: style)
                .lines(60, measure).map { $0.map(\.text).joined() }
        }
        let tail = lines()
        #expect(lines() == tail && tail.first?.hasSuffix("…") == true)
        style.truncationMode = .head
        #expect(lines().first?.hasPrefix("…") == true)
        style.lineLimit = nil
        let wrapped = lines()
        #expect(wrapped.count > 1)
        style.tracking = 12
        #expect(lines().count > wrapped.count)
    }

    @Test func aLineIsAsWideAsOnTheMac() throws {
        let lines: [(String, Double, Int, Double)] = [
            ("Handgloves 0123", 13, 400, 104.781),
            ("Create a new prototype", 13, 700, 151.312),
            ("AVATAR Type Water", 22, 400, 188.321),
            ("Settings…", 11, 500, 54.262),
            ("Wi-Fi & Bluetooth", 26, 700, 213.133),
            ("To: Yvonne, Ky", 17, 600, 116.200),
            ("SHOWCASE", 10, 600, 59.408),
            ("“Quoted” text’s", 12, 400, 86.631),
            ("Welcome to Tango", 34, 700, 289.207),
            ("Version 1.2.10 (417)", 15, 300, 129.970),
            ("fifty-five offices flew", 13, 900, 146.199),
            ("Two", 13, 400, 24.680),
            ("Button", 13, 400, 40.289),
        ]
        for (words, size, weight, expected) in lines {
            let width = try #require(SubstituteFit.width(words, Font(size: size, weight: weight)) { _ in nil })
            #expect(abs(width - expected) <= 0.25, "\(words) at \(size), \(weight): \(width), the Mac's \(expected)")
        }
    }

    @Test func digitsOfOneWidthAreAsWideAsAZero() throws {
        let font = Font(size: 13).monospacedDigit()
        let zero = try #require(SubstituteFit.width("0", font) { _ in nil })
        #expect(abs(zero - 8.1123) < 0.01)
        #expect(abs(try #require(SubstituteFit.width("1147", font) { _ in nil }) - 4 * zero) < 1e-9)
        #expect(try #require(SubstituteFit.width("1147", Font(size: 13)) { _ in nil }) < 4 * zero - 2)
        let drawn = try Driven(Text("11:17").monospacedDigit()).frame.lines[0].frame.width
        #expect(try Double(drawn) > Double(Driven(Text("11:17")).frame.lines[0].frame.width) + 4)
    }

    @Test func whatWasNotMeasuredIsAskedOfTheHost() throws {
        #expect(SubstituteFit.width("日本", Font(size: 13)) { _ in nil } == nil)
        #expect(SubstituteFit.width("a", Font(size: 13, mono: true)) { _ in nil } == nil)
        #expect(SubstituteFit.width("", Font(size: 13)) { _ in nil } == 0)
        // (a stretch by itself, so a line of both is as wide as its parts, and as it is laid out)
        let mixed = _SystemFace.width("a日本b", size: 13, weight: 400) { Double($0.count) * 20 }
        let plain = SubstituteFit.width("ab", Font(size: 13)) { _ in nil }
        #expect(abs((mixed ?? 0) - (plain ?? 0) - 40) < 0.2)
        let accented = _SystemFace.width("cafe\u{301}\u{A0}é", size: 13, weight: 400) { _ in nil }
        #expect(accented != nil && accented == _SystemFace.width("café é", size: 13, weight: 400) { _ in nil })
        // (Greek and Cyrillic are as much narrower than the substitute as Latin is)
        let cyrillic = _SystemFace.width("Настройки", size: 26, weight: 400) { Double($0.count) * 20 }
        let latin = _SystemFace.width("Handgloves", size: 26, weight: 400) { _ in nil }
        #expect(abs((cyrillic ?? 0) - 0.9 * (latin ?? 0)) < 0.01)
        let apart = _SystemFace.width("Настрои\u{306}ки", size: 26, weight: 400) { Double($0.count) * 20 }
        #expect(apart == cyrillic)
        let frame = try Driven(Text("Updated 11:15\u{202F}PM 😀 today")).frame
        let drawn = try #require(Drawn.fits(frame.bytes).first)
        #expect(frame.lines.count == 1 && abs(Double(drawn.width) - Double(frame.lines[0].frame.width)) < 0.001)
        let laid = try #require(frame.boxes.first { $0.role == "text" }).frame.width
        #expect(abs(Double(drawn.width) - Double(laid)) <= 0.51, "\(drawn) in \(laid)")
    }

    @Test func aLineIsAsTallAsOnTheMac() {
        let lines: [(Double, Double, Double)] = [
            (7, 9, 7),
            (9, 11, 9),
            (9.5, 12, 9),
            (10, 13, 10),
            (11, 14, 11),
            (12, 15, 12),
            (13, 16, 13),
            (14, 17, 14),
            (14.5, 18, 14),
            (15, 19, 15),
            (16, 19, 15),
            (17, 20, 16),
            (18, 21, 17),
            (19, 23, 18),
            (20, 24, 19),
            (21, 25, 20),
            (22, 26, 21),
            (24, 28, 23),
            (26, 30, 25),
            (28, 33, 27),
            (30, 35, 29),
            (34, 40, 33),
            (40, 47, 39),
            (64, 76, 62),
        ]
        for (size, height, baseline) in lines {
            let line = Font(size: size).line
            #expect(line.height == height && line.baseline == baseline, "\(size): \(line)")
        }
    }

    @Test func appKitsStringsAndTextLayersAreAsWideAsTheMacs() {
        let font = NSFont.systemFont(ofSize: 13)
        let words = "Handgloves 0123"
        let width = SubstituteFit.width(words, Font(size: 13)) { _ in nil } ?? 0
        #expect(abs(Double(words.size(withAttributes: [.font: font]).width) - width) < 1e-9)
        let digits = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        #expect("11".size(withAttributes: [.font: digits]).width > "11".size(withAttributes: [.font: font]).width + 3)
    }

    @Test func aTextLayerIsDrawnAsWideAsItIsMeasured() {
        let layer = CATextLayer()
        layer.string = "11:17"
        layer.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        layer.fontSize = 13
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 20)
        let context = CGContext()
        layer.render(in: context)
        context.finish()
        let fit = Drawn.fits(context.painter.bytes).first
        #expect(
            fit?.isTabular == true && abs(Double(fit?.width ?? 0) - (4 * 8.1123 + 3.7832)) < 0.01,
            "\(String(describing: fit))")
    }

    @Test func aCaretStandsWhereItsLetterIsDrawn() throws {
        struct Faces: TextMeasuring {
            func width(_ text: String, font: Font) -> Double { Double(text.count) * 12 }
            func natural(_ text: String, font: Font) -> Double { Double(text.count) * 10 }
        }
        // (five letters of 10 on a line of 60: the four gaps take 2.5 each)
        let offsets = (0...5).map { Faces().offset(after: $0, in: "abcde", font: .body) }
        #expect(offsets == [0, 12.5, 25, 37.5, 50, 60])
        /// A one half as wide as a zero, where digits are not of one width.
        struct Digits: TextMeasuring {
            func width(_ text: String, font: Font) -> Double { Double(text.count) * 10 }
            func natural(_ text: String, font: Font) -> Double { text.reduce(0) { $0 + ($1 == "1" ? 5 : 10) } }
        }
        #expect(Digits().offset(after: 2, in: "1100", font: Font(size: 13, tabular: true)) == 20)
    }

    @Test func aFieldsCaretStandsWhereItsLetterIsDrawn() throws {
        let value = "11111111110000000000"
        let view = try Driven(TextField("Number", text: .constant(value)))
        view.click(try view.element("Number", role: "textfield"))
        view.press(VirtualKey.left, ctrl: true)
        for _ in 0..<10 { view.press(VirtualKey.right) }
        let list = Drawn.read(view.frame.bytes)
        let words = try #require(
            list.compactMap { if case .text(let x, _, _, _, _, value) = $0 { Double(x) } else { nil } }.first)
        let caret = try #require(
            list.compactMap {
                if case .fill(let shape, _) = $0, abs(shape.box.width - 1) < 0.01 {
                    Double(shape.box.minX)
                } else {
                    nil
                }
            }.last)
        let measure = HostTextMeasure(try Driven<EmptyView>.application())
        #expect(abs(caret - words - measure.offset(after: 10, in: value, font: .body)) < 0.01)
        // (which is not where ten ones by themselves would end)
        #expect(abs(caret - words - measure.width(String(value.prefix(10)), font: .body)) > 1)
    }

    @Test func wordsScaledToFitAreDrawnAsTheyWereMeasured() throws {
        let measure = HostTextMeasure(try Driven<EmptyView>.application())
        var environment = EnvironmentValues()
        environment.lineLimit = 1
        environment.minimumScaleFactor = 0.3
        for width in stride(from: 20.0, through: 48, by: 1) {
            let asked = TextNode(spans: [Span(text: "Settings")], environment: environment).lines(width, measure)
            let drawn = try Driven(
                Text("Settings").lineLimit(1).minimumScaleFactor(0.3).frame(width: width, height: 30)
            ).frame
            #expect(drawn.lines.map(\.size) == [asked[0][0].font.size], "in \(width)")
        }
    }

    @Test func aTextsOwnColourMovesToTheNext() throws {
        struct Says: View {
            let model: Switched
            var body: some View {
                VStack {
                    Text("is **on**").foregroundColor(model.isOn ? .white : .black)
                    // (beside words of a colour of their own, the others move by themselves)
                    (Text("so ") + Text("is").foregroundColor(.black)).foregroundStyle(model.isOn ? .white : .black)
                }
            }
        }
        let model = Switched()
        let view = try Driven(Says(model: model))
        var now = 100.0
        view.host.clock = { now }
        func colours() -> [UInt32] {
            Drawn.read(view.frame.bytes).compactMap {
                if case .text(_, _, _, let colour, _, _) = $0 { colour >> 24 } else { nil }
            }
        }
        #expect(colours() == [0, 0, 0, 0])
        withAnimation(.linear(duration: 1)) { model.isOn = true }
        _ = colours()
        now = 100.5
        #expect(colours().map { (60...200).contains($0) } == [true, true, true, false], "\(colours())")
    }

    @Test func lettersPulledBackOverOneAnotherAreInTheirShadowsReach() throws {
        let view = Text("MMMMMMMMMMiiiiiiiiii").tracking(-8).shadow(color: .black, radius: 2)
        let list = Drawn.read(try Driven(view).frame.bytes)
        let area = try #require(
            list.compactMap { if case .pushShadow(let area, _, _, _, _) = $0 { area } else { nil } }.first)
        let x = try #require(list.compactMap { if case .text(let x, _, _, _, _, _) = $0 { x } else { nil } }.first)
        // (an M is over 11 wide: the last of ten set 8 closer ends over 40 from the start of a line of no width)
        #expect(area.maxX - CGFloat(x) > 40)
    }

    @Test func aViewSaysHowTextWithAFontOfItsOwnIsSet() throws {
        func weights(_ view: some View) throws -> [Int] { try Driven(view).frame.lines.map(\.weight) }
        #expect(try weights(VStack { Text("a").font(.title) }.bold()) == [700])
        #expect(try weights(VStack { Text("a").font(.title.bold()) }.fontWeight(.light)) == [300])
        // (a weight counts over bold, whichever is said first)
        #expect(try weights(Text("a").bold().fontWeight(.light)) == [300])
        #expect(try weights(Text("a").fontWeight(.light).bold()) == [300])
        // (a font said on the way in is as bold; and bold, or a weight, can be taken off)
        let black = Color.black
        #expect(try weights(VStack { Text("a").foregroundStyle(black).font(.title) }.bold()) == [700])
        #expect(try weights(VStack { Text("a").foregroundStyle(black).bold(false) }.bold()) == [400])
        #expect(try weights(VStack { Text("a").foregroundStyle(black).fontWeight(nil) }.fontWeight(.bold)) == [400])
        #expect(try weights(VStack { Text("a").fontWeight(nil) }.fontWeight(.bold)) == [400])
        #expect(try weights(VStack { Text("a").bold() }.fontWeight(.light)) == [300])
        let small = try Driven(VStack { Text("a").controlSize(.small) }.bold()).frame.lines
        #expect(small.map(\.weight) == [700] && small.map(\.size) == [11])
        let digits = try Driven(VStack { Text("11").font(.title) }.monospacedDigit()).frame
        #expect(Drawn.fits(digits.bytes).map(\.isTabular) == [true])
    }

    @Test func aTitlesNextLineIsFurtherDownThanItIsTall() throws {
        for (font, one, three) in [
            (Font.title2, 20.5, 64.5), (.title3, 19, 59), (.largeTitle, 31, 95), (.title, 26, 78),
        ] {
            func height(_ words: String) throws -> Double {
                try Double(
                    Driven(Text(words).font(font).fixedSize()).frame.boxes.first { $0.role == "text" }?.frame.height
                        ?? 0)
            }
            #expect(try height("a") == one && height("a\nb\nc") == three)
        }
    }

    @Test func textsAddedKeepWhatEachSays() throws {
        let frame = try Driven(
            (Text("Small ") + Text("and large").font(.title).bold() + Text(" up").baselineOffset(6)).fixedSize()
        ).frame
        #expect(frame.lines.map(\.words) == ["Small ", "and large", " up"])
        #expect(frame.lines.map(\.size) == [13, 22, 13] && frame.lines.map(\.weight) == [400, 700, 400])
        let baselines = Drawn.read(frame.bytes).texts.map(\.baseline)
        #expect(baselines[0] == baselines[1] && baselines[2] == baselines[0] - 6)
    }

    @Test func wordsInTheSourceAreMarkdownAndWhatIsInsertedIsNot() {
        let marked = "**a** b"
        let spans = Text("\(marked) and **c**, *d* `e`").spans
        #expect(spans.map(\.text) == ["**a** b and ", "c", ", ", "d", " ", "e"])
        #expect(spans[1].bold && spans[3].italic && spans[5].code && !spans[0].bold)
        #expect(Text("**Bold** it").spans.map(\.text) == ["Bold", " it"])
        #expect(Text(marked).spans.map(\.text) == [marked])
        #expect(Text("[page](https://example.com/\("a_b"))").spans[0].link?.absoluteString == "https://example.com/a_b")
        #expect(Text("\(UInt64(5)) \(Int8(-7)) \(UInt64.max > 5 ? 1 : 0)").string == "5 -7 1")
        #expect(Text("\(UInt64(12345))").string == 12345.formatted())
        #expect(Text("IMG_2026_12_19.png").string == "IMG_2026_12_19.png")
        #expect(Text("MAX__RETRY__COUNT").string == "MAX__RETRY__COUNT")
        #expect(Text("_snake_case_").string == "snake_case" && Text("_snake_case_").spans[0].italic)
        let addresses = Text("at www.a.com, or (http://a.com/b_c_d).").spans
        #expect(addresses.map(\.text) == ["at ", "www.a.com", ", or (", "http://a.com/b_c_d", ")."])
        #expect(
            addresses.map { $0.link?.absoluteString } == [nil, "http://www.a.com", nil, "http://a.com/b_c_d", nil])
        let server = "a.com"
        let status = Text("https://\(server)/status").spans
        #expect(status.map(\.text) == ["https://a.com/status"])
        #expect(status[0].link?.absoluteString == "https://a.com/status")
        #expect(Text("[it](https://\(server)/\(5))").spans[0].link?.absoluteString == "https://a.com/5")
        let struck = Text("a ~~b~~").spans
        #expect(struck.map(\.text) == ["a ", "b"] && struck[1].strikethrough != nil && struck[0].strikethrough == nil)
        #expect(Text("\(7) of \(0.5), \(2.25, specifier: "%.1f")").string == "7 of 0.500000, 2.2")
    }

    @Test func wordsShrinkToFitAndNoFurther() throws {
        func size(_ least: CGFloat, limit: Int? = 1) throws -> [Double] {
            try Driven(
                Text("The quick brown fox jumps over").lineLimit(limit).minimumScaleFactor(least),
                size: CGSize(width: 150, height: 60)
            ).frame.lines.map(\.size)
        }
        let fitted = try size(0.5)
        #expect(fitted.count == 1 && fitted[0] > 8 && fitted[0] < 11, "\(fitted)")
        #expect(try size(0.95) == [13 * 0.95])
        #expect(try size(0.5, limit: nil).allSatisfy { $0 == 13 })
        // (to a height too; not past breaks of its own)
        let held = try Driven(
            Text("The quick brown fox jumps over the lazy dog").minimumScaleFactor(0.5).frame(width: 100, height: 20)
        ).frame
        #expect(
            held.lines.allSatisfy { $0.size < 13 }
                && (held.lines.last?.frame.maxY ?? 0) <= (held.lines[0].frame.minY + 20.01))
        let broken = try Driven(Text("Alpha\nBeta").lineLimit(1).minimumScaleFactor(0.5)).frame
        #expect(broken.lines.map(\.size) == [13] && broken.lines.map(\.words) == ["Alpha…"])
        // (12 points take a line of 15, and 11.9 one of 16)
        let low = try Driven(Text("Alpha").minimumScaleFactor(0.85).frame(width: 100, height: 15)).frame
        #expect((low.lines.first?.size ?? 0) > 12)
    }

    @Test func italicWordsAreInTheItalicFace() throws {
        func families(_ text: some View) throws -> [String] {
            Drawn.read(try Driven(text).frame.bytes).compactMap {
                if case .text(_, _, _, _, let family, _) = $0 { family } else { nil }
            }
        }
        try #require(!AdapterFonts.italic.isEmpty, "Inter's italic is not installed")
        #expect(try families(Text("a *b*")) == ["", AdapterFonts.italic])
        #expect(try families(VStack { Text("a") }.italic()) == [AdapterFonts.italic])
    }

    @Test func aLinkIsInTheMacsLinkColourOrTheTint() throws {
        func colour(_ text: some View, dark: Bool = false) throws -> UInt32? {
            let view = try Driven(text)
            view.host.isDark = dark
            return Drawn.read(view.frame.bytes).compactMap {
                if case .text(_, _, _, let colour, _, _) = $0 { colour } else { nil }
            }.first
        }
        let link = Text("[page](https://example.com)")
        #expect(try colour(link) == 0x0068_DAFF)
        #expect(try colour(link, dark: true) == 0x419C_FFFF)
        #expect(try colour(link.tint(.red)) == colour(Text("page").foregroundColor(.red)))
    }

    @Test func linesAreDrawnUnderAndThroughWords() throws {
        func rules(_ text: some View) throws -> [CGRect] {
            Drawn.read(try Driven(text).frame.bytes).fills.map(\.0).filter { $0.height == 1 && $0.width > 20 }
        }
        let baseline = try #require(Drawn.read(try Driven(Text("Hand")).frame.bytes).texts.first).baseline
        let under = try rules(Text("Hand").underline())
        let through = try rules(VStack { Text("Hand") }.strikethrough())
        #expect(under.count == 1 && abs(Double(under[0].minY) - Double(baseline) - 1.5) <= 0.25, "\(under)")
        #expect(through.count == 1 && abs(Double(baseline) - Double(through[0].minY) - 4) <= 0.25, "\(through)")
        #expect(try rules(VStack { Text("Hand").underline(false) }.underline()).isEmpty)
    }

    /// Columns holding ink, in points, of words drawn at 4x on a line as wide as asked.
    private func ink(_ words: String, width: Double, tracking: Double = 0, tabular: Bool = false) throws -> (
        first: Double, last: Double
    ) {
        let application = try Driven<Text>.application()
        let drawn = DrawnWords(words: words, width: width, tracking: tracking, tabular: tabular)
        let scene = try SceneWindow(headless: application, view: drawn, size: CGSize(width: 220, height: 40))
        let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
        let file = folder.url.appendingPathComponent("line.png")
        try scene.window.writeSnapshot(to: file.path, scale: 4)
        let picture = try StoredPNG(contentsOf: file)
        let paper = picture.rgb(0, 0)
        let columns = (0..<picture.width).filter { x in (0..<picture.height).contains { picture.rgb(x, $0) != paper } }
        return (Double(try #require(columns.first)) / 4, Double(try #require(columns.last) + 1) / 4)
    }

    @Test func theHostSetsALineToTheWidthItIsGiven() throws {
        let (plain, wide) = (try ink("HHHHH", width: 60), try ink("HHHHH", width: 80))
        // (the first letter stays, the last one moves by all of it)
        #expect(abs(plain.first - wide.first) <= 0.25)
        #expect(abs(wide.last - plain.last - 20) <= 0.5, "\(plain) \(wide)")
        // (tracking after the last letter is in the width, not in the ink)
        let tracked = try ink("HHHHH", width: 80, tracking: 4)
        #expect(abs(wide.last - tracked.last - 4) <= 0.5, "\(tracked)")
        // (digits of one width: the first 1 stands in the middle of a zero's place)
        #expect(try ink("1111", width: 40, tabular: true).first > ink("1111", width: 40).first + 0.25)
    }
}

private struct DrawnWords: Primitive {
    let words: String
    let width: Double
    let tracking: Double
    let tabular: Bool
    func nodes(_ context: Context) -> [Node] {
        [
            DrawnNode(
                { _, _ in CGSize(width: 220, height: 40) },
                { rect, canvas in
                    var font = Font(size: 13)
                    font.tabular = tabular
                    canvas.painter.text(
                        words, x: Double(rect.minX) + 20, baseline: Double(rect.minY) + 25, font: font, italic: false,
                        width: width, spacing: tracking, _RGBA(0, 0, 0, 1))
                })
        ]
    }
}
