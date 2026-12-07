import Foundation
import Testing

@testable import OoidgetAppKit

@MainActor @Suite(.serialized) struct WindowingTests {
    @Test func aPanelKeepsTheFrameItIsGivenAndShowsAndHidesWithItsOrders() {
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200))
        panel.isFloatingPanel = true
        panel.setFrame(CGRect(x: 40, y: 50, width: 320, height: 240), display: true)
        #expect(panel.frame == CGRect(x: 40, y: 50, width: 320, height: 240))
        #expect(
            panel.frameRect(forContentRect: CGRect(x: 0, y: 0, width: 10, height: 20)).size
                == CGSize(width: 10, height: 20))
        panel.setFrameTopLeftPoint(CGPoint(x: 100, y: 500))
        #expect(panel.frame.origin == CGPoint(x: 100, y: 260))
        let content = NSView(frame: .zero)
        panel.contentView = content
        // (the content fills the window from its own corner, wherever the window is)
        #expect(content.frame == CGRect(x: 0, y: 0, width: 320, height: 240))
        panel.orderOut(nil)
        #expect(!panel.isVisible)
        panel.orderFront(nil)
        #expect(panel.isVisible)
        panel.saveFrame(usingName: "test-frame")
        panel.setFrame(CGRect(x: 0, y: 0, width: 50, height: 50), display: false)
        #expect(panel.setFrameUsingName("test-frame") && panel.frame.size == CGSize(width: 320, height: 240))
        #expect(!panel.setFrameUsingName("never-saved"))
    }

    @Test func aViewControllerLoadsItsViewOnceAndKeepsItsChildren() {
        final class Loaded: NSViewController {
            var loads = 0
            override func loadView() { view = NSView(frame: CGRect(x: 0, y: 0, width: 5, height: 5)) }
            override func viewDidLoad() { loads += 1 }
        }
        let parent = Loaded()
        let child = Loaded()
        #expect(!parent.isViewLoaded)
        _ = parent.view
        _ = parent.view
        #expect(parent.loads == 1 && parent.isViewLoaded)
        parent.addChild(child)
        #expect(parent.children.count == 1 && child.parent === parent)
        child.removeFromParent()
        #expect(parent.children.isEmpty && child.parent == nil)
    }

    @Test func constraintsAndPrioritiesHoldTheirValuesAndScreensHaveASize() {
        let constraint = NSLayoutConstraint(constant: 12)
        constraint.priority = NSLayoutConstraint.Priority(490)
        NSLayoutConstraint.activate([constraint])
        #expect(constraint.isActive && constraint.priority.rawValue == 490 && constraint.priority > .defaultLow)
        #expect(NSScreen.main?.visibleFrame.width ?? 0 > 0 && NSScreen.main?.backingScaleFactor ?? 0 >= 1)
    }
}
