import Foundation
import OoidgetCoreGraphics
import Testing

@testable import OoidgetDrawnUI

// The numbers are macOS 27.2's for the same views (tango's oracle: tasks/linux/oracle/cases.py, `h1_position`,
// `h1_layout_priority*`, `h1_scaled_to_*`, `h1_spacing_*`, `h1_stack_baseline*`, `h2_effect_*`).

/// A view found again by the colour it is filled with.
private func mark(_ number: Int) -> Color { Color(red: 0, green: Double(number) / 255, blue: 1) }

/// Where the marked views were drawn, by their numbers, in a window of a size.
@MainActor private func frames<V: View>(_ view: V, _ width: Double = 200, _ height: Double = 100) throws -> [Int:
    CGRect]
{
    let size = CGSize(width: width, height: height)
    let shown = try Driven(view.frame(width: width, height: height), size: size)
    var found: [Int: CGRect] = [:]
    for (box, paint) in Drawn.read(shown.frame.bytes).fills {
        if case .solid(let colour) = paint, colour & 0xff00_ffff == 0x0000_ffff {
            found[Int(colour >> 16 & 0xff)] = box
        }
    }
    return found
}

private func box(_ frame: CGRect?) -> [Double] {
    guard let frame else { return [] }
    return [frame.minX, frame.minY, frame.width, frame.height].map { (Double($0) * 100).rounded() / 100 }
}

/// A text that takes room but is not drawn: its glyphs are not what these are about.
@MainActor private func words(_ text: String = "Ag") -> some View { Text(text).opacity(0) }

@MainActor @Suite struct StackRulesTests {
    // MARK: position

    @Test func positionPutsTheMiddleAtThePointInWhatItIsOffered() throws {
        #expect(box(try frames(mark(1).frame(width: 30, height: 30).position(x: 50, y: 30))[1]) == [35, 15, 30, 30])
        #expect(
            box(try frames(mark(1).frame(width: 30, height: 30).position(CGPoint(x: 150, y: 20)))[1])
                == [135, 5, 30, 30])
        // (it takes all the room: what is beside it gets none)
        let beside = try frames(
            HStack(spacing: 0) {
                mark(1).frame(width: 30, height: 30).position(x: 10, y: 10)
                mark(2).frame(width: 20, height: 20)
            })
        #expect(box(beside[1]) == [-5, -5, 30, 30])
        #expect(box(beside[2]) == [180, 40, 20, 20])
    }

    // MARK: layoutPriority

    @Test func theHighestPriorityTakesWhatTheOthersLeaveItsLeastTo() throws {
        let two = try frames(
            HStack(spacing: 4) {
                mark(1).frame(minWidth: 20)
                mark(2).frame(maxWidth: 150).layoutPriority(1)
            })
        #expect(box(two[1]) == [0, 0, 46, 100])
        #expect(box(two[2]) == [50, 0, 150, 100])
        let three = try frames(
            HStack(spacing: 0) {
                mark(1).frame(minWidth: 30)
                mark(2).frame(minWidth: 30).layoutPriority(2)
                mark(3).frame(minWidth: 30).layoutPriority(1)
            })
        #expect(box(three[1]) == [0, 0, 30, 100])
        #expect(box(three[2]) == [30, 0, 140, 100])
        #expect(box(three[3]) == [170, 0, 30, 100])
        let column = try frames(
            VStack(spacing: 0) {
                mark(1).frame(minHeight: 10)
                mark(2).frame(minHeight: 10, maxHeight: 60).layoutPriority(1)
            })
        #expect(box(column[1]) == [0, 0, 200, 40])
        #expect(box(column[2]) == [0, 40, 200, 60])
    }

    // MARK: aspect ratio

    @Test func aViewKeepsItsShapeWithinOrOverWhatItIsOffered() throws {
        #expect(box(try frames(Rectangle().fill(mark(1)).scaledToFit())[1]) == [50, 0, 100, 100])
        // (in a frame of 120 by 60 at 40, 20)
        #expect(
            box(try frames(Rectangle().fill(mark(1)).scaledToFit().frame(width: 120, height: 60))[1]) == [
                70, 20, 60, 60,
            ])
        // (twice as wide as high, in a frame of 60 by 60 at 70, 20: over it, past the frame, not clipped; within it)
        #expect(
            box(try frames(mark(1).aspectRatio(2, contentMode: .fill).frame(width: 60, height: 60))[1])
                == [40, 20, 120, 60])
        #expect(
            box(try frames(mark(1).aspectRatio(2, contentMode: .fit).frame(width: 60, height: 60))[1])
                == [70, 35, 60, 30])
    }

    // MARK: what a stack puts between views

    /// The room between two marks around views: all but the views' own heights.
    private func between<V: View>(_ inner: V, _ heights: Double) throws -> Double {
        let found = try frames(
            VStack {
                mark(1).frame(height: 10)
                inner
                mark(2).frame(height: 10)
            }
            .fixedSize())
        let (first, last) = (try #require(found[1]), try #require(found[2]))
        return Double(last.minY - first.maxY) - heights
    }

    @Test func aTextAsksLessAboveAndBelowThanAShape() throws {
        // (4.74 above a body text and 8.15 below one, where a shape asks 8; the Mac's follow its fonts, so near)
        #expect(abs(try between(words(), 16) - (4.742 + 8.151)) < 0.5)
        #expect(try between(Color.red.frame(height: 12), 12) == 16)
    }

    @Test func theMacsOwnDistancesAreKeptAtTheSizesItWasAskedAt() throws {
        func asks(_ edge: EdgeSpacing) -> Double {
            guard case .text(_, let other) = edge else { return -1 }
            return other
        }
        // (r10's "VStack default spacing text button" is 48.151 tall: a 16 line, 24 button, and 8.151 between them)
        #expect(abs(asks(.text(size: 13, top: false, leading: 1)) - 8.151) < 0.001)
        #expect(abs(asks(.text(size: 13, top: true, leading: 1)) - 4.742) < 0.001)
        // (sizes it was not asked at: 20 and 40 points, 11.96 and 6.72, 23.93 and 13.44 on the Mac)
        #expect(abs(asks(.text(size: 20, top: false, leading: 0)) - 11.96) < 0.5)
        #expect(abs(asks(.text(size: 20, top: true, leading: 0)) - 6.72) < 0.5)
        #expect(abs(asks(.text(size: 40, top: false, leading: 0)) - 23.93) < 0.5)
        #expect(abs(asks(.text(size: 40, top: true, leading: 0)) - 13.44) < 0.5)
        // (a symbol asks far less: 2.5 below and 1.5 above one of 13 points, 5.5 and 4.5 of 40)
        #expect(asks(.symbol(size: 13, top: false)) == 2.5)
        #expect(asks(.symbol(size: 13, top: true)) == 1.5)
        #expect(asks(.symbol(size: 40, top: false)) == 5.5)
        #expect(asks(.symbol(size: 40, top: true)) == 4.5)
    }

    @Test func aTitle3IsOfTheLineTheMacSets() {
        #expect(Font.title3.line.height == 19)
    }

    @Test func twoTextsAreNextToEachOtherSetByTheStyleOfTheLower() throws {
        // (what a stack of the two puts between them: it is that of the same two with none between)
        func gap<A: View, B: View>(_ first: A, _ second: B, _ heights: Double) throws -> Double {
            try between(
                VStack {
                    first
                    second
                }.fixedSize(), heights)
                - between(
                    VStack(spacing: 0) {
                        first
                        second
                    }.fixedSize(), heights)
        }
        // (none where no font is said; the style's own, of the lower one, where one is)
        #expect(abs(try gap(words(), words(), 32)) < 0.5)
        #expect(abs(try gap(words(), words().font(.body), 32) - 1) < 0.5)
        #expect(abs(try gap(words().font(.title), words().font(.caption), 39) - 1.5) < 0.5)
        #expect(abs(try gap(words().font(.caption), words().font(.title), 39) - 0.5) < 0.5)
        #expect(abs(try gap(words(), words().font(.system(size: 13, weight: .bold)), 32)) < 0.5)
    }

    @Test func aSwiftUIGradientIsBlendedInOklabThroughManyStops() throws {
        let shown = try Driven(
            Rectangle().fill(LinearGradient(colors: [.red, .blue], startPoint: .leading, endPoint: .trailing))
                .frame(width: 100, height: 50))
        let stops = Drawn.read(shown.frame.bytes).fills.compactMap { box, paint -> Int? in
            if case .linear(_, _, let stops) = paint { return stops } else { return nil }
        }
        #expect(stops == [65])
    }

    @Test func aPictureTakesTheColourEffectsOfTheViewItIsIn() throws {
        let image = try #require(CGImage(straightRGBA: [UInt8](repeating: 200, count: 4 * 4 * 4), width: 4, height: 4))
        let shown = try Driven(
            HStack {
                Image(decorative: image, scale: 1)
                Image(decorative: image, scale: 1).colorInvert()
                Image(decorative: image, scale: 1).brightness(0.1)
            })
        // (each of the three is another picture: the same two, and a brighter one, are not the same)
        #expect(shown.frame.pictures.count == 3)
    }

    @Test func aSpacerHasNoRoomBesideItBeyondItsOwn() throws {
        let row = try frames(
            HStack {
                mark(1).frame(width: 20, height: 10)
                Spacer(minLength: 10)
                mark(2).frame(width: 20, height: 10)
            }
            .fixedSize())
        let (first, last) = (try #require(row[1]), try #require(row[2]))
        #expect(last.minX - first.maxX == 10)
    }

    @Test func aStackWithNoSpacingSaidStillHasTheOneItSays() throws {
        let column = try frames(
            VStack(spacing: 5) {
                mark(1).frame(height: 10)
                words()
                mark(2).frame(height: 10)
            }
            .fixedSize())
        let (first, last) = (try #require(column[1]), try #require(column[2]))
        #expect(last.minY - first.maxY == 26)
    }

    @Test func aRowSetsTextsApartLikeAnyOtherViews() throws {
        let row = try frames(
            HStack {
                mark(1).frame(width: 20, height: 10)
                words().frame(width: 30)
                mark(2).frame(width: 20, height: 10)
            }
            .fixedSize())
        let (first, last) = (try #require(row[1]), try #require(row[2]))
        #expect(last.minX - first.maxX == 46)
    }

    @Test func aModifierThatChangesAnEdgeGivesItTheStandardRoom() throws {
        // (padded, or framed in a height, a text is no longer asked as one: 8 above and below; one padded on its top
        // alone has that above only)
        #expect(try between(words().padding(4), 24) == 16)
        #expect(try between(words().frame(height: 30), 30) == 16)
        #expect(abs(try between(words().padding(.top, 4), 20) - (8 + 8.151)) < 0.5)
        #expect(abs(try between(words().padding(.bottom, 4), 20) - (4.742 + 8)) < 0.5)
        // (one in a width, or padded by nothing or on its sides, keeps what it asked)
        for same in [
            AnyView(words().frame(width: 50)), AnyView(words().padding(.horizontal, 4)), AnyView(words().padding(0)),
        ] {
            #expect(abs(try between(same, 16) - (4.742 + 8.151)) < 0.5)
        }
    }

    // MARK: baselines

    @Test func aRowAlignedOnBaselinesTakesTheBottomOfAStackWithNoText() throws {
        func marks<V: View>(_ stack: V) throws -> [Int: CGRect] {
            try frames(
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    mark(1).frame(width: 20, height: 20)
                    stack
                })
        }
        // (the column: 30 and 20 tall, so 50, which stands 25 from the top of the window; its bottom is 75)
        let bare = try marks(
            VStack(spacing: 0) {
                mark(2).frame(width: 20, height: 30)
                mark(3).frame(width: 20, height: 20)
            })
        #expect(box(bare[1]) == [80, 55, 20, 20])
        // (the first text's, wherever it is in the column: it stands 13 below its top, 47 from the window's)
        let texted = try marks(
            VStack(spacing: 0) {
                mark(2).frame(width: 20, height: 30)
                words()
                mark(3).frame(width: 20, height: 20)
            })
        #expect(box(texted[1]) == [80, 40, 20, 20])
        let after = try marks(
            VStack(spacing: 0) {
                mark(2).frame(width: 20, height: 30)
                mark(3).frame(width: 20, height: 20)
                words()
            })
        #expect(box(after[1]) == [80, 60, 20, 20])
        // (padding is part of the bottom)
        let padded = try marks(VStack(spacing: 0) { mark(2).frame(width: 20, height: 30) }.padding(.bottom, 10))
        #expect(box(padded[1]) == [80, 50, 20, 20])
    }
}
