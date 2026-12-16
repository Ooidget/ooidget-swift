import Foundation
import Testing

@testable import OoidgetDrawnUI

// The numbers are macOS 27.2's for the same views (tango's oracle and its probes).

/// A view found again by the colour it is filled with.
private func mark(_ number: Int) -> Color { Color(red: 0, green: Double(number) / 255, blue: 1) }

private struct Cell: View {
    let number: Int
    var width: CGFloat?
    var height: CGFloat?
    init(_ number: Int, _ width: CGFloat? = nil, _ height: CGFloat? = nil) {
        self.number = number
        self.width = width
        self.height = height
    }
    var body: some View { mark(number).frame(width: width, height: height) }
}

/// Where the marked views were drawn, by their numbers, in a window of a size.
@MainActor private func frames<V: View>(_ width: Double, _ height: Double, _ view: V) throws -> [Int: CGRect] {
    let size = CGSize(width: width, height: height)
    let shown = try Driven(view.frame(width: width, height: height, alignment: .topLeading), size: size)
    var found: [Int: CGRect] = [:]
    for (box, paint) in Drawn.read(shown.frame.bytes).fills {
        // (RGBA: none of red, all of blue, opaque)
        if case .solid(let colour) = paint, colour & 0xff00_ffff == 0x0000_ffff {
            found[Int(colour >> 16 & 0xff)] = box
        }
    }
    return found
}

/// Frames as [x, y, width, height] in hundredths of a point, for one comparison of all.
private func rounded(_ frames: [Int: CGRect], _ numbers: [Int]) -> [[Double]] {
    numbers.map { number in
        guard let box = frames[number] else { return [] }
        return [box.minX, box.minY, box.width, box.height].map { (Double($0) * 100).rounded() / 100 }
    }
}

private struct Columns: View {
    let columns: [GridItem]
    var alignment = HorizontalAlignment.center
    var spacing: CGFloat?
    let cells: [(CGFloat?, CGFloat?)]
    var body: some View {
        LazyVGrid(columns: columns, alignment: alignment, spacing: spacing) {
            ForEach(0..<cells.count, id: \.self) { Cell($0, cells[$0].0, cells[$0].1) }
        }
    }
}

private func flat(_ count: Int) -> [(CGFloat?, CGFloat?)] { Array(repeating: (nil, 10), count: count) }

private struct Sectioned: View {
    var pinned: PinnedScrollableViews = []
    var body: some View {
        LazyVGrid(columns: [GridItem(.fixed(40)), GridItem(.fixed(40))], spacing: 2, pinnedViews: pinned) {
            ForEach(0..<3, id: \.self) { section in
                Section {
                    ForEach(section * 10..<section * 10 + 6, id: \.self) { _ in Color.red.frame(width: 40, height: 30) }
                } header: {
                    mark(10 + section).frame(height: 12)
                } footer: {
                    mark(20 + section).frame(height: 8)
                }
            }
        }
    }
}

@MainActor @Suite struct GridTests {
    @Test func theTracksShareTheRoomInOrderAfterTheFixedOnes() throws {
        let capped = try frames(
            300, 100, Columns(columns: [GridItem(.flexible()), GridItem(.flexible(maximum: 50))], cells: flat(2)))
        #expect(rounded(capped, [0, 1]) == [[48, 0, 146, 10], [202, 0, 50, 10]])
        let least = try frames(
            300, 100, Columns(columns: [GridItem(.flexible(minimum: 200)), GridItem(.flexible())], cells: flat(2)))
        #expect(rounded(least, [0, 1]) == [[0, 0, 200, 10], [208, 0, 92, 10]])
        // (too wide: the grid is that wide, and shares that width again)
        let over = try frames(
            300, 100, Columns(columns: [GridItem(.flexible()), GridItem(.flexible(minimum: 200))], cells: flat(2)))
        #expect(rounded(over, [0, 1]) == [[0, 0, 173, 10], [181, 0, 200, 10]])
        let mixed = try frames(
            200, 100,
            Columns(columns: [GridItem(.fixed(40)), GridItem(.flexible()), GridItem(.fixed(30))], cells: flat(4)))
        #expect(
            rounded(mixed, [0, 1, 2, 3]) == [[0, 0, 40, 10], [48, 0, 114, 10], [170, 0, 30, 10], [0, 18, 40, 10]])
    }

    @Test func anAdaptiveItemMakesAsManyTracksAsItsShareHolds() throws {
        let adaptive = try frames(300, 100, Columns(columns: [GridItem(.adaptive(minimum: 50))], cells: flat(6)))
        #expect(rounded(adaptive, [0, 4, 5]) == [[0, 0, 53.6, 10], [246.4, 0, 53.6, 10], [0, 18, 53.6, 10]])
        let capped = try frames(
            300, 100,
            Columns(columns: [GridItem(.adaptive(minimum: 30, maximum: 30)), GridItem(.flexible())], cells: flat(5)))
        #expect(rounded(capped, [0, 3, 4]) == [[0, 0, 30, 10], [114, 0, 30, 10], [152, 0, 148, 10]])
        // (less than its least when that is all there is)
        let narrow = try frames(300, 100, Columns(columns: [GridItem(.adaptive(minimum: 400))], cells: flat(1)))
        #expect(rounded(narrow, [0]) == [[0, 0, 300, 10]])
    }

    @Test func spacingAndAlignmentAreTheItemsAndTheGrids() throws {
        let columns = [
            GridItem(.fixed(40), spacing: 20), GridItem(.fixed(40), spacing: 0), GridItem(.fixed(40), spacing: 5),
            GridItem(.fixed(40)),
        ]
        let spaced = try frames(300, 100, Columns(columns: columns, cells: flat(4)))
        #expect(rounded(spaced, [0, 1, 2, 3]).map { $0.first ?? -1 } == [57.5, 117.5, 157.5, 202.5])
        let aligned = try frames(
            200, 200,
            Columns(
                columns: [GridItem(.fixed(60)), GridItem(.fixed(60))], alignment: .trailing,
                cells: [(20, 20), (20, 40)]))
        #expect(rounded(aligned, [0, 1]) == [[112, 10, 20, 20], [180, 0, 20, 40]])
        let items = [GridItem(.fixed(60), alignment: .topLeading), GridItem(.fixed(60), alignment: .bottomTrailing)]
        let placed = try frames(200, 200, Columns(columns: items, cells: [(20, 20), (20, 20), (20, 40)]))
        #expect(rounded(placed, [0, 1]) == [[36, 0, 20, 20], [144, 0, 20, 20]])
    }

    @Test func aRowsViewsAreOfferedTheRowsHeight() throws {
        let row = try frames(
            200, 200, Columns(columns: [GridItem(.fixed(40)), GridItem(.fixed(40))], cells: [(20, 40), (nil, nil)]))
        #expect(rounded(row, [1]) == [[104, 0, 40, 40]])
    }

    @Test func aHorizontalGridFillsColumnsFromTopToBottom() throws {
        let grid = LazyHGrid(rows: [GridItem(.fixed(30)), GridItem(.flexible())]) {
            ForEach(0..<5, id: \.self) { mark($0).frame(minWidth: 10, minHeight: 10) }
        }
        let found = try frames(200, 100, grid)
        #expect(rounded(found, [0, 1, 4]) == [[0, 0, 10, 30], [0, 38, 10, 62], [36, 0, 10, 30]])
    }

    @Test func aGridInAStackTakesItsShareThoughItNeedsLess() throws {
        let stack = VStack(spacing: 0) {
            LazyHGrid(rows: [GridItem(.fixed(30))]) { Cell(0, 20, 20) }
            Cell(1, 20, 20)
        }
        let found = try frames(200, 160, stack.frame(width: 200, height: 160))
        #expect(rounded(found, [0, 1]) == [[90, 60, 20, 20], [90, 110, 20, 20]])
    }

    // (in each the stack is 100 tall of the 160 offered, the grid 80 of them)
    private var gridOverACell: some View {
        VStack(spacing: 0) {
            LazyHGrid(rows: [GridItem(.fixed(30))]) { Cell(0, 20, 20) }
            Cell(1, 20, 20)
        }
    }

    @Test func aStackInAZStackOrAFrameIsPlacedWithWhatTheyWereOffered() throws {
        let layered = try frames(200, 160, ZStack { gridOverACell }.frame(width: 200, height: 160))
        #expect(rounded(layered, [0, 1]) == [[90, 60, 20, 20], [90, 110, 20, 20]])
        let framed = try frames(200, 160, gridOverACell.frame(width: 100).frame(width: 200, height: 160))
        #expect(rounded(framed, [0, 1]) == [[90, 60, 20, 20], [90, 110, 20, 20]])
    }

    @Test func aStacksBaselineIsOfItsViewsAsTheyArePlaced() throws {
        let row = HStack(alignment: .firstTextBaseline, spacing: 0) {
            Cell(2, 20, 20)
            gridOverACell
        }
        let found = try frames(200, 160, row.frame(width: 200, height: 160))
        // (this library's own rule, not the Mac's: a stack's baseline is its first view's, here the grid's foot, at
        // the size it is placed with. The Mac has the stack's foot: the oracle's `h1_stack_baseline`.)
        #expect(rounded(found, [2, 0, 1]) == [[80, 90, 20, 20], [100, 60, 20, 20], [100, 110, 20, 20]])
    }

    @Test func aGridOfRowsKeepsItsRowsAsItWasMeasured() throws {
        let scrolled = ScrollView {
            VStack(spacing: 0) {
                Grid {
                    GridRow { mark(0).frame(minHeight: 30) }
                    GridRow { Cell(1) }
                }
                Cell(2, nil, 6)
            }
        }
        let found = try frames(100, 100, scrolled)
        #expect(rounded(found, [0, 1, 2]) == [[0, 0, 100, 30], [0, 38, 100, 10], [0, 48, 100, 6]])
    }

    @Test func withNoWidthOfferedTheGridIsAsWideAsItsFirstRow() throws {
        let columns = [GridItem(.fixed(40)), GridItem(.adaptive(minimum: 30))]
        let grid = Columns(columns: columns, cells: [(20, 10), (50, 10), (10, 10), (70, 10)]).fixedSize()
        let found = try frames(400, 200, grid)
        #expect(rounded(found, [0, 1, 2]) == [[10, 0, 20, 10], [38, 0, 50, 10], [15, 18, 10, 10]])
    }

    @Test func headersAndFootersSpanTheGrid() throws {
        let found = try frames(100, 400, Sectioned())
        #expect(rounded(found, [10, 20, 11]) == [[0, 0, 100, 12], [0, 110, 100, 8], [0, 120, 100, 12]])
    }

    @Test(arguments: [(0.0, 10, 0.0), (0.0, 20, 92.0), (1.0, 12, 0.0), (1.0, 22, 92.0)])
    func aScrollViewsEdgesHoldTheHeadersAndFooters(anchor: Double, number: Int, y: Double) throws {
        let scrolled = ScrollView { Sectioned(pinned: [.sectionHeaders, .sectionFooters]) }
            .defaultScrollAnchor(UnitPoint(x: 0, y: anchor))
        let found = try frames(100, 100, scrolled)
        #expect(found[number].map { Double($0.minY) } == y, "\(found)")
    }

    @Test func aHeldHeaderOrFooterStaysWithinItsSectionsRows() throws {
        func scrolled(to offset: Double) throws -> [Int: CGRect] {
            // (358 of content in 100)
            let view = ScrollView { Sectioned(pinned: [.sectionHeaders, .sectionFooters]) }
                .defaultScrollAnchor(UnitPoint(x: 0, y: offset / 258))
            return try frames(100, 100, view)
        }
        // (the first section's rows end at 108: its header goes no further than that)
        #expect(try scrolled(to: 99)[10].map { (Double($0.minY) * 100).rounded() / 100 } == -3)
        // (the second's rows start at 134: its footer comes no higher)
        #expect(try scrolled(to: 30)[21].map { (Double($0.minY) * 100).rounded() / 100 } == 104)
    }

    @Test func aGridOfRowsSharesTheRoomAmongTheCellsThatCanGrow() throws {
        let grid = Grid {
            GridRow {
                Cell(0)
                Cell(1, 30, 20)
            }
            GridRow {
                Cell(2, 50, 20)
                Cell(3)
            }
        }
        let found = try frames(200, 100, grid)
        #expect(
            rounded(found, [0, 1, 2, 3]) == [
                [0, 0, 96, 46], [137, 13, 30, 20], [23, 67, 50, 20], [104, 54, 96, 46],
            ])
    }

    @Test func aCellOverColumnsWidensThemAlike() throws {
        let grid = Grid(horizontalSpacing: 10) {
            GridRow {
                Cell(0, 30, 20)
                Cell(1, 30, 20)
                Cell(2, 30, 20)
            }
            GridRow {
                Cell(3, 150, 20).gridCellColumns(2)
                Cell(4, 10, 10)
            }
        }
        let found = try frames(200, 100, grid)
        #expect(rounded(found, [0, 1, 2, 3, 4]).map { $0.first ?? -1 } == [20, 100, 160, 0, 170])
    }

    @Test func aCellMayBeAnchoredAlignItsColumnOrLeaveItsTrackAlone() throws {
        let grid = Grid {
            GridRow {
                Cell(0, 30, 20).gridColumnAlignment(.leading)
                Cell(1, 30, 20)
            }
            GridRow {
                Cell(2, 60, 40)
                Cell(3, 10, 10).gridCellAnchor(UnitPoint(x: 0.25, y: 1))
            }
            Cell(4, nil, 4).gridCellUnsizedAxes(.horizontal)
        }
        let found = try frames(200, 100, grid)
        #expect(rounded(found, [0, 3, 4]) == [[0, 0, 30, 20], [73, 58, 10, 10], [0, 76, 98, 4]])
    }
}
