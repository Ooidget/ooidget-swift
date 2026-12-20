import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics
import Testing

@testable import OoidgetDrawnUI

private struct Tens: TextMeasuring {
    func width(_ text: String, font: Font) -> Double { Double(text.count) * 10 }
}

/// Gradients, masks and blend modes as the Mac has them (its pictures: tango tasks/linux/oracle, `h2_blend_*`, `h2_mask_*`,
/// `h2_gradient_*`).
@MainActor @Suite struct BlendTests {
    private func list(_ view: some View) throws -> [Drawn] {
        Drawn.read(try Driven(view, size: CGSize(width: 200, height: 100)).frame.bytes)
    }
    private func modes(_ list: [Drawn]) -> [UInt8] {
        list.compactMap { if case .pushGroup(_, let mode) = $0 { mode } else { nil } }
    }
    private func areas(_ list: [Drawn]) -> [CGRect] {
        list.compactMap { if case .pushGroup(let area, _) = $0 { area } else { nil } }
    }
    private var box: some View { Color.red.frame(width: 80, height: 60) }

    @Test func eachThingInABlendedViewIsBlendedAndTheInnerModeIsTheOneInForce() throws {
        let two = ZStack {
            box
            Color.blue.frame(width: 20, height: 20)
        }
        #expect(modes(try list(two.blendMode(.multiply))) == [1, 1])
        #expect(modes(try list(box.blendMode(.multiply).blendMode(.screen))) == [1])
        #expect(modes(try list(box.blendMode(.normal))) == [])
        // (Core Graphics' soft light, not a page's)
        #expect(modes(try list(box.blendMode(.softLight))) == [17])
        // (one picture is one thing)
        #expect(modes(try list(two.compositingGroup().blendMode(.multiply))) == [1, 255])
    }

    @Test func aBlendReachesThroughAClipAndAFadeIsOfWhatIsBlended() throws {
        let clipped = try list(box.blendMode(.multiply).clipShape(Circle()))
        let clip = try #require(clipped.firstIndex { if case .clip = $0 { true } else { false } })
        let group = try #require(clipped.firstIndex { if case .pushGroup = $0 { true } else { false } })
        #expect(clip < group)
        #expect(modes(try list(box.clipShape(Circle()).blendMode(.multiply))) == [1])
        // (the fade is in the colour, inside the group)
        let faded = try list(box.blendMode(.multiply).opacity(0.5))
        #expect(modes(faded) == [1])
        #expect(faded.contains { if case .fill(_, .solid(let c)) = $0 { c & 255 == 128 } else { false } })
    }

    @Test func aCompositingGroupKeepsABlendInAndCostsNothingWithoutOne() throws {
        let blended = try list(box.blendMode(.multiply).compositingGroup())
        #expect(modes(blended) == [0, 1])
        #expect(blended.filter { $0 == .popGroup }.count == 2)
        let area = try #require(areas(blended).first)
        #expect(area.contains(CGRect(x: 60, y: 20, width: 80, height: 60)) && area.width <= 86 && area.height <= 66)
        // (a group that is none: the bytes after it keep their places)
        #expect(modes(try list(box.compositingGroup())) == [255])
    }

    @Test func aMaskedViewIsSeenWhereTheMaskCoversIt() throws {
        let masked = try list(box.mask(alignment: .topLeading) { Color.black.frame(width: 30, height: 20) })
        #expect(modes(masked) == [0, 22])
        // (the two reach as far as both do, and no further)
        for area in areas(masked) {
            #expect(area.contains(CGRect(x: 60, y: 20, width: 30, height: 20)))
            #expect(area.width <= 36 && area.height <= 26)
        }
        // (nothing covers: an area of nothing, which the host draws nothing of)
        let hidden = areas(try list(box.mask { EmptyView() }))
        #expect(hidden.count == 2 && hidden.allSatisfy { $0.width == 0 && $0.height == 0 })
        // (what no style is said for covers wholly)
        let words = try list(box.mask { Text("Mask") })
        #expect(words.contains { if case .text(_, _, _, let c, _, _) = $0 { c == 0x0000_00ff } else { false } })
    }

    @Test func aBlendInWhatIsMaskedGoesOutThroughTheMask() throws {
        let blended = box.blendMode(.multiply)
        let none: UInt8 = 255
        #expect(modes(try list(blended.mask { Circle() })) == [1, none, 22])
        #expect(modes(try list(blended.mask { Circle() }.mask { Circle() })) == [1, 0, none, 22, 22])
        // (and through what fades the view or casts its shadow, and the inner mode is still the one in force)
        #expect(modes(try list(blended.mask { Circle() }.opacity(0.5))) == [1, 0, none, 22])
        #expect(modes(try list(blended.mask { Circle() }.shadow(radius: 4))) == [1, 0, none, 22])
        #expect(modes(try list(blended.mask { Circle() }.blendMode(.screen))) == [1, 0, none, 22])
        #expect(modes(try list(box.mask { Circle() }.opacity(0.5))) == [none, 0, 22])
        // (only what is blended by one mode can be blended as one)
        let mixed = ZStack {
            Color.blue.frame(width: 20, height: 20)
            blended
        }
        #expect(modes(try list(mixed.mask { Circle() })) == [0, 1, 22])
    }

    @Test func aBlendIsInForceAfterAClipATurnAndAScale() throws {
        func two(_ first: some View) -> some View {
            HStack(spacing: 0) {
                first
                Color.blue.frame(width: 20, height: 20)
            }
            .blendMode(.multiply)
        }
        let small = Color.red.frame(width: 20, height: 20)
        #expect(modes(try list(two(small.clipShape(Circle())))) == [1, 1])
        #expect(modes(try list(two(small.rotationEffect(.degrees(20))))) == [1, 1])
        #expect(modes(try list(two(small.scaleEffect(x: 2, y: 1)))) == [1, 1])
    }

    @Test func whatAMaskPlacesIsNoElementAndTakesNoInput() throws {
        let driven = try Driven(
            box.mask { Button("Hidden") {} }.frame(width: 100, height: 80), size: CGSize(width: 200, height: 100))
        #expect(!driven.frame.texts.contains("Hidden"))
        #expect(!driven.frame.elements.contains { $0.label == "Hidden" })
    }

    @Test func aGradientSeenThroughKeepsItsColoursAndPaintsLinesToo() throws {
        let gradient = LinearGradient(colors: [.red, .blue], startPoint: .leading, endPoint: .trailing)
        let faded = AnyShapeStyle(gradient.opacity(0.4))
        let canvas = PaintCanvas(
            measure: Tens(), appearance: NSAppearance(named: .aqua)!, interaction: Interaction(),
            size: CGSize(width: 10, height: 10))
        guard
            case .linear(_, _, let stops) = canvas.paint(
                faded, in: CGRect(x: 0, y: 0, width: 10, height: 10), tint: nil)
        else {
            Issue.record("not a gradient")
            return
        }
        #expect(stops.allSatisfy { abs($0.1.alpha - 0.4) < 1e-6 })
        #expect(stops.first!.1.red > 0.9 && stops.last!.1.blue > 0.9)
        let line = try list(
            RoundedRectangle(cornerRadius: 12).strokeBorder(gradient, lineWidth: 4).frame(width: 80, height: 60))
        #expect(
            line.contains {
                if case .stroke(_, _, _, _, .linear(let from, let to, _)) = $0 {
                    from == CGPoint(x: 60, y: 50) && to == CGPoint(x: 140, y: 50)
                } else {
                    false
                }
            })
    }

    @Test func blackAndGraysAreBlendedThroughTheirMiddleAndColoursByTheCurve() {
        func level(_ a: _RGBA, _ b: _RGBA, _ at: Double) -> _RGBA {
            Perceptual.stops([(0, a), (1, b)]).min { abs($0.0 - at) < abs($1.0 - at) }!.1
        }
        let (white, black, blue) = (_RGBA(1, 1, 1), _RGBA(0, 0, 0), _RGBA(0, 136 / 255, 1))
        // (the Mac's levels at a quarter, the middle, three quarters and nine tenths)
        for (at, mac) in [(0.25, 178.2), (0.5, 99.9), (0.75, 45.9), (0.90625, 11.0)] {
            #expect(abs(level(white, black, at).red * 255 - mac) < 2)
        }
        // (by the curve alone it is 22 there; through the middle, 35)
        #expect(abs(level(black, white, 0.203125).red * 255 - 35) < 2)
        let red = _RGBA(1, 57 / 255, 60 / 255)
        #expect(abs(level(red, blue, 0.5).red * 255 - 171) < 3)
    }

    @Test func aCanvassGradientsRunBetweenItsPointsAndAStyleOverThePath() throws {
        func paint(_ shading: GraphicsContext.Shading) throws -> Drawn.Paint? {
            let canvas = Canvas { context, _ in
                context.fill(Path(CGRect(x: 10, y: 10, width: 80, height: 40)), with: shading)
            }
            return try list(canvas.frame(width: 120, height: 60)).fills.last?.1
        }
        func near(_ a: CGPoint, _ x: CGFloat, _ y: CGFloat) -> Bool { abs(a.x - x) < 0.01 && abs(a.y - y) < 0.01 }
        let colours = Gradient(colors: [.red, .blue])
        // (the canvas is at 40, 20. 17 stops: straight lines in the colours' own numbers, which the host's are not)
        guard
            case .linear(let from, let to, 17)? = try paint(
                .linearGradient(colours, startPoint: CGPoint(x: 20, y: 15), endPoint: CGPoint(x: 70, y: 45))),
            case .radial(let centre, let radius, 17)? = try paint(
                .radialGradient(colours, center: CGPoint(x: 40, y: 30), startRadius: 0, endRadius: 35)),
            case .linear(let left, let right, let stops)? = try paint(
                .style(LinearGradient(gradient: colours, startPoint: .leading, endPoint: .trailing)))
        else {
            Issue.record("not the paints asked for")
            return
        }
        #expect(near(from, 60, 35) && near(to, 110, 65))
        #expect(near(centre, 80, 50) && radius == 35)
        #expect(near(left, 50, 50) && near(right, 130, 50) && stops > 17)
    }

    @Test func aLevelIsOfTheStyleInForce() throws {
        func fill(_ view: some View) throws -> Drawn.Paint? {
            try list(view.frame(width: 60, height: 40)).fills.last?.1
        }
        #expect(try fill(Rectangle().fill(.primary).foregroundStyle(.red)) == fill(Rectangle().fill(.red)))
        #expect(
            try fill(Rectangle().fill(.secondary).foregroundStyle(.red)) == fill(Rectangle().fill(.red.opacity(0.5))))
        #expect(try fill(Rectangle().fill(.secondary)) == fill(Rectangle().fill(Color.secondary)))
    }

    @Test func wordsInAGradientAreItsMask() throws {
        let gradient = LinearGradient(colors: [.red, .blue], startPoint: .leading, endPoint: .trailing)
        let driven = try Driven(Text("Words").foregroundStyle(gradient), size: CGSize(width: 200, height: 100))
        let list = Drawn.read(driven.frame.bytes)
        #expect(modes(list) == [0, 22])
        #expect(list.fills.contains { if case .linear = $0.1 { true } else { false } })
        #expect(driven.frame.texts == ["Words"])
        #expect(driven.frame.lines.map(\.words) == ["Words"])
    }

    @Test func emojiInAGradientAreDrawnOverItInTheirOwnColours() throws {
        let gradient = LinearGradient(colors: [.red, .blue], startPoint: .leading, endPoint: .trailing)
        let driven = try Driven(Text("Hi \u{1F600}").foregroundStyle(gradient), size: CGSize(width: 200, height: 100))
        let list = Drawn.read(driven.frame.bytes)
        let end = try #require(list.lastIndex { $0 == .popGroup })
        let word = try #require(list.lastIndex { if case .text = $0 { true } else { false } })
        #expect(end < word)
        #expect(driven.frame.texts.count == 1 && driven.frame.lines.count == 1)
    }

    @Test func theGradientsPaintWithTheirOwnShapes() throws {
        func paint(_ view: some View) throws -> Drawn.Paint? {
            try list(view.frame(width: 120, height: 60)).fills.last?.1
        }
        guard case .elliptical(_, let radii, _)? = try paint(EllipticalGradient(colors: [.red, .blue])),
            case .sweep(let centre, let size, let start, let span, _)? = try paint(
                AngularGradient(
                    colors: [.red, .blue], center: .leading, startAngle: .degrees(90), endAngle: .degrees(270)))
        else {
            Issue.record("not the paints asked for")
            return
        }
        #expect(radii == CGSize(width: 60, height: 30))
        // (its angles are a stretched square's)
        #expect(size == CGSize(width: 120, height: 60))
        #expect(centre == CGPoint(x: 40, y: 50) && abs(start - .pi / 2) < 1e-5 && abs(span - .pi) < 1e-5)
        // (one colour under a lighter one of its own, down to 0.7 of the height)
        guard case .linear(let from, let to, let stops)? = try paint(Rectangle().fill(Color.blue.gradient)) else {
            Issue.record("not a gradient down")
            return
        }
        #expect(from.y == 20 && to.y == 80 && stops > 2)
    }

    @Test func aLineAndAnEllipseHaveTheAnglesSeenAndARectangleAStretchedSquares() throws {
        let round = AngularGradient(colors: [.red, .blue], center: .center)
        func size(_ view: some View) throws -> CGSize? {
            for drawn in try list(view.frame(width: 120, height: 60)) {
                switch drawn {
                case .fill(_, .sweep(_, let size, _, _, _)), .stroke(_, _, _, _, .sweep(_, let size, _, _, _)):
                    return size
                default: break
                }
            }
            return nil
        }
        let (box, seen) = (CGSize(width: 120, height: 60), CGSize(width: 1, height: 1))
        #expect(try size(RoundedRectangle(cornerRadius: 12).fill(round)) == box)
        #expect(try size(Path { $0.addRect(CGRect(x: 0, y: 0, width: 120, height: 60)) }.fill(round)) == box)
        #expect(try size(Ellipse().fill(round)) == seen)
        #expect(try size(Rectangle().strokeBorder(round, lineWidth: 8)) == seen)
        #expect(try size(Ellipse().stroke(round, lineWidth: 8)) == seen)
    }

    @Test func aPathIsInItsBoxAndASquareLineHasSharpCorners() throws {
        let path = Path { $0.addRect(CGRect(x: 10, y: 5, width: 30, height: 20)) }
        let round = AngularGradient(colors: [.red, .blue], center: .center)
        // (its box is 120 by 60 in the middle of 200 by 100)
        let drawn = try list(path.fill(round).frame(width: 120, height: 60))
        let centre = drawn.compactMap {
            if case .fill(_, .sweep(let centre, _, _, _, _)) = $0 { centre } else { nil }
        }
        #expect(centre == [CGPoint(x: 100, y: 50)])
        let driven = try Driven(
            path.fill(Color.red).frame(width: 120, height: 60), size: CGSize(width: 200, height: 100))
        let whole = try Driven(
            Path { $0.addRect(CGRect(x: 50, y: 25, width: 30, height: 20)) }.fill(Color.red)
                .frame(width: 200, height: 100), size: CGSize(width: 200, height: 100))
        #expect(driven.frame.bytes == whole.frame.bytes)
        // (joins by the host's numbers: 0 sharp, 1 round)
        func joins(_ view: some View) throws -> [UInt8] {
            try list(view.frame(width: 120, height: 60)).compactMap {
                if case .stroke(_, _, _, let join, _) = $0 { join } else { nil }
            }
        }
        #expect(try joins(Rectangle().strokeBorder(.red, lineWidth: 16)) == [0])
        #expect(try joins(RoundedRectangle(cornerRadius: 12).strokeBorder(.red, lineWidth: 16)) == [1])
    }

    @Test func aMeshOfTwoByTwoIsBlendedSmoothlyAndOneThatIsNotFilledIsItsGround() throws {
        let square: [SIMD2<Float>] = [[0, 0], [1, 0], [0, 1], [1, 1]]
        let (black, white) = (_RGBA(0, 0, 0), _RGBA(1, 1, 1))
        func picture(_ points: [SIMD2<Float>], smooth: Bool = true) -> MeshPicture {
            MeshPicture.of(
                MeshGradient(width: 2, height: 2, points: points, colors: [], smoothsColors: smooth),
                colours: [black, white, black, white], ground: _RGBA(1, 0, 0), size: CGSize(width: 101, height: 11))
        }
        let smooth = picture(square)
        let row = Array(smooth.colours[5 * smooth.columns..<6 * smooth.columns])
        #expect(abs(row[0].red) < 0.01 && abs(row[100].red - 1) < 0.01)
        // (the smoothstep, as the Mac's picture of one has it: 0.104 at a fifth)
        #expect(abs(row[20].red - 0.104) < 0.01 && abs(row[50].red - 0.5) < 0.01)
        let straight = picture(square, smooth: false)
        #expect(abs(straight.colours[5 * straight.columns + 20].red - 0.2) < 0.01)
        #expect(picture([[0, 0]]).colours.allSatisfy { $0 == _RGBA(1, 0, 0) })
        // (a place that is no number is not drawn, and does not stop the app)
        _ = picture([[.nan, 0], [.infinity, 0], [0, 1], [1, 1]])
    }

    @Test func aShapeIsPaintedOverItsLastPaintAndScaledFromItsAnchor() throws {
        let both = try list(
            Circle().fill(.orange).strokeBorder(.blue, lineWidth: 8).frame(width: 60, height: 60))
        let fill = try #require(both.firstIndex { if case .fill = $0 { true } else { false } })
        let stroke = try #require(both.firstIndex { if case .stroke = $0 { true } else { false } })
        #expect(fill < stroke && both.strokes.count == 1)
        let scaled = try list(box.scaleEffect(x: 2, y: 0.5, anchor: .topLeading))
        #expect(scaled.contains(.pushTransform([2, 0, 0, 0.5, -60, 10])))
    }
}
