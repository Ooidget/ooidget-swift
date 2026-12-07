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

@MainActor @Suite(.serialized) struct SplitViewTests {
    private func panes() -> (NSSplitViewController, [NSSplitViewItem], [NSLayoutConstraint?]) {
        let controller = NSSplitViewController(nibName: nil, bundle: nil)
        controller.splitView.isVertical = true
        controller.splitView.dividerStyle = .thin
        var items: [NSSplitViewItem] = []
        var keeps: [NSLayoutConstraint?] = []
        for index in 0..<3 {
            let item = NSSplitViewItem(viewController: NSViewController())
            item.minimumThickness = 100
            item.holdingPriority = NSLayoutConstraint.Priority(Float(250 + index * 10))
            controller.addSplitViewItem(item)
            items.append(item)
            if index == 0 {
                keeps.append(nil)
            } else {
                let keep = item.viewController.view.widthAnchor.constraint(equalToConstant: 200)
                keep.isActive = true
                keeps.append(keep)
            }
        }
        return (controller, items, keeps)
    }

    @Test func theFirstPaneTakesWhatTheKeptWidthsLeaveAndACollapsedPaneGivesItsBack() {
        let (controller, items, keeps) = panes()
        controller.view.frame = CGRect(x: 0, y: 0, width: 1000, height: 300)
        controller.view.layoutSubtreeIfNeeded()
        let widths = { items.map { $0.viewController.view.frame.width } }
        // (two dividers of a point each)
        #expect(widths() == [598, 200, 200])
        keeps[1]?.constant = 300
        controller.view.layoutSubtreeIfNeeded()
        #expect(widths() == [498, 300, 200])
        items[2].isCollapsed = true
        controller.view.layoutSubtreeIfNeeded()
        #expect(widths()[0] == 699 && items[2].viewController.view.isHidden)
        #expect(items[1].viewController.view.frame.minX == 700)
        items[2].isCollapsed = false
        // (a narrow window: the panes held least give up width, to their minimum)
        controller.view.frame = CGRect(x: 0, y: 0, width: 450, height: 300)
        controller.view.layoutSubtreeIfNeeded()
        #expect(widths().reduce(0, +) + 2 <= 450 + 0.01 && widths().allSatisfy { $0 >= 100 })
    }

    @Test func aViewControllerHearsItsViewJoinAndLeaveAWindow() {
        final class Heard: NSViewController {
            var log: [String] = []
            override func viewDidAppear() { log.append("appear") }
            override func viewDidDisappear() { log.append("disappear") }
        }
        let controller = Heard()
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100))
        window.contentView = controller.view
        window.contentView = nil
        #expect(controller.log == ["appear", "disappear"])
    }
}

@MainActor @Suite(.serialized) struct DisplayLinkTests {
    private final class Stepper: NSObject, SelectorDispatching {
        var steps = 0
        var last: CADisplayLink?
        func _perform(_ selector: Selector, with argument: Any?) -> Bool {
            guard selector.name == "step:" else { return false }
            steps += 1
            last = argument as? CADisplayLink
            return true
        }
        func _responds(to selector: Selector) -> Bool { selector.name == "step:" }
    }

    @Test func aLinkTicksWithItsTargetUntilPausedOrInvalidated() {
        var tick: (@MainActor () -> Void)?
        var running = 0
        _Desktop.scheduleFrames = { _, handler in
            tick = handler
            running += 1
            return { running -= 1 }
        }
        defer { _Desktop.scheduleFrames = nil }
        let target = Stepper()
        let link = NSView(frame: .zero).displayLink(target: target, selector: Selector("step:"))
        #expect(running == 0)
        link.add(to: .main, forMode: .common)
        #expect(running == 1)
        tick?()
        tick?()
        #expect(target.steps == 2 && target.last === link && link.targetTimestamp > link.timestamp)
        link.isPaused = true
        #expect(running == 0)
        link.isPaused = false
        #expect(running == 1)
        link.invalidate()
        #expect(running == 0)
        link.isPaused = true
        link.isPaused = false
        #expect(running == 0)
    }
}
