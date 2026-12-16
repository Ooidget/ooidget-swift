import Foundation
import OoidgetQuartzCore
import Testing

@testable import OoidgetDrawnUI

/// Every point of an outline's curves: their ends and control points.
private func points(_ path: CGPath) -> [CGPoint] {
    Path(path).elements.flatMap { element -> [CGPoint] in
        if case .curve(let to, let one, let two) = element { [one, two, to] } else { [] }
    }
}

/// The point at the middle of the curve that crosses the diagonal at each corner, as distances in from the edges.
private func insetsAtTheDiagonals(_ path: Path, in box: CGRect) -> [CGPoint] {
    var from = CGPoint.zero
    var found: [CGPoint] = []
    for element in path.elements {
        switch element {
        case .move(let p), .line(let p): from = p
        case .curve(let to, let one, let two):
            let x = (from.x + 3 * one.x + 3 * two.x + to.x) / 8
            let y = (from.y + 3 * one.y + 3 * two.y + to.y) / 8
            let inset = CGPoint(x: min(x - box.minX, box.maxX - x), y: min(y - box.minY, box.maxY - y))
            if abs(inset.x - inset.y) < 0.01 { found.append(inset) }
            from = to
        default: break
        }
    }
    return found
}

extension Path {
    fileprivate var elements: [Element] {
        var all: [Element] = []
        forEach { all.append($0) }
        return all
    }
}

@MainActor @Suite struct CornerTests {
    private let box = CGRect(x: 0, y: 0, width: 100, height: 100)

    @Test func aContinuousRoundedRectangleIsTheOutlineOfALayerWithContinuousCorners() {
        let layer = CALayer()
        layer.bounds = box
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous).path(in: box)
        let ours = points(shape.cgPath)
        let theirs = points(layer.roundedBounds())
        #expect(ours.count == 36 && theirs.count == 36)
        for p in ours { #expect(theirs.contains { abs($0.x - p.x) < 0.01 && abs($0.y - p.y) < 0.01 }) }
        // (each corner's ends 1.52866483 radii out along the edges, its middle 0.29150672 radii in from both)
        #expect(ours.contains { abs($0.x - 30.5733) < 0.01 && $0.y == 0 })
        #expect(ours.contains { abs($0.x) < 0.01 && abs($0.y - (100 - 30.5733)) < 0.01 })
        let middles = insetsAtTheDiagonals(shape, in: box)
        #expect(middles.count == 4)
        for inset in middles { #expect(abs(inset.x - 5.8301) < 0.01) }
    }

    @Test func aCircularRoundedRectangleStaysAQuarterCircleAtEachCorner() {
        let path = RoundedRectangle(cornerRadius: 20, style: .circular).path(in: box)
        let middles = insetsAtTheDiagonals(path, in: box)
        #expect(middles.count == 4)
        for inset in middles { #expect(abs(inset.x - 5.8579) < 0.01) }
    }

    @Test func theStyleNotSaidIsContinuousAsApplesIs() {
        let said = RoundedRectangle(cornerRadius: 20, style: .continuous).path(in: box)
        #expect(RoundedRectangle(cornerRadius: 20).path(in: box) == said)
        #expect(Path(roundedRect: box, cornerRadius: 20) == said)
    }

    @Test func eachCornerOfAnUnevenRectangleTakesItsOwnRadius() {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 20, bottomTrailingRadius: 10).path(in: box)
        let curves = points(shape.cgPath)
        #expect(curves.count == 18)
        #expect(curves.contains { abs($0.x - 30.5733) < 0.01 && $0.y == 0 })
        #expect(curves.contains { abs($0.x - (100 - 15.2866)) < 0.01 && $0.y == 100 })
        // (the other two are square)
        let lines = shape.elements.compactMap { if case .line(let p) = $0 { p } else { nil } }
        #expect(lines.contains(CGPoint(x: 100, y: 0)) && lines.contains(CGPoint(x: 0, y: 100)))
    }

    @Test func aCornerWithoutRoomForTheCurveIsCircular() {
        // (1.52866483 x 40 is more than half of 100)
        let tight = RoundedRectangle(cornerRadius: 40).path(in: box)
        #expect(tight == RoundedRectangle(cornerRadius: 40, style: .circular).path(in: box))
        let capsule = CGRect(x: 0, y: 0, width: 100, height: 40)
        #expect(Capsule().path(in: capsule) == Capsule(style: .circular).path(in: capsule))
    }

    private let pure = Color(red: 1, green: 0, blue: 0)

    private func drawn(_ view: some View) throws -> [Drawn] { Drawn.read(try Driven(view).frame.bytes) }

    /// Whether two outlines are the same verbs, `b` moved by (`dx`, `dy`).
    private func same(_ a: Drawn.Shape, _ b: Drawn.Shape, dx: Float = 0, dy: Float = 0) -> Bool {
        a.verbs.count == b.verbs.count
            && zip(a.verbs, b.verbs).allSatisfy { one, other in
                one.0 == other.0 && one.1.count == other.1.count
                    && one.1.indices.allSatisfy { abs(one.1[$0] - other.1[$0] - ($0 % 2 == 0 ? dx : dy)) < 0.01 }
            }
    }

    private func filled(_ list: [Drawn]) -> [Drawn.Shape] {
        list.compactMap { if case .fill(let shape, .solid(0xFF00_00FF)) = $0 { shape } else { nil } }
    }

    private func cubics(_ shape: Drawn.Shape) -> Int { shape.verbs.filter { $0.0 == 3 }.count }

    @Test func aFilledAndABorderedShapeAreDrawnAlongTheSameCurve() throws {
        let shape = RoundedRectangle(cornerRadius: 20)
        let list = try drawn(
            ZStack {
                shape.fill(pure)
                shape.stroke(Color.black, lineWidth: 2)
            }.frame(width: 100, height: 100))
        let fill = try #require(filled(list).first)
        #expect(cubics(fill) == 12)
        #expect(same(try #require(list.strokes.first).0, fill))

        // (a border is the curve of radius 19 in the box 1 inside the fill's)
        let border = try #require(
            try drawn(shape.strokeBorder(Color.black, lineWidth: 2).frame(width: 100, height: 100)).strokes.first
        ).0
        let smaller = RoundedRectangle(cornerRadius: 19).fill(pure).frame(width: 98, height: 98)
        let inner = try #require(filled(try drawn(smaller)).first)
        #expect(
            same(
                border, inner, dx: Float(border.box.minX - inner.box.minX), dy: Float(border.box.minY - inner.box.minY))
        )
        #expect(abs(border.box.minX - fill.box.minX - 1) < 0.01 && abs(border.box.width - 98) < 0.01)
    }

    @Test func theCurveIsDrawnWhereHalfTheShorterSideHoldsItsReachAndNotBelow() {
        let half: CGFloat = 1.52866483 * 100
        for (less, curves) in [(CGFloat(-0.001), 12), (0, 12), (0.001, 4)] {
            let box = CGRect(x: 0, y: 0, width: 400, height: 2 * (half - less))
            let shape = RoundedRectangle(cornerRadius: 100).path(in: box)
            #expect(shape.elements.filter { if case .curve = $0 { true } else { false } }.count == curves, "\(less)")
        }
    }

    @Test func aBorderTakesTheCurveOfTheEdgeItIsInside() throws {
        // (1.5287 x 33 is over half of 100, though 1.5287 x 28 is under half of the 90 the line runs round)
        let view = RoundedRectangle(cornerRadius: 33).strokeBorder(Color.black, lineWidth: 10)
        let border = try #require(try drawn(view.frame(width: 100, height: 100)).strokes.first).0
        #expect(cubics(border) == 4)
    }

    @Test func aClipShapeCutsAlongTheCurve() throws {
        let view = Color.red.frame(width: 100, height: 100).clipShape(.rect(cornerRadius: 20))
        let clips = try drawn(view).compactMap { if case .clip(let shape) = $0 { shape } else { nil } }
        #expect(clips.map(cubics) == [12])
    }

    @Test func glassAndItsRimFollowTheCurve() throws {
        // (1.5287 x 32.7 is just under half of 100, and over it for the rim's 32.95 in 100.5)
        let view = Color.clear.frame(width: 100, height: 100).glassEffect(.regular, in: .rect(cornerRadius: 32.7))
        let list = try drawn(view)
        let glass = try #require(list.compactMap { if case .glass(let shape, _) = $0 { shape } else { nil } }.first)
        // (in lines; a circle's would leave the top edge 32.7 from the corner, the curve 49.99)
        let box = glass.box
        let onTop = glass.verbs.filter { !$0.1.isEmpty && abs(CGFloat($0.1[1]) - box.minY) < 0.001 }
        let leaves = try #require(onTop.map { CGFloat($0.1[0]) - box.minX }.min())
        #expect(leaves > 45, "\(leaves)")
        let rim = try #require(list.strokes.first { $0.1 == 0.5 }).0
        #expect(cubics(rim) == 12)
    }

    @Test func aFieldsBorderFollowsTheCurve() throws {
        let view = TextField("Name", text: .constant("")).frame(width: 100)
        let border = try #require(try drawn(view).strokes.first { $0.1 == 0.5 }).0
        #expect(cubics(border) == 12)
    }

    @Test func unevenRadiiLargerThanTheBoxAreHalfItsShorterSideAndCircular() {
        let box = CGRect(x: 0, y: 0, width: 100, height: 40)
        let large = UnevenRoundedRectangle(topLeadingRadius: 80, bottomTrailingRadius: 80).path(in: box)
        let half = UnevenRoundedRectangle(topLeadingRadius: 20, bottomTrailingRadius: 20, style: .circular).path(
            in: box)
        #expect(large == half)
        #expect(large.boundingRect == box)
    }
}
