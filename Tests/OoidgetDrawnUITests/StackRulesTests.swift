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

    // MARK: alignment guides (`h1_guide_*`, `h1_passed_*`)

    @Test func aGuideMovesItsViewAndTheStackTakesTheRoomOfAll() throws {
        let column = try frames(
            VStack(alignment: .leading) {
                mark(1).frame(width: 30, height: 20)
                mark(2).frame(width: 60, height: 20).alignmentGuide(.leading) { $0[.trailing] }
            }.background(mark(3)))
        #expect(box(column[1]) == [115, 26, 30, 20])
        #expect(box(column[2]) == [55, 54, 60, 20])
        #expect(box(column[3]) == [55, 26, 90, 48])
        let over = try frames(
            ZStack(alignment: .topLeading) {
                mark(1).frame(width: 80, height: 40)
                mark(2).frame(width: 20, height: 20).alignmentGuide(.leading) { _ in 10 }
                    .alignmentGuide(.top) { _ in -30 }
            }.background(mark(3)))
        #expect(box(over[1]) == [65, 25, 80, 40])
        #expect(box(over[2]) == [55, 55, 20, 20])
        #expect(box(over[3]) == [55, 25, 90, 50])
    }

    @Test func aFrameAndPaddingPassAGuideOnAndAStackOnlyAnAppsOwn() throws {
        func second(_ alignment: HorizontalAlignment, @ViewBuilder _ view: () -> some View) throws -> [[Double]] {
            let found = try frames(
                VStack(alignment: alignment) {
                    mark(1).frame(width: 30, height: 20)
                    view()
                })
            return [box(found[1]), box(found[2])]
        }
        let third = HorizontalAlignment(Third.self)
        let guided = mark(2).frame(width: 20, height: 20).alignmentGuide(.leading) { _ in 10 }
        #expect(
            try second(.leading) { guided.frame(width: 60) } == [[100, 26, 30, 20], [90, 54, 20, 20]])
        #expect(
            try second(.leading) {
                mark(2).frame(width: 60, height: 20).alignmentGuide(.leading) { _ in 10 }.padding(5)
            } == [[80, 21, 30, 20], [70, 54, 60, 20]])
        #expect(
            try second(.leading) {
                HStack(spacing: 0) {
                    Color.clear.frame(width: 20, height: 20)
                    mark(2).frame(width: 30, height: 20).alignmentGuide(.leading) { _ in 10 }
                }
            } == [[75, 26, 30, 20], [95, 54, 30, 20]])
        // (of two, the mean)
        #expect(
            try second(third) {
                HStack(spacing: 0) {
                    Color.clear.frame(width: 20, height: 20).alignmentGuide(third) { _ in 4 }
                    mark(2).frame(width: 30, height: 20).alignmentGuide(third) { _ in 10 }
                }
            } == [[82, 26, 30, 20], [95, 54, 30, 20]])
        // (where no view says, the line's usual place in the padded view)
        #expect(
            try second(third) { mark(2).frame(width: 60, height: 20).padding(.leading, 30) }
                == [[75, 26, 30, 20], [85, 54, 60, 20]])
    }

    @Test func anOverlayGoesByTheGuidesOfBothAndAFillByNone() throws {
        let badge = try frames(
            mark(1).frame(width: 60, height: 40).overlay(alignment: .topTrailing) {
                mark(2).frame(width: 20, height: 20)
                    .alignmentGuide(.top) { $0[VerticalAlignment.center] }
                    .alignmentGuide(.trailing) { $0[HorizontalAlignment.center] }
            })
        #expect(box(badge[2]) == [120, 20, 20, 20])
        let guided = mark(1).frame(width: 60, height: 40).alignmentGuide(.leading) { _ in 15 }
        #expect(
            box(try frames(guided.overlay(alignment: .leading) { mark(2).frame(width: 10, height: 10) })[2])
                == [85, 45, 10, 10])
        let centred = mark(1).frame(width: 60, height: 40).alignmentGuide(HorizontalAlignment.center) { _ in 5 }
        let overlay = try frames(centred.overlay(mark(2)))
        #expect(box(overlay[2]) == box(overlay[1]))
        let background = try frames(centred.background(mark(2)))
        #expect(box(background[2]) == box(background[1]))
        // (several are in the middle of one another, not on the overlay's alignment)
        let group = try frames(
            mark(1).frame(width: 80, height: 60).overlay(alignment: .leading) {
                mark(2).frame(width: 10, height: 40)
                mark(3).frame(width: 20, height: 20)
            })
        #expect(box(group[2]) == [65, 30, 10, 40])
        #expect(box(group[3]) == [60, 40, 20, 20])
    }

    @Test func aRowOnBaselinesTakesWhatIsAboveAndBelowThem() throws {
        let row = try frames(
            HStack(alignment: .firstTextBaseline) {
                words("One\nTwo")
                mark(1).frame(width: 20, height: 50)
            }.background(mark(2)))
        #expect(box(row[1]) == [106.5, 15.5, 20, 50])
        #expect(box(row[2]) == [73.5, 15.5, 53, 69])
        let last = try frames(
            HStack(alignment: .lastTextBaseline) {
                words("One\nTwo").font(.system(size: 20)).background(mark(1))
                words("x").font(.system(size: 10)).background(mark(2))
            })
        #expect(box(last[1]) == [75, 26, 36.5, 48])
        #expect(box(last[2]) == [119.5, 59, 5.5, 13])
    }

    // MARK: layouts (`h1_layout_*`)

    @Test func aLayoutReadsWhatItsViewsCarry() throws {
        let placed = try frames(
            AnyLayout(Steps()) {
                mark(1).frame(width: 30, height: 10).layoutValue(key: Step.self, value: 12).layoutPriority(5)
                mark(2).frame(width: 30, height: 10).alignmentGuide(.leading) { _ in -7 }
                mark(3).frame(width: 30, height: 10)
            })
        #expect([1, 2, 3].map { box(placed[$0]) } == [[57, 10, 30, 10], [50, 28, 30, 10], [43, 46, 30, 10]])
    }

    @Test func theContainersAreLayoutsToo() throws {
        func two(_ layout: AnyLayout) throws -> [[Double]] {
            let found = try frames(
                layout {
                    mark(1).frame(width: 30, height: 20)
                    mark(2).frame(width: 20, height: 40)
                })
            return [box(found[1]), box(found[2])]
        }
        let column = [[85, 17, 30, 20], [95, 43, 20, 40]].map { $0.map(Double.init) }
        #expect(try two(AnyLayout(VStackLayout(alignment: .trailing, spacing: 6))) == column)
        // (the same asked by a layout of an app's own)
        #expect(try two(AnyLayout(Asking(base: VStackLayout(alignment: .trailing, spacing: 6)))) == column)
        #expect(try two(AnyLayout(HStackLayout(alignment: .bottom))) == [[71, 50, 30, 20], [109, 30, 20, 40]])
        #expect(try two(AnyLayout(ZStackLayout(alignment: .topLeading))) == [[85, 30, 30, 20], [85, 30, 20, 40]])
    }

    @Test func aViewKeepsItsStateAsItsLayoutChanges() throws {
        let view = try Driven(Turning())
        view.click(try view.element("count 0"))
        #expect(view.texts.contains("count 1"))
        view.click(try view.element("turn"))
        #expect(view.texts.contains("count 1"))
    }

    // MARK: shares of the container, and margins (`h7_relative_*`, `h7_margins_*`, `h7_inset_*`)

    @Test func aShareIsOfTheScrollViewOrElseTheWindow() throws {
        func one(_ view: some View) throws -> [Double] { box(try frames(view)[1]) }
        let row = try frames(
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    mark(1).containerRelativeFrame(.horizontal, count: 4, spacing: 10)
                    mark(2).containerRelativeFrame(.horizontal, count: 4, span: 2, spacing: 10)
                }.frame(height: 40)
            })
        #expect(box(row[1]) == [0, 30, 42.5, 40])
        #expect(box(row[2]) == [52.5, 30, 95, 40])
        #expect(
            try one(
                ScrollView(.horizontal) { mark(1).containerRelativeFrame(.horizontal).frame(height: 40) }
                    .contentMargins(.horizontal, 20, for: .scrollContent)) == [20, 30, 160, 40])
        #expect(
            try one(
                VStack(spacing: 0) {
                    mark(1).containerRelativeFrame(.horizontal) { length, _ in length / 2 }.frame(height: 40)
                }.frame(width: 120)) == [50, 30, 100, 40])
        // (a stack asks the scroll view at several widths before it has its own)
        #expect(
            try one(
                HStack {
                    ScrollView(.horizontal) { mark(1).containerRelativeFrame(.horizontal).frame(height: 20) }
                    mark(2).frame(width: 50, height: 20)
                })[2] == 142)
    }

    @Test func marginsAreRoomAroundTheContentThatAScrollToKeeps() throws {
        #expect(
            box(
                try frames(
                    ScrollView { mark(1).frame(height: 40) }
                        .contentMargins(.all, EdgeInsets(top: 5, leading: 10, bottom: 15, trailing: 40)))[1])
                == [10, 5, 150, 40])
        #expect(
            box(
                try frames(
                    ScrollView { mark(1).frame(height: 40) }.contentMargins(.all, 20, for: .scrollIndicators))[1])
                == [0, 0, 200, 40])
        for (anchor, top) in [(UnitPoint.top, 20.0), (.bottom, 70), (nil, 70)] as [(UnitPoint?, Double)] {
            #expect(box(try frames(Sent(anchor: anchor))[1]) == [0, top, 200, 10])
        }
    }

    // MARK: what a layout keeps, and grids (`h1_rule_*`)

    @Test func aLayoutKeepsWhatItFoundUntilItPlaces() throws {
        // (its words are measured before the stack around it has its own size)
        let words = try frames(
            VStack {
                words("a")
                Measured {
                    words("Hello").background(mark(1))
                    words("There you").background(mark(2))
                }
            })
        #expect(box(words[1]) == [69.5, 42, 31, 16])
        #expect(box(words[2]) == [69.5, 58, 61, 16])
        for layout in [AnyLayout(Filled()), AnyLayout(AnyLayout(Filled()))] {
            let placed = try frames(
                layout {
                    mark(1).frame(width: 30, height: 20)
                    mark(2).frame(width: 20, height: 40)
                })
            #expect(box(placed[1]) == [70, 25, 30, 20])
            #expect(box(placed[2]) == [70, 50, 20, 40])
        }
    }

    @Test func framesInFramesAskAGuideOnce() throws {
        let asked = Count()
        var view = AnyView(
            mark(1).frame(width: 20, height: 20).alignmentGuide(.leading) { _ in
                asked.value += 1
                return 10
            })
        for side in 1...10 { view = AnyView(view.frame(width: 20 + CGFloat(side), height: 20)) }
        _ = try frames(VStack(alignment: .leading) { view })
        // (three times as often with each frame, were it not remembered)
        #expect(asked.value < 10)
    }

    @Test func aRowOfAGridKeepsALayoutInItsMiddle() throws {
        let grid = try frames(
            Grid {
                GridRow {
                    mark(1).frame(width: 20, height: 60).gridCellAnchor(.center)
                    Measured { mark(2).frame(width: 20, height: 20) }
                }
            })
        #expect(box(grid[1]) == [76, 20, 20, 60])
        #expect(box(grid[2]) == [104, 40, 20, 20])
    }

    @Test func gridsPassAnAppsOwnGuideOn() throws {
        let third = HorizontalAlignment(Third.self)
        let cells = Group {
            mark(2).frame(width: 20, height: 20)
            mark(3).frame(width: 30, height: 20).alignmentGuide(third) { _ in 10 }
        }
        let grid = try frames(
            VStack(alignment: third) {
                mark(1).frame(width: 30, height: 20)
                Grid(horizontalSpacing: 0) { GridRow { cells } }
            })
        #expect(box(grid[1]) == [95, 26, 30, 20])
        // (a lazy one does not)
        let lazy = try frames(
            VStack(alignment: third) {
                mark(1).frame(width: 30, height: 20)
                LazyVGrid(columns: [GridItem(.fixed(20), spacing: 0), GridItem(.fixed(30), spacing: 0)]) { cells }
                    .frame(width: 50)
            })
        #expect(abs(Double(lazy[1]?.minX ?? 0) - 81.5) < 0.5)
    }

    @Test func gridsLeaveWhatTheirViewsAskFor() throws {
        func rows(_ second: some View) throws -> [[Double]] {
            let found = try frames(
                Grid {
                    GridRow {
                        words("One").background(mark(1))
                        second
                    }
                    GridRow {
                        words("Two").background(mark(3))
                        words("x")
                    }
                })
            return [box(found[1]), box(found[3])]
        }
        #expect(try rows(words("Three")).map { $0[1] } == [34, 50])
        let mixed = try rows(mark(2).frame(width: 20, height: 16)).map { $0[1] }
        // (a Mac puts the words on its pixels)
        #expect(zip(mixed, [31.5, 52.5]).allSatisfy { abs($0 - $1) < 0.25 })
        let lazy = try frames(
            LazyVGrid(columns: [GridItem(.fixed(50)), GridItem(.fixed(50))]) {
                words("One").background(mark(1))
                words("Three")
                words("Two").background(mark(2))
                words("x")
            })
        #expect([1, 2].map { box(lazy[$0])[1] } == [34, 50])
    }

    @Test func linesOfRowsAndControls() throws {
        let row = try frames(
            HStack(alignment: .firstTextBaseline) {
                words("A").background(mark(1))
                HStack(alignment: .top) {
                    words("Big").font(.system(size: 24))
                    words("s").font(.system(size: 10))
                }.background(mark(2))
            })
        #expect(box(row[1])[1] == 34.5)
        #expect(box(row[2])[1] == 37.5)
        let slider = try frames(
            HStack(alignment: .lastTextBaseline) {
                words("Size").background(mark(1))
                Slider(value: .constant(0.5)).frame(width: 100).background(mark(2))
            })
        // (a Mac puts the words on its pixels: a quarter point further)
        #expect(box(slider[1]) == [33.25, 42.5, 25.5, 16])
        #expect(box(slider[2]) == [66.75, 41.5, 100, 16])
    }

    @Test func aListAndAFormAreContainersToTheirRows() throws {
        let half = mark(1).frame(height: 20).containerRelativeFrame(.horizontal) { length, _ in length / 2 }
        #expect(box(try frames(List { half }.frame(width: 160))[1]) == [36, 14, 64, 20])
        #expect(box(try frames(Form { Section { half } }.formStyle(.grouped).frame(width: 160))[1])[2] == 80)
    }

    @Test func whatIsNarrowerThanItsScrollViewIsInItsMiddle() throws {
        let guided = try frames(
            ScrollView { VStack { mark(1).frame(width: 30, height: 20).alignmentGuide(.leading) { _ in 10 } } })
        #expect(box(guided[1]) == [85, 0, 30, 20])
        let laid = try frames(ScrollView { Measured { mark(1).frame(width: 30, height: 20) } })
        #expect(box(laid[1]) == [85, 0, 30, 20])
    }

    @Test func aLayoutForgetsWhatAnotherContainerGave() throws {
        let found = try frames(
            HStack {
                ScrollView(.horizontal) { Measured { mark(1).containerRelativeFrame(.horizontal).frame(height: 20) } }
                mark(2).frame(width: 50, height: 20)
            })
        #expect(found[1]?.width == 142)
        // (a layout that measures in its cache, around a view that goes by its container)
        let container = ContainerSize(Proposal(width: 80, height: nil))
        let share = ShareNode(container)
        let layout = LayoutNode(Measured(), [share], Tens())
        let offer = Proposal(width: nil, height: nil)
        #expect(layout.size(offer, Tens()).width == 80)
        container.isAsked = true
        container.become(Proposal(width: 142, height: nil), around: layout)
        #expect(layout.size(offer, Tens()).width == 142)
    }

    @Test func theLastLineOfAControlIsItsLabels() throws {
        func beside(_ control: some View) throws -> Double {
            let found = try frames(
                HStack(alignment: .lastTextBaseline) {
                    words("A").background(mark(1))
                    control.background(mark(2))
                })
            return box(found[1])[1] - box(found[2])[1]
        }
        let two = words("One\nTwo")
        #expect(
            try beside(
                Button {
                } label: {
                    two
                }.buttonStyle(.plain)) == 16)
        #expect(try beside(Toggle(isOn: .constant(true)) { two }.toggleStyle(.checkbox)) == 16)
        #expect(
            try beside(
                LabeledContent {
                    two
                } label: {
                    words("L")
                }) == 16)
    }

    @Test func gridsOfOddShapesAreLaidOut() throws {
        #expect(try frames(Grid {}).isEmpty)
        #expect(try frames(Grid { GridRow {} }).isEmpty)
        let found = try frames(
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {}
                GridRow { mark(1).frame(width: 20, height: 20) }
                GridRow { mark(2).frame(width: 60, height: 20).gridCellColumns(3) }
            })
        #expect(found[1]?.width == 20 && found[2]?.width == 60)
    }

    @Test func aLargeGridAsksEachCellOnceForItsSpacing() throws {
        // (a thousand rows: six million looks, were each row to look through every cell)
        let clock = ContinuousClock()
        let spent = try clock.measure {
            _ = try frames(
                Grid {
                    ForEach(0..<1000) { _ in
                        GridRow {
                            Color.clear.frame(width: 5, height: 5)
                            Color.clear
                        }
                    }
                })
        }
        #expect(spent < .seconds(2))
    }

    @Test func valuesThatAreNoneDrawNothingAndStopNothing() throws {
        for value in [Double.nan, .infinity, -1, 2] {
            _ = try frames(ProgressView(value: value))
            _ = try frames(Gauge(value: value, in: 0...1) { words("G") })
            _ = try frames(Gauge(value: value, in: 1...1) { words("G") }.gaugeStyle(.accessoryCircular))
        }
    }

    @Test func noSceneIsInTheBackground() throws {
        #expect(try Driven(Phased()).texts == ["background"])
    }

    // MARK: progress and gauges (`h4_progress_*`, `h4_gauge_*`)

    @Test func aProgressViewIsABarOrARing() throws {
        func size(_ view: some View) throws -> [Double] { Array(box(try frames(view.background(mark(1)))[1])[2...]) }
        #expect(try size(ProgressView(value: 0.6)) == [200, 20])
        #expect(try size(ProgressView(value: 0.6).controlSize(.small)) == [200, 12])
        #expect(try size(ProgressView(value: 3, total: 5) { words("Loading") }) == [200, 36])
        #expect(try size(ProgressView()) == [32, 32])
        #expect(try size(ProgressView().controlSize(.small)) == [16, 16])
        #expect(try size(ProgressView().controlSize(.mini)) == [10, 10])
        #expect(try size(ProgressView(value: 0.6).progressViewStyle(.circular)) == [32, 32])
        // (no total to go by is no progress, and no crash)
        #expect(try size(ProgressView(value: 1, total: 0)) == [200, 20])
        #expect(try size(ProgressView(value: nil as Double?)) == [32, 32])
        // (a style of an app's own)
        let said = try Driven(ProgressView("Copying", value: 0.5).progressViewStyle(Said())).texts
        #expect(said == ["Copying", "0.500000"])
    }

    @Test func aGaugeSetsItsLabelsAroundItsBar() throws {
        func gauge(_ style: some GaugeStyle) throws -> [Int: CGRect] {
            try frames(
                Gauge(value: 30, in: 0...50) {
                    words("Speed").background(mark(1))
                } currentValueLabel: {
                    words("30").background(mark(2))
                } minimumValueLabel: {
                    words("0").background(mark(3))
                } maximumValueLabel: {
                    words("50").background(mark(4))
                }.gaugeStyle(style))
        }
        let linear = try gauge(.linearCapacity)
        #expect([1, 2, 3].map { box(linear[$0])[1] } == [19.5, 64.5, 43.5])
        #expect(box(linear[4])[0] == 183.5)
        let accessory = try gauge(.accessoryLinearCapacity)
        #expect([1, 2, 3].map { box(accessory[$0])[1] } == [25, 61, 42])
        #expect(box(accessory[1])[0] == 16.5)
        // (these show only the range's ends)
        #expect(try gauge(.accessoryLinear).keys.sorted() == [3, 4])
    }
}

@MainActor private final class Count { var value = 0 }

private struct Tens: TextMeasuring {
    func width(_ text: String, font: Font) -> Double { Double(text.count) * 10 }
}

/// As wide as its container.
private final class ShareNode: Node {
    let container: ContainerSize
    init(_ container: ContainerSize) { self.container = container }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(width: container.size.width ?? 0, height: 20)
    }
}

private struct Phased: View {
    @Environment(\.scenePhase) private var phase
    var body: some View { Text(phase == .background ? "background" : "in use") }
}

private struct Said: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Text("\(configuration.fractionCompleted ?? -1)")
        }
    }
}

private struct Measured: Layout {
    typealias AnimatableData = EmptyAnimatableData
    func makeCache(subviews: Subviews) -> [CGSize] { subviews.map { $0.sizeThatFits(.unspecified) } }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize]) -> CGSize {
        CGSize(width: cache.map(\.width).max() ?? 0, height: cache.map(\.height).reduce(0, +))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize]) {
        var y = bounds.minY
        for (view, size) in zip(subviews, cache) {
            view.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(size))
            y += size.height
        }
    }
}

/// What it finds as it is sized is all it places by.
private struct Filled: Layout {
    typealias AnimatableData = EmptyAnimatableData
    func makeCache(subviews: Subviews) -> [CGFloat] { [] }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat]) -> CGSize {
        cache = subviews.indices.map { CGFloat($0) * 25 }
        return CGSize(width: 60, height: 50)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat]) {
        for (view, y) in zip(subviews, cache) {
            view.place(at: CGPoint(x: bounds.minX, y: bounds.minY + y), proposal: .unspecified)
        }
    }
}

private enum Third: AlignmentID {
    static func defaultValue(in d: ViewDimensions) -> CGFloat { d.width / 3 }
}

private enum Step: LayoutValueKey { static let defaultValue: CGFloat = 3 }

private struct Steps: Layout {
    typealias AnimatableData = EmptyAnimatableData
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: 120, height: 80)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for (index, view) in subviews.enumerated() {
            let size = view.dimensions(in: .unspecified)
            let x = bounds.minX + view[Step.self] - size[HorizontalAlignment.leading] + view.priority
            view.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            if index + 1 < subviews.count {
                y += size.height + view.spacing.distance(to: subviews[index + 1].spacing, along: .vertical)
            }
        }
    }
}

private struct Asking: Layout {
    typealias AnimatableData = EmptyAnimatableData
    let base: VStackLayout
    func makeCache(subviews: Subviews) -> VStackLayout.Cache { base.makeCache(subviews: subviews) }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout VStackLayout.Cache) -> CGSize {
        base.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
    }
    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout VStackLayout.Cache
    ) {
        base.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
    }
}

private struct Turning: View {
    @State private var down = false
    var body: some View {
        let layout = down ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
        VStack {
            Button("turn") { down.toggle() }
            layout { Counting() }
        }
    }
}
private struct Counting: View {
    @State private var count = 0
    var body: some View { Button("count \(count)") { count += 1 } }
}

private struct Sent: View {
    let anchor: UnitPoint?
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear.frame(height: 150)
                    mark(1).frame(height: 10).id("to")
                    Color.clear.frame(height: 150)
                }
            }
            .contentMargins(.vertical, 20, for: .scrollContent)
            .onAppear { proxy.scrollTo("to", anchor: anchor) }
        }
    }
}
