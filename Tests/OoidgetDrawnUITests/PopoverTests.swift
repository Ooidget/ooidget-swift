import Foundation
import Testing

@testable import OoidgetAppKit
@testable import OoidgetDrawnUI

@MainActor private final class Seen {
    var appeared = 0
    var presses = 0
}

private struct Panel: View {
    let seen: Seen
    var body: some View {
        Button("In it") { seen.presses += 1 }
            .frame(width: 100, height: 40)
            .onAppear { seen.appeared += 1 }
    }
}

private final class Under: NSView {
    var downs = 0
    override var isFlipped: Bool { true }
    override func mouseDown(with event: NSEvent) { downs += 1 }
}

@Suite @MainActor struct PopoverTests {
    private func window() throws -> (NSWindow, Under) {
        _ = try Driven<Text>.application()
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 300), styleMask: [], backing: .buffered, defer: false)
        let under = Under(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        window.contentView = under
        return (window, under)
    }

    private func click(_ window: NSWindow, _ x: CGFloat, _ yFromTop: CGFloat) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(
                NSEvent(
                    _type: type, window: window, location: CGPoint(x: x, y: 300 - yFromTop), modifiers: [],
                    timestamp: 0))
        }
    }

    @Test func aPopoverIsDrawnTakesThePointerAndClosesFromOutside() throws {
        let (window, under) = try window()
        let seen = Seen()
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: Panel(seen: seen))
        let plain = window._display()
        popover.show(relativeTo: CGRect(x: 200, y: 20, width: 1, height: 1), of: under, preferredEdge: .maxY)
        #expect(popover.isShown && window._hasPopover)
        #expect(window._display().count > plain.count)
        // (what appearing starts runs, though the view was measured before it was shown)
        #expect(seen.appeared == 1)
        // (below the anchor: the panel's middle)
        click(window, 200, 49)
        #expect(seen.presses == 1 && under.downs == 0 && popover.isShown)
        click(window, 20, 280)
        #expect(!popover.isShown && !window._hasPopover && under.downs == 0)
        click(window, 20, 280)
        #expect(under.downs == 1)
    }

    @Test func aPanelStaysInTheWindowAndTurnsToTheOtherSide() {
        let room = CGSize(width: 400, height: 300)
        let anchor = CGRect(x: 390, y: 290, width: 1, height: 1)
        let box = NSPopover.place(
            CGSize(width: 100, height: 40), by: anchor, edge: .maxY, flipped: true, in: room)
        #expect(box.maxX <= 392 && box.maxY <= 290 && box.minY >= 0)
    }

    private func escape(_ window: NSWindow) {
        window.sendEvent(
            NSEvent(_type: .keyDown, window: window, location: .zero, modifiers: [], timestamp: 0)
                ._typed(keyCode: 53, characters: "\u{1b}"))
    }

    @Test func aShownPopoverStaysThoughLetGoAndEscapeAndTheWindowCloseIt() throws {
        let (window, under) = try window()
        func shown() -> NSPopover {
            let popover = NSPopover()
            popover.behavior = .transient
            popover.contentViewController = NSHostingController(rootView: Panel(seen: Seen()))
            popover.show(relativeTo: CGRect(x: 200, y: 20, width: 1, height: 1), of: under, preferredEdge: .maxY)
            return popover
        }
        _ = shown()
        #expect(window._hasPopover)
        click(window, 20, 280)
        #expect(!window._hasPopover)
        let second = shown()
        escape(window)
        #expect(!second.isShown && !window._hasPopover)
        let third = shown()
        window.close()
        #expect(!third.isShown)
    }

    /// Asking a shown view its size leaves its state, and what it has started, as they were.
    @Test func measuringAShownViewChangesNothingOfIt() throws {
        _ = try Driven<Text>.application()
        let seen = Seen()
        let view = try Driven(Panel(seen: seen))
        _ = view.frame
        #expect(seen.appeared == 1)
        let asked = view.host.idealSize()
        _ = view.frame
        #expect(asked.width > 0 && seen.appeared == 1)
    }
}
