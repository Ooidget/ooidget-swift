import Foundation
import Testing

@testable import OoidgetDrawnUI

@Suite struct SymbolTableTests {
    @MainActor @Test func aTablesMeasuredSizesAreTheSymbolsRoom() throws {
        let data = Data(#"{"grid": {"side": 24, "sizes": [[12, 14, 13], [13, 15.5, 14]]}, "bare": {"side": 24}}"#.utf8)
        let table = try #require(Symbols.table(data))
        #expect(table["grid"]?.sizes == [12: CGSize(width: 14, height: 13), 13: CGSize(width: 15.5, height: 14)])
        #expect(table["bare"]?.sizes == [:])
        #expect(Symbols.table(Data("[]".utf8)) == nil)
    }

    @MainActor @Test func aTablesInkIsTheDrawingsBoxesAndTheRealSymbolsRowsBySize() throws {
        let data = Data(
            #"""
            {"plus": {"side": 24, "strokedBox": [5, 5, 19, 19], "filledBox": [1, 2, 3, 4],
              "inks": [[13, 14, 13, 1.875, 1, 10.125, 11, 0, 13.5], [12, 13, 12, 1.125, 1, 10.625, 10, 0, 13], [0, 1, 1, 0, 0, 1, 1, 0, 1], [9, 1, 1, 0, 0, 1, 1]]}}
            """#.utf8)
        let table = try #require(Symbols.table(data))
        let plus = try #require(table["plus"])
        #expect(plus.strokedBox == CGRect(x: 5, y: 5, width: 14, height: 14))
        #expect(plus.filledBox == CGRect(x: 1, y: 2, width: 2, height: 2))
        // (sorted by size; a row of a size of nothing or not nine numbers long is left out)
        #expect(plus.inks.map(\.size) == [12, 13])
        #expect(plus.inks[1].box == CGRect(x: 1.875, y: 1, width: 10.125, height: 11))
        #expect(
            plus.inks[1].alignX == 0 && plus.inks[1].alignWidth == 13.5
                && plus.inks[1].image == CGSize(width: 14, height: 13))
    }

    private func drawing(stroked: CGRect? = nil, filled: CGRect? = nil, inks: [SymbolInk]) -> SymbolDrawing {
        SymbolDrawing(side: 24, lineWidth: 2, strokedBox: stroked, filledBox: filled, inks: inks)
    }

    /// The ink a placement draws in a box: the stroked box grown by the line, and the filled one.
    private func inkBox(_ drawing: SymbolDrawing, _ placed: SymbolPlacement, in box: CGRect) -> CGRect {
        var found = CGRect.null
        if let b = drawing.strokedBox {
            let (a, c) = (placed.point(b.minX, b.minY, in: box), placed.point(b.maxX, b.maxY, in: box))
            found = found.union(
                CGRect(x: a.x, y: a.y, width: c.x - a.x, height: c.y - a.y).insetBy(
                    dx: -placed.line / 2, dy: -placed.line / 2))
        }
        if let b = drawing.filledBox {
            let (a, c) = (placed.point(b.minX, b.minY, in: box), placed.point(b.maxX, b.maxY, in: box))
            found = found.union(CGRect(x: a.x, y: a.y, width: c.x - a.x, height: c.y - a.y))
        }
        return found
    }

    @MainActor @Test func aStrokedDrawingsInkWithItsRealStrokeHasTheMeasuredArea() {
        let row = SymbolInk(
            size: 13, image: CGSize(width: 14, height: 13), box: CGRect(x: 2, y: 1, width: 10, height: 10), alignX: 0,
            alignWidth: 13.5)
        let made = drawing(stroked: CGRect(x: 0, y: 0, width: 10, height: 10), inks: [row])
        // (13 points sit in a square of 16)
        let square = CGRect(x: 0, y: 0, width: 16, height: 16)
        let placed = made.placement(inSquare: square)
        // (a regular symbol's stroke, 0.09 of the size, not the 2 units of the grid scaled)
        #expect(abs(placed.line - 0.09 * 13) < 1e-9)
        let ink = inkBox(made, placed, in: square)
        #expect(abs(ink.width - 10) < 1e-6 && abs(ink.height - 10) < 1e-6)
        // (placed by the alignment rect, 13.5 wide from 0: the ink's center 7 in it, its room's center 6.75)
        #expect(abs(ink.midX - (8 + 0.25)) < 1e-6)
        #expect(abs(ink.midY - (8 + (6 - 6.5))) < 1e-6)
    }

    @MainActor @Test func filledShapesAreMeasuredAsTheyAreAndTheUnionIsFitted() {
        let row = SymbolInk(
            size: 13, image: CGSize(width: 14, height: 13), box: CGRect(x: 1, y: 1, width: 12, height: 10))
        let filled = drawing(filled: CGRect(x: 0, y: 0, width: 24, height: 20), inks: [row])
        let square = CGRect(x: 0, y: 0, width: 16, height: 16)
        var ink = inkBox(filled, filled.placement(inSquare: square), in: square)
        #expect(abs(ink.width - 12) < 1e-6 && abs(ink.height - 10) < 1e-6)
        // (a stroked part beyond the filled one grows the box by the line; the area is the measured one)
        let both = drawing(
            stroked: CGRect(x: 0, y: 0, width: 24, height: 20), filled: CGRect(x: 4, y: 4, width: 4, height: 4),
            inks: [row])
        let placed = both.placement(inSquare: square)
        ink = inkBox(both, placed, in: square)
        #expect(abs((ink.width * ink.height).squareRoot() - (12.0 * 10).squareRoot()) < 1e-6)
    }

    @MainActor @Test func anImageIsCenteredByItsImageAndASquareByTheAlignmentRect() {
        // (a badge overhangs: the image is 18 wide, the alignment rect 14 of it from x 1; the ink is the image's)
        let row = SymbolInk(
            size: 13, image: CGSize(width: 18, height: 14), box: CGRect(x: 1, y: 1, width: 16, height: 12), alignX: 1,
            alignWidth: 14)
        let made = drawing(filled: CGRect(x: 0, y: 0, width: 16, height: 12), inks: [row])
        let square = CGRect(x: 0, y: 0, width: 16, height: 16)
        let bySquare = inkBox(made, made.placement(inSquare: square), in: square)
        // (the ink's center 9 in the image, the alignment rect's 8: a point right of the room's center)
        #expect(abs(bySquare.midX - 9) < 1e-6)
        let image = CGRect(x: 0, y: 0, width: 18, height: 14)
        let byImage = inkBox(made, made.placement(inImage: image), in: image)
        #expect(abs(byImage.midX - 9) < 1e-6 && abs(byImage.minX - 1) < 1e-6)
    }

    @MainActor @Test func theNearestMeasuredSizeIsScaledAndAnUnmeasuredDrawingFillsItsSquare() {
        let rows = [12.0].map {
            SymbolInk(
                size: $0, image: CGSize(width: $0, height: $0), box: CGRect(x: 1, y: 1, width: $0 - 2, height: $0 - 2))
        }
        let made = drawing(filled: CGRect(x: 0, y: 0, width: 10, height: 10), inks: rows)
        // (a square of 14 is a 12 point line of text's, and one of 7 half of it: the same row at half the size)
        #expect(abs(made.placement(inSquare: CGRect(x: 0, y: 0, width: 14, height: 14)).scale - 1) < 1e-6)
        let half = made.placement(inSquare: CGRect(x: 0, y: 0, width: 7, height: 7))
        #expect(abs(half.scale - 0.5) < 1e-6 && abs(half.line - 0.09 * 12 * 0.5) < 1e-9)
        // (no measure: the grid fills the square, strokes as wide as drawn)
        let bare = SymbolDrawing(side: 24, stroked: "M0 0", lineWidth: 2)
        let placed = bare.placement(inSquare: CGRect(x: 0, y: 0, width: 12, height: 12))
        #expect(placed.scale == 0.5 && placed.line == 1)
    }
}
