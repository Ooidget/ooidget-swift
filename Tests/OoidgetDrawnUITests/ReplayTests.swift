import Foundation
import OoidgetAppKit
import Testing

@testable import OoidgetDrawnUI

private final class Square: NSView {
    var color = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1) { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: CGRect) {
        color.setFill()
        bounds.fill()
    }
}

private struct Held: NSViewRepresentable {
    let view: Square
    func makeNSView(context: NSViewRepresentableContext<Held>) -> Square { view }
    func updateNSView(_ nsView: Square, context: NSViewRepresentableContext<Held>) {}
}

@MainActor private final class Counter { var bodies = 0 }

private struct Around: View {
    let square: Square
    let counter: Counter
    let words: String
    var body: some View {
        counter.bodies += 1
        return VStack {
            Text(words)
            Held(view: square).frame(width: 40, height: 40)
        }
    }
}

@Suite @MainActor struct ReplayTests {
    /// A window drawn again for an AppKit view's change shows it, without building the SwiftUI view again; a change of
    /// the SwiftUI view's own builds it.
    @Test func anAppKitViewsChangeIsDrawnIntoTheFrameKept() throws {
        _ = try Driven<Text>.application()
        let square = Square()
        let counter = Counter()
        let hosting = NSHostingView(rootView: Around(square: square, counter: counter, words: "a"))
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 200, height: 120), styleMask: [], backing: .buffered, defer: false)
        window.contentView = hosting
        _ = window._display()
        let first = window._display()
        let built = counter.bodies
        square.color = NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
        let second = window._display()
        #expect(second != first && second.count == first.count)
        #expect(counter.bodies == built)
        hosting.rootView = Around(square: square, counter: counter, words: "something longer")
        let third = window._display()
        #expect(counter.bodies > built && third != second)
    }

    /// In a faded container the fade stays round the AppKit view when only that is drawn again.
    @Test func anAppKitViewDrawnAgainKeepsTheFadeRoundIt() throws {
        _ = try Driven<Text>.application()
        let square = Square()
        let counter = Counter()
        let hosting = NSHostingView(rootView: Around(square: square, counter: counter, words: "a").opacity(0.5))
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 200, height: 120), styleMask: [], backing: .buffered, defer: false)
        window.contentView = hosting
        _ = window._display()
        let first = window._display()
        let built = counter.bodies
        square.color = NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
        let second = window._display()
        #expect(second != first && counter.bodies == built)
        for bytes in [first, second] {
            let list = Drawn.read(bytes)
            #expect(list.contains(.pushOpacity(0.5)))
            #expect(list.filter { $0 == .popOpacity }.count == list.filter { $0 == .pushOpacity(0.5) }.count)
        }
    }

    /// Taken out of its window and put back, the view is built again, so that what appearing starts is started again.
    @Test func aViewPutBackIsBuiltAgain() throws {
        _ = try Driven<Text>.application()
        let counter = Counter()
        let hosting = NSHostingView(rootView: Around(square: Square(), counter: counter, words: "a"))
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 200, height: 120), styleMask: [], backing: .buffered, defer: false)
        let holder = NSView(frame: CGRect(x: 0, y: 0, width: 200, height: 120))
        window.contentView = holder
        hosting.frame = holder.bounds
        holder.addSubview(hosting)
        _ = window._display()
        _ = window._display()
        let built = counter.bodies
        hosting.removeFromSuperview()
        holder.addSubview(hosting)
        _ = window._display()
        #expect(counter.bodies > built)
    }
}
