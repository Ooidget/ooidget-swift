import Foundation
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

/// Ten points a character.
private struct Typewriter: TextMeasuring {
    func width(_ text: String, font: Font) -> Double { Double(text.count) * 10 }
}

/// Ten points a character, counting what it is asked.
private final class Counting: TextMeasuring {
    var calls = 0
    var longest = 0
    func width(_ text: String, font: Font) -> Double {
        calls += 1
        longest = max(longest, text.count)
        return Double(text.count) * 10
    }
}

/// The eyebrow of Tango's Welcome carousel, set as `WelcomeCarousel.activeMetadata` sets it.
private struct Eyebrow: View {
    var tracking: CGFloat = 1.1

    var body: some View {
        Text("Showcase".uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(tracking)
            .foregroundStyle(.primary)
    }
}

private struct Inherited: View {
    var body: some View {
        VStack {
            Text("ab")
            Text("ab").tracking(5)
            Text("ab").kerning(3)
            VStack { Text("ab") }.tracking(0)
        }
        .kerning(2)
    }
}

@MainActor @Suite struct SpacingTests {
    private func node(_ words: Text, _ change: (inout EnvironmentValues) -> Void = { _ in }) -> TextNode {
        var environment = EnvironmentValues()
        change(&environment)
        return TextNode(spans: words.spans, environment: environment)
    }

    private func widest(_ node: TextNode, _ available: Double? = nil) -> Double {
        node.lines(available, Typewriter()).map { $0.last.map { $0.x + $0.width } ?? 0 }.max() ?? 0
    }

    @Test func trackingWidensEveryCharacterTheLastToo() {
        #expect(abs(widest(node(Text("SHOWCASE").tracking(1.1))) - 88.8) < 1e-9)
        #expect(abs(widest(node(Text("SHOWCASE")) { $0.tracking = 1.1 }) - 88.8) < 1e-9)
        // (measured in half points, up)
        #expect(
            node(Text("SHOWCASE").tracking(1.1)).measured(Proposal(width: nil, height: nil), Typewriter()).width == 89)
    }

    @Test func kerningWidensAndTrackingCountsOverIt() {
        #expect(widest(node(Text("abcd").kerning(2))) == 48)
        #expect(widest(node(Text("abcd").kerning(-1))) == 36)
        #expect(widest(node(Text("abcd").kerning(2).tracking(1))) == 44)
        #expect(widest(node(Text("abcd").kerning(2)) { $0.tracking = 1 }) == 44)
        #expect(widest(node(Text("").tracking(3))) == 0)
    }

    @Test func wrappingGoesByTheSpacedWidths() {
        // ("aaaa bbbb" is 90 wide as it is, 108 with 2 after each of its nine characters)
        #expect(node(Text("aaaa bbbb")).lines(90, Typewriter()).count == 1)
        let spaced = node(Text("aaaa bbbb").tracking(2))
        #expect(spaced.lines(90, Typewriter()).map { $0.map(\.text).joined() } == ["aaaa", "bbbb"])
        // (a word wider than the line breaks where its spaced width says)
        let long = node(Text("abcdefgh").tracking(2)).lines(48, Typewriter())
        #expect(long.map { $0.map(\.text).joined() } == ["abcd", "efgh"])
        var one = EnvironmentValues()
        one.lineLimit = 1
        let cut = TextNode(spans: Text("abcdefgh").tracking(2).spans, environment: one)
        #expect(cut.lines(48, Typewriter())[0].map(\.text).joined() == "abc…")
    }

    @Test func rightToLeftWordsAreDrawnAsTheyAreUnspaced() throws {
        #expect(widest(node(Text("שלום").tracking(5))) == 40)
        let plain = try Driven(Text("שלום abc")).frame
        let spaced = try Driven(Text("שלום abc").tracking(5)).frame
        #expect(spaced.bytes == plain.bytes)
        #expect(spaced.lines == plain.lines)
        // (cut, the line takes its first run's face but holds the Hebrew of the next: unspaced, measured so)
        var one = EnvironmentValues()
        one.lineLimit = 1
        let spans = Text("ab ").tracking(5).spans + Text("שלום שלום").tracking(5).spans
        let line = TextNode(spans: spans, environment: one).lines(80, Typewriter())[0]
        #expect(line.map(\.text).joined() == "ab שלום…")
        #expect(line.map(\.width) == [80])
    }

    @Test func spacingOverNegativeIsNoWidthAtAll() throws {
        #expect(widest(node(Text("abcd").tracking(-20))) == 0)
        #expect(try Driven(Text("abcd").tracking(-20)).frame.lines[0].frame.width == 0)
    }

    @Test func lettersFollowEachOtherByTheirPairs() {
        let letters = spacedLetters("ab c", font: .body, spacing: 2, Typewriter())
        #expect(letters.map(\.0) == ["a", "b", "c"])
        #expect(letters.map(\.1) == [0, 12, 36])
    }

    @Test func aLongSpacedParagraphIsMeasuredInProportionToItsLength() {
        func asked(_ words: Int) -> (calls: Int, longest: Int) {
            let measure = Counting()
            let paragraph = Text(Array(repeating: "word", count: words).joined(separator: " ")).tracking(1)
            for line in node(paragraph).lines(400, measure) {
                for piece in line { _ = spacedLetters(piece.text, font: piece.font, spacing: 1, measure) }
            }
            return (measure.calls, measure.longest)
        }
        let (short, long) = (asked(100), asked(1000))
        #expect(long.calls <= short.calls * 11)
        // (a word with its space, or a pair of letters: nothing that grows with the line)
        #expect(long.longest == 5)
    }

    @Test func anAttributedStringSpacesItsRuns() {
        var styled = AttributedString("abcd")
        styled.tracking = 1
        #expect(widest(node(Text(styled))) == 44)
    }

    /// The box each drawn "ab" takes, as wide beyond the plain one as its two characters' spacing.
    @Test func aViewHandsItsSpacingDown() throws {
        let view = try Driven(Inherited())
        let plain = try Driven(Text("ab")).frame.lines[0].frame.width
        let added = view.frame.lines.filter { $0.words == "ab" }.map { Double($0.frame.width - plain) }
        #expect(added.count == 4)
        for (found, expected) in zip(added, [4.0, 10, 6, 0]) { #expect(abs(found - expected) < 1e-6) }
    }

    /// Columns holding ink, in points, of a picture taken at 4x.
    private func ink(_ view: some View) throws -> Double {
        let application = try Driven<Eyebrow>.application()
        let scene = try SceneWindow(headless: application, view: view, size: CGSize(width: 120, height: 30))
        let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
        let file = folder.url.appendingPathComponent("eyebrow.png")
        try scene.window.writeSnapshot(to: file.path, scale: 4)
        let picture = try StoredPNG(contentsOf: file)
        let paper = picture.rgb(0, 0)
        let columns = (0..<picture.width).filter { x in (0..<picture.height).contains { picture.rgb(x, $0) != paper } }
        return Double(try #require(columns.last) - (try #require(columns.first)) + 1) / 4
    }

    /// The Mac draws the eyebrow 66.0 points wide (tango's tasks/linux/f3-f4-plan.md, T2): seven of the eight trackings
    /// lie between the letters, so SF's letters are 58.3. Inter at its fitted size draws them 60.
    @Test func theEyebrowGrowsByTheSpacingBetweenItsLetters() throws {
        let spaced = try ink(Eyebrow())
        #expect(abs(spaced - (try ink(Eyebrow(tracking: 0))) - 7.7) <= 0.5)
        withKnownIssue(
            "Inter 600 inks SHOWCASE 58.0 wide at 10 pt, 60.25 at the 10.386 SubstituteFit gives (x1.0386); SF's: 58.3"
        ) {
            #expect(abs(spaced - 66) <= 0.5, "\(spaced)")
        }
    }
}
