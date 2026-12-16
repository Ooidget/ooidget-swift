import Foundation
import Testing

@testable import OoidgetCoreGraphics
@testable import OoidgetQuartzCore

private let red = CGColor(red: 1, green: 0, blue: 0, alpha: 1)
private let blue = CGColor(red: 0, green: 0, blue: 1, alpha: 1)
private let redBits: UInt32 = 0xFF00_00FF
private let blueBits: UInt32 = 0x0000_FFFF

/// A layer drawn as a window draws it: its space is the list's, y down, nothing in between.
private func drawn(_ layer: CALayer) -> [Drawn] {
    let context = CGContext()
    layer.render(in: context)
    context.finish()
    return Drawn.read(context.painter.bytes)
}

/// A layer inside a plain one: a flip of the layer drawn itself means nothing to `render(in:)`, as on a Mac
/// (tango tasks/mac/ca-probe).
private func held(_ layer: CALayer) -> CALayer {
    let wrapper = CALayer()
    wrapper.bounds = layer.bounds
    layer.position = CGPoint(x: layer.bounds.midX, y: layer.bounds.midY)
    wrapper.addSublayer(layer)
    return wrapper
}

private func near(_ a: CGRect, _ b: CGRect) -> Bool {
    abs(a.minX - b.minX) < 1e-3 && abs(a.minY - b.minY) < 1e-3 && abs(a.width - b.width) < 1e-3
        && abs(a.height - b.height) < 1e-3
}

// (serialized: the text tests install the one text measure there is)
@Suite(.serialized) struct LayerTests {
    // MARK: Geometry

    @Test func aFrameIsTheBoundsAboutTheAnchorAtThePosition() {
        let layer = CALayer()
        layer.frame = CGRect(x: 10, y: 20, width: 30, height: 40)
        #expect(layer.position == CGPoint(x: 25, y: 40))
        #expect(layer.bounds == CGRect(x: 0, y: 0, width: 30, height: 40))
        layer.anchorPoint = .zero
        #expect(layer.frame == CGRect(x: 25, y: 40, width: 30, height: 40))
        layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        layer.setAffineTransform(CGAffineTransform(scaleX: 2, y: 1))
        #expect(layer.frame == CGRect(x: -5, y: 20, width: 60, height: 40))
        // (the bounds' origin moves what is inside, not the layer)
        layer.setAffineTransform(.identity)
        layer.bounds.origin = CGPoint(x: 100, y: 0)
        #expect(layer.frame == CGRect(x: 10, y: 20, width: 30, height: 40))
    }

    @Test func pointsConvertThroughFlipsAndPlaces() {
        let root = CALayer()
        root.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        let a = CALayer()
        a.frame = CGRect(x: 10, y: 10, width: 20, height: 20)
        let b = CALayer()
        b.frame = CGRect(x: 50, y: 0, width: 10, height: 10)
        root.addSublayer(a)
        root.addSublayer(b)
        #expect(a.convert(CGPoint(x: 1, y: 2), to: b) == CGPoint(x: -39, y: 12))
        #expect(b.convert(CGPoint(x: -39, y: 12), to: a) == CGPoint(x: 1, y: 2))
        #expect(a.convert(CGPoint.zero, to: nil) == CGPoint(x: 10, y: 10))
        // (a flipped root's space goes down from its top, and its sublayers are placed in it)
        root.isGeometryFlipped = true
        #expect(a.convert(CGPoint.zero, to: nil) == CGPoint(x: 10, y: 10))
        #expect(a.contentsAreFlipped() && root.contentsAreFlipped())
        // (a flipped layer in a flipped one is the right way up again; its own space is turned against its frame)
        a.isGeometryFlipped = true
        #expect(!a.contentsAreFlipped())
        #expect(a.convert(CGPoint.zero, to: nil) == CGPoint(x: 10, y: 30))
    }

    @Test func theFrontmostShownLayerIsHit() {
        let root = CALayer()
        // (a point to hit is in the superlayer's space: here the same as the root's)
        root.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let back = CALayer()
        back.frame = CGRect(x: 0, y: 0, width: 50, height: 50)
        let front = CALayer()
        front.frame = CGRect(x: 25, y: 25, width: 50, height: 50)
        root.addSublayer(front)
        root.addSublayer(back)
        // (added last, but behind by its z)
        back.zPosition = -1
        #expect(root.hitTest(CGPoint(x: 30, y: 30)) === front)
        #expect(root.hitTest(CGPoint(x: 10, y: 10)) === back)
        #expect(root.hitTest(CGPoint(x: 90, y: 10)) === root)
        #expect(root.hitTest(CGPoint(x: 200, y: 10)) == nil)
        front.isHidden = true
        #expect(root.hitTest(CGPoint(x: 30, y: 30)) === back)
    }

    @Test func sublayersAreInsertedMovedAndTakenOut() {
        let root = CALayer()
        let (a, b, c) = (CALayer(), CALayer(), CALayer())
        #expect(root.sublayers == nil)
        root.addSublayer(a)
        root.addSublayer(b)
        root.insertSublayer(c, below: b)
        #expect(root.sublayers?.map(ObjectIdentifier.init) == [a, c, b].map(ObjectIdentifier.init))
        root.insertSublayer(a, above: b)
        #expect(root.sublayers?.map(ObjectIdentifier.init) == [c, b, a].map(ObjectIdentifier.init))
        let d = CALayer()
        root.replaceSublayer(b, with: d)
        #expect(root.sublayers?.map(ObjectIdentifier.init) == [c, d, a].map(ObjectIdentifier.init))
        #expect(b.superlayer == nil && d.superlayer === root)
        let other = CALayer()
        other.addSublayer(c)
        #expect(root.sublayers?.count == 2 && c.superlayer === other)
    }

    @Test func aChangeAnywhereTellsTheRootsOwner() {
        let root = CALayer()
        let child = CALayer()
        root.addSublayer(child)
        var told = 0
        root._onChange = { told += 1 }
        child.backgroundColor = red
        let shape = CAShapeLayer()
        child.addSublayer(shape)
        shape.lineWidth = 3
        #expect(told == 3)
    }

    // MARK: Drawing

    @Test func aLayerIsDrawnWhereItIsInItsSuperlayer() {
        let root = CALayer()
        root.bounds = CGRect(x: 0, y: 0, width: 100, height: 50)
        let child = CALayer()
        child.frame = CGRect(x: 10, y: 10, width: 20, height: 20)
        child.backgroundColor = red
        root.addSublayer(child)
        #expect(near(drawn(root).fills[0].0, CGRect(x: 10, y: 10, width: 20, height: 20)))
        #expect(drawn(root).fills[0].1 == .solid(redBits))
        root.isGeometryFlipped = true
        #expect(near(drawn(root).fills[0].0, CGRect(x: 10, y: 10, width: 20, height: 20)))
        #expect(near(drawn(held(root)).fills[0].0, CGRect(x: 10, y: 20, width: 20, height: 20)))
        child.isHidden = true
        #expect(drawn(root).isEmpty)
        child.isHidden = false
        child.opacity = 0
        #expect(drawn(root).isEmpty)
    }

    @Test func aLayerHalfSeenIsOneGroupAtThatOpacity() {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 10, height: 10)
        layer.backgroundColor = red
        layer.opacity = 0.5
        let list = drawn(layer)
        #expect(list.first == .pushOpacity(0.5))
        #expect(list.last == .popOpacity)
        #expect(list.fills.first?.1 == .solid(redBits))
    }

    @Test func backgroundThenSublayersClippedThenTheBorderOverThem() {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
        layer.backgroundColor = blue
        layer.borderColor = red
        layer.borderWidth = 2
        layer.cornerRadius = 8
        layer.masksToBounds = true
        let child = CALayer()
        child.frame = CGRect(x: 30, y: 30, width: 20, height: 20)
        child.backgroundColor = red
        layer.addSublayer(child)
        let list = drawn(layer)
        guard list.count == 5, case .fill(let background, .solid(blueBits)) = list[0], case .clip(let clip) = list[1],
            case .fill(_, .solid(redBits)) = list[2], list[3] == .unclip,
            case .stroke(let border, let width, _, _, .solid(redBits)) = list[4]
        else {
            Issue.record("drawn: \(list)")
            return
        }
        #expect(near(background.box, CGRect(x: 0, y: 0, width: 40, height: 40)))
        #expect(background.verbs.contains { $0.0 == 3 })
        #expect(near(clip.box, background.box))
        #expect(near(border.box, CGRect(x: 1, y: 1, width: 38, height: 38)) && width == 2)
    }

    @Test func aRoundedMaskingLayerClipsItsContentsAndItsSublayersAtTheCorner() throws {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 300)
        layer.cornerRadius = 40
        layer.masksToBounds = true
        layer.contents = CGImage(
            width: 1, height: 1, bytesPerRow: 4,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), colorSpace: nil,
            pixels: [255, 0, 0, 255])
        let child = CALayer()
        child.frame = layer.bounds
        child.backgroundColor = red
        layer.addSublayer(child)
        for (curve, reach) in [(CALayerCornerCurve.circular, Float(40)), (.continuous, 61.146_594)] {
            layer.cornerCurve = curve
            let list = drawn(layer)
            // (the picture and the sublayer's fill both between the one clip and its end)
            guard case .clip(let clip) = list.first, list.last == .unclip, list.filter({ $0 == .unclip }).count == 1,
                list.images.count == 1, list.fills.map(\.1) == [.solid(redBits)]
            else {
                Issue.record("drawn: \(list)")
                return
            }
            #expect(near(clip.box, layer.bounds))
            // (the outline leaves the top edge that far from the corner, and nothing is at the corner itself)
            let ends = clip.verbs.compactMap { verb in
                verb.1.count >= 2 ? (x: verb.1[verb.1.count - 2], y: verb.1[verb.1.count - 1]) : nil
            }
            let onTop = ends.filter { $0.y == 0 }.map { min($0.x, 200 - $0.x) }
            #expect(abs((onTop.min() ?? 0) - reach) < 0.01)
            let points = clip.verbs.flatMap { verb in
                stride(from: 0, to: verb.1.count, by: 2).map { (verb.1[$0], verb.1[$0 + 1]) }
            }
            #expect(!points.contains { $0.0 < 11 && $0.1 < 11 })
        }
    }

    /// The clip of a square layer, `side` wide, with continuous corners of `radius`, and its border 4 wide.
    private func outlines(side: CGFloat, radius: CGFloat) -> (clip: Drawn.Shape, border: Drawn.Shape)? {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        layer.borderWidth = 4
        let list = drawn(layer)
        let clips = list.compactMap { if case .clip(let shape) = $0 { shape } else { nil } }
        guard let clip = clips.first, let border = list.strokes.first?.0 else { return nil }
        return (clip, border)
    }

    /// How far from its box's left the outline leaves the top edge (y 0, or the border's inset).
    private func reach(_ shape: Drawn.Shape) -> Float {
        let ends = shape.verbs.filter { $0.1.count >= 2 }.map { (x: $0.1[$0.1.count - 2], y: $0.1[$0.1.count - 1]) }
        let box = shape.box
        let onTop = ends.filter { $0.y == Float(box.minY) }.map { min($0.x - Float(box.minX), Float(box.maxX) - $0.x) }
        return onTop.min() ?? -1
    }

    @Test func aContinuousCornerIsAppleSCurveWhereThereIsRoomAndCircularElsewhere() throws {
        // (at 45 degrees the curve is 0.29150672 radii in from each edge; the middle of the second of three pieces)
        let roomy = try #require(outlines(side: 200, radius: 40))
        let cubics = roomy.clip.verbs.indices.filter { roomy.clip.verbs[$0].0 == 3 }
        #expect(cubics.count == 12)
        let from = roomy.clip.verbs[cubics[1] - 1].1.suffix(2).map { $0 }
        let piece = roomy.clip.verbs[cubics[1]].1
        let middle = (0..<2).map { (from[$0] + 3 * piece[$0] + 3 * piece[$0 + 2] + piece[$0 + 4]) / 8 }
        #expect(abs(min(middle[0], 200 - middle[0]) - 11.6603) < 0.001)
        #expect(abs(min(middle[1], 200 - middle[1]) - 11.6603) < 0.001)

        // (1.52866483 x 40 = 61.147: half a side of 62 has room for it, 61 has not)
        for (side, fits) in [(CGFloat(124), true), (CGFloat(122), false)] {
            let made = try #require(outlines(side: side, radius: 40))
            #expect(abs(reach(made.clip) - (fits ? 61.1466 : 40)) < 0.001, "side \(side)")
            // (the border, 2 in, takes the fill's curve: at side 122 its own box has room, 58.1 of 59, the fill's not)
            #expect(abs(reach(made.border) - (fits ? 58.0892 : 38)) < 0.001, "border, side \(side)")
        }
    }

    @Test func aShadowFallsBelowInAYUpSpaceAndBlursByHalfItsRadius() {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 10, height: 10)
        layer.backgroundColor = red
        layer.shadowOpacity = 0.5
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: -5)
        guard case .shadow(let shape, let sigma, let dx, let dy, let colour) = drawn(layer).first else {
            Issue.record("no shadow first")
            return
        }
        #expect(near(shape.box, CGRect(x: 0, y: 0, width: 10, height: 10)))
        #expect(sigma == 12 && dx == 0 && dy == 5)
        #expect(colour == 0x0000_0080)
        // (as dark as what casts it: a background at half casts half as dark)
        layer.backgroundColor = red.copy(alpha: 0.5)
        guard case .shadow(_, _, _, _, 0x0000_0040) = drawn(layer).first else {
            Issue.record("not at a quarter: \(drawn(layer))")
            return
        }
        // (clipped to its bounds, a layer casts none)
        layer.masksToBounds = true
        #expect(!drawn(layer).contains { if case .shadow = $0 { true } else { false } })
    }

    @Test func aShadowIsCastByWhatTheLayerDraws() {
        // (a layer with nothing of its own casts its sublayer's shadow; a stroke casts one along itself)
        let container = CALayer()
        container.bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
        container.shadowOpacity = 1
        let ring = CAShapeLayer()
        ring.frame = container.bounds
        ring.path = CGPath(ellipseIn: CGRect(x: 10, y: 10, width: 20, height: 20), transform: nil)
        ring.fillColor = nil
        ring.strokeColor = red
        ring.lineWidth = 2
        container.addSublayer(ring)
        let shadows = drawn(container).compactMap { if case .shadow(let s, _, _, _, _) = $0 { s } else { nil } }
        #expect(shadows.count == 1)
        #expect(shadows.first.map { near($0.box, CGRect(x: 9, y: 9, width: 22, height: 22)) } == true)
    }

    @Test func onlyTheCornersAskedForAreRounded() {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
        layer.backgroundColor = red
        layer.cornerRadius = 10
        layer.maskedCorners = [.layerMaxXMaxYCorner]
        guard case .fill(let shape, _) = drawn(layer).first else {
            Issue.record("no fill")
            return
        }
        #expect(shape.verbs.filter { $0.0 == 3 }.count == 1)
    }

    @Test func aFlippedLayerDrawsItsOwnShapeFromItsTop() {
        let shape = CAShapeLayer()
        shape.bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
        shape.path = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
        shape.isGeometryFlipped = true
        #expect(near(drawn(held(shape)).fills[0].0, CGRect(x: 0, y: 30, width: 10, height: 10)))
    }

    @Test func aMaskClipsToItsShape() {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
        layer.backgroundColor = red
        let mask = CAShapeLayer()
        mask.frame = CGRect(x: 10, y: 0, width: 10, height: 10)
        mask.path = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
        layer.mask = mask
        let list = drawn(layer)
        guard case .clip(let clip) = list.first else {
            Issue.record("drawn: \(list)")
            return
        }
        #expect(near(clip.box, CGRect(x: 10, y: 0, width: 10, height: 10)))
        #expect(list.last == .unclip)
    }

    // MARK: Shape layers

    @Test func aShapeIsFilledByItsRuleAndStrokedDashedWithItsCap() {
        let shape = CAShapeLayer()
        let path = CGMutablePath()
        path.addRect(CGRect(x: 0, y: 0, width: 40, height: 40))
        path.addRect(CGRect(x: 10, y: 10, width: 20, height: 20))
        shape.path = path
        shape.fillRule = .evenOdd
        shape.fillColor = blue
        shape.strokeColor = red
        shape.lineWidth = 2
        shape.lineCap = .round
        shape.lineDashPattern = [4, 3]
        let list = drawn(shape)
        guard case .fill(let fill, .solid(blueBits)) = list[0],
            case .stroke(let line, 2, 1, 0, .solid(redBits)) = list[1]
        else {
            Issue.record("drawn: \(list)")
            return
        }
        #expect(fill.evenOdd)
        // (160 + 80 long, dashes 7 apart: about 35 of them)
        #expect((33...36).contains(line.moves))
        shape.lineDashPattern = nil
        #expect(drawn(shape).strokes.first?.0.moves == 2)
    }

    @Test func aShapeStrokedFromStartToEndIsThatPartOfItsLength() {
        let shape = CAShapeLayer()
        let path = CGMutablePath()
        path.addLines(between: [.zero, CGPoint(x: 100, y: 0)])
        shape.path = path
        shape.fillColor = nil
        shape.strokeColor = red
        shape.strokeStart = 0.25
        shape.strokeEnd = 0.5
        #expect(near(drawn(shape).strokes[0].0.box, CGRect(x: 25, y: 0, width: 25, height: 0)))
        shape.strokeEnd = 0.25
        #expect(drawn(shape).isEmpty)
    }

    // MARK: Text layers

    /// Every character 10 wide; a line 20 high, its baseline 15 down.
    private func withMeasure<T>(_ body: () throws -> T) rethrows -> T {
        _CGText.install(width: { text, _, _, _, _ in Double(text.count) * 10 }, line: { _, _, _, _ in (15, 20) })
        defer { _CGText.install(width: nil, line: nil) }
        return try body()
    }

    @Test func wordsStartAtTheTopAlignedAsAsked() {
        withMeasure {
            let text = CATextLayer()
            text.frame = CGRect(x: 0, y: 0, width: 100, height: 40)
            text.string = "Hello"
            text.fontSize = 12
            // (y down here, as a flipped superlayer's would be: the first line's baseline 15 below the top)
            #expect(drawn(text).texts.map(\.words) == ["Hello"])
            #expect(drawn(text).texts.first?.baseline == 15 && drawn(text).texts.first?.x == 0)
            text.alignmentMode = .center
            #expect(drawn(text).texts.first?.x == 25)
            text.alignmentMode = .right
            #expect(drawn(text).texts.first?.x == 50)
            guard
                case .text(_, _, 12, 0xFFFF_FFFF, "", "Hello") = drawn(text).first(where: {
                    if case .text = $0 { true } else { false }
                })
            else {
                Issue.record("not white Hello at 12")
                return
            }
        }
    }

    @Test func wordsAreWrappedOrCutToTheBounds() {
        withMeasure {
            let text = CATextLayer()
            text.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
            text.string = "one two three four"
            text.isWrapped = true
            #expect(text.lines() == ["one two", "three four"])
            #expect(drawn(text).texts.map(\.baseline) == [15, 35])
            text.isWrapped = false
            text.truncationMode = .end
            #expect(text.lines() == ["one two t…"])
            text.truncationMode = .middle
            #expect(text.lines() == ["one t…four"])
            text.truncationMode = .start
            #expect(text.lines() == ["…hree four"])
            // (a cut after a space drops it, as on the Mac: "one two…")
            text.string = "one two three four five"
            text.frame = CGRect(x: 0, y: 0, width: 90, height: 20)
            text.truncationMode = .end
            #expect(text.lines() == ["one two…"])
        }
    }

    @Test func inAYUpSpaceWordsStartAtTheTopAndReadUpright() {
        withMeasure {
            let text = CATextLayer()
            text.frame = CGRect(x: 0, y: 0, width: 100, height: 40)
            text.string = "Hi"
            let context = CGContext()
            // (y up, as a window's unflipped view: 40 high)
            context.concatenate((1, 0, 0, -1, 0, 40))
            text.render(in: context)
            let list = Drawn.read(context.painter.bytes)
            // (its baseline 15 below the top, y = 40: 25; drawn through a transform that does not turn it over)
            guard case .pushTransform(let m) = list.first, let words = list.texts.first else {
                Issue.record("drawn: \(list)")
                return
            }
            #expect(words.baseline == 25)
            #expect(m[3] > 0)
            #expect(Float(m[3]) * words.baseline + m[5] == 15)
        }
    }

    // MARK: Gradient layers

    @Test func aGradientRunsBetweenItsUnitPointsClippedToTheBounds() {
        let gradient = CAGradientLayer()
        gradient.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
        gradient.colors = [red, blue]
        let list = drawn(gradient)
        guard case .clip = list.first, case .fill(_, .linear(let from, let to, 2)) = list[1] else {
            Issue.record("drawn: \(list)")
            return
        }
        #expect(from == CGPoint(x: 50, y: 0) && to == CGPoint(x: 50, y: 50))
        gradient.type = .radial
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        guard case .fill(_, .radial(let centre, 50, 2)) = drawn(gradient)[1] else {
            Issue.record("not radial")
            return
        }
        #expect(centre == CGPoint(x: 50, y: 25))
    }

    // MARK: Transactions

    @Test func transactionsNestAndRunTheirCompletionsAtTheOutermostEnd() {
        var ran: [String] = []
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { ran.append("outer") }
        CATransaction.begin()
        #expect(CATransaction.disableActions())
        CATransaction.setCompletionBlock { ran.append("inner") }
        CATransaction.commit()
        #expect(ran.isEmpty)
        CATransaction.commit()
        #expect(ran == ["inner", "outer"])
        #expect(!CATransaction.disableActions())
        #expect(CATransaction.animationDuration() == 0.25)
        let before = CACurrentMediaTime()
        #expect(CACurrentMediaTime() >= before && before > 0)
    }

    // MARK: Paths

    @Test func pathsAreDashedTestedAndTrimmed() {
        let line = CGMutablePath()
        line.addLines(between: [.zero, CGPoint(x: 10, y: 0)])
        let dashed = line.copy(dashingWithPhase: 1, lengths: [2, 2])
        // (from 1 into the pattern: on 0 to 1, 3 to 5, 7 to 9)
        let pieces = dashed.polylines().map { $0.points.map(\.x) }
        #expect(pieces == [[0, 1], [3, 5], [7, 9]])
        let ring = CGMutablePath()
        ring.addRect(CGRect(x: 0, y: 0, width: 10, height: 10))
        ring.addRect(CGRect(x: 2, y: 2, width: 6, height: 6))
        #expect(ring.contains(CGPoint(x: 5, y: 5)))
        #expect(!ring.contains(CGPoint(x: 5, y: 5), using: .evenOdd))
        #expect(ring.contains(CGPoint(x: 1, y: 5), using: .evenOdd))
        #expect(!ring.contains(CGPoint(x: 11, y: 5)))
    }
}
