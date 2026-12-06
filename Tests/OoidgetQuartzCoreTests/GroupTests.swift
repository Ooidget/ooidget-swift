import Foundation
import Testing

@testable import OoidgetCoreGraphics

/// The groups a context opens are closed in the list, each with its own command, however the caller leaves them.
@Suite(.serialized) struct GroupTests {
    /// Every push closed by its own pop, last first, and nothing left open.
    private func balanced(_ list: [Drawn]) -> Bool {
        var open: [String] = []
        for command in list {
            switch command {
            case .clip: open.append("clip")
            case .pushOpacity: open.append("opacity")
            case .pushTransform: open.append("transform")
            case .unclip: guard open.popLast() == "clip" else { return false }
            case .popOpacity: guard open.popLast() == "opacity" else { return false }
            case .popTransform: guard open.popLast() == "transform" else { return false }
            default: break
            }
        }
        return open.isEmpty
    }

    private func fill(_ context: CGContext) {
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
    }

    @Test func aLayerLeftOpenUnderAClipIsClosedInOrder() {
        let context = CGContext()
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: 0, width: 10, height: 10))
        context.setAlpha(0.5)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        fill(context)
        // (never ended: the state restored closes it, then the clip)
        context.restoreGState()
        context.restoreGState()
        let list = Drawn.read(context.painter.bytes)
        #expect(balanced(list) && list.contains(.popOpacity))
        let finished = CGContext()
        finished.beginTransparencyLayer(auxiliaryInfo: nil)
        fill(finished)
        finished.finish()
        #expect(balanced(Drawn.read(finished.painter.bytes)))
    }

    @Test func endingALayerRestoresWhatWasSavedInItAndNoMore() {
        let context = CGContext()
        context.setAlpha(0.5)
        context.saveGState()
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: 0, width: 10, height: 10))
        fill(context)
        context.endTransparencyLayer()
        // (the caller's own save is still there, its alpha as it was)
        #expect(context.depth == 1 && context._alpha == 0.5)
        context.endTransparencyLayer()
        #expect(context.depth == 1)
        context.restoreGState()
        #expect(balanced(Drawn.read(context.painter.bytes)))
    }

    @Test func aBitmapDrawsALayerWholeAsItEnds() throws {
        final class Count: @unchecked Sendable { var lists: [[UInt8]] = [] }
        let count = Count()
        _CGRasterizer.draw = { list, _, _, _, _, _, _, _ in
            count.lists.append(list)
            return true
        }
        defer { _CGRasterizer.draw = nil }
        var pixels = [UInt8](repeating: 0, count: 4 * 4 * 4)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try #require(
                CGContext(
                    data: buffer.baseAddress, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setAlpha(0.5)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            fill(context)
            fill(context)
            #expect(count.lists.isEmpty)
            context.endTransparencyLayer()
            #expect(count.lists.count == 1)
            let drawn = Drawn.read(count.lists.first ?? [])
            #expect(balanced(drawn) && drawn.fills.count == 2)
        }
    }

    @Test func aStrokeCastsAShadowAlongIt() {
        let context = CGContext()
        context.setShadow(offset: .zero, blur: 4, color: CGColor(gray: 0, alpha: 1))
        context.setStrokeColor(CGColor(gray: 0, alpha: 1))
        context.setLineWidth(2)
        context.move(to: .zero)
        context.addLine(to: CGPoint(x: 10, y: 0))
        context.strokePath()
        guard case .shadow(let shape, _, _, _, _) = Drawn.read(context.painter.bytes).first else {
            Issue.record("no shadow")
            return
        }
        #expect(shape.box == CGRect(x: 0, y: -1, width: 10, height: 2))
    }

    @Test func aDashOfNoLengthIsADot() {
        let line = CGMutablePath()
        line.addLines(between: [.zero, CGPoint(x: 8, y: 0)])
        let dots = line.copy(dashingWithPhase: 0, lengths: [0, 4]).polylines()
        #expect(dots.map { $0.points.map(\.x) } == [[0, 0], [4, 4], [8, 8]])
    }
}
