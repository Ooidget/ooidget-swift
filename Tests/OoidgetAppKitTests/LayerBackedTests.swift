import Foundation
import Testing

@testable import OoidgetAppKit
@testable import OoidgetCoreGraphics
@testable import OoidgetQuartzCore

/// A view that fills its bounds' lower half in its own space, so its own drawing is seen.
private final class Painted: NSView {
    var flipped = false
    override var isFlipped: Bool { flipped }
    override func draw(_ dirtyRect: CGRect) {
        NSColor(srgbRed: 0, green: 1, blue: 0, alpha: 1).setFill()
        NSBezierPath(rect: CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height / 2)).fill()
    }
}

@MainActor @Suite struct LayerBackedTests {
    @Test func aLayerBackedViewIsDrawnAsItsLayerWithItsOwnDrawingInIt() {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100))
        defer { window.close() }
        let view = Painted(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
        view.wantsLayer = true
        let layer = try! #require(view.layer)
        layer.backgroundColor = CGColor(red: 1, green: 0, blue: 0, alpha: 1)
        let sublayer = CALayer()
        sublayer.frame = CGRect(x: 10, y: 10, width: 20, height: 20)
        sublayer.backgroundColor = CGColor(red: 0, green: 0, blue: 1, alpha: 1)
        layer.addSublayer(sublayer)
        window.contentView = view
        // (the window y down: an unflipped view's lower half is its rows 50 to 100, a sublayer at y 10 is at 70 to 90)
        var fills = Drawn.read(window._display()).fills
        #expect(fills.map(\.1) == [.solid(0xFF00_00FF), .solid(0x00FF_00FF), .solid(0x0000_FFFF)])
        #expect(
            fills.map(\.0) == [
                CGRect(x: 0, y: 0, width: 200, height: 100), CGRect(x: 0, y: 50, width: 200, height: 50),
                CGRect(x: 10, y: 70, width: 20, height: 20),
            ])
        // (a flipped view's layer places its sublayers from the top, and its own drawing is in its own space)
        view.flipped = true
        fills = Drawn.read(window._display()).fills
        #expect(
            fills.map(\.0) == [
                CGRect(x: 0, y: 0, width: 200, height: 100), CGRect(x: 0, y: 0, width: 200, height: 50),
                CGRect(x: 10, y: 10, width: 20, height: 20),
            ])
        #expect(layer.bounds == view.bounds && layer.isGeometryFlipped)
    }

    @Test(arguments: [false, true])
    func aMaskingLayersRoundedBoundsClipTheViewsSubviewsToo(flipped: Bool) throws {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100))
        defer { window.close() }
        let view = Painted(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
        view.flipped = flipped
        view.wantsLayer = true
        let layer = try #require(view.layer)
        layer.cornerRadius = 40
        layer.maskedCorners = [.layerMinXMinYCorner]
        layer.masksToBounds = true
        let child = Painted(frame: view.bounds)
        view.addSubview(child)
        window.contentView = view
        let list = Drawn.read(window._display())
        // (the clip round the subview's drawing is the last one opened: one corner of it rounded, at the layer's min y,
        //  which is the window's bottom unless the view is flipped)
        let clip = try #require(
            list.compactMap { if case .clip(let shape) = $0 { shape } else { nil } }.last)
        #expect(clip.box == CGRect(x: 0, y: 0, width: 200, height: 100))
        let points = clip.verbs.flatMap { verb in
            stride(from: 0, to: verb.1.count, by: 2).map { CGPoint(x: Double(verb.1[$0]), y: Double(verb.1[$0 + 1])) }
        }
        let rounded = CGPoint(x: 0, y: flipped ? 0 : 100)
        #expect(!points.contains(rounded))
        #expect(points.contains(CGPoint(x: 0, y: flipped ? 100 : 0)))
        #expect(list.last == .unclip)
    }

    /// (the tests' main actor is not on the main thread here: a layer's change reaches its view a turn later, as one
    ///  made on another thread does in an app)
    private func settle() async { for _ in 0..<20 { await Task.yield() } }

    @Test func aLayersChangeMarksItsViewAndDrawingItDoesNot() async {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 50, height: 50))
        defer { window.close() }
        let view = Updating(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        view.wantsLayer = true
        window.contentView = view
        _ = window._display()
        await settle()
        #expect(!view.needsDisplay)
        let shape = CAShapeLayer()
        view.layer?.addSublayer(shape)
        await settle()
        #expect(view.needsDisplay)
        _ = window._display()
        await settle()
        // (what the view changes in its layer as it draws is drawn in that frame: it asks for no other)
        #expect(!view.needsDisplay && view.updates == 2)
        shape.lineWidth = 4
        await settle()
        #expect(view.needsDisplay)
        // (a layer given by the view is kept)
        let hosted = CALayer()
        view.layer = hosted
        #expect(view.layer === hosted && view.wantsLayer)
    }
}

/// A view that sets its layer up as it is drawn, as Tango's canvas does.
private final class Updating: NSView {
    var updates = 0
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        updates += 1
        layer?.backgroundColor = CGColor(gray: CGFloat(updates % 2), alpha: 1)
    }
}
