import Foundation
import OoidgetKit
import Testing

@testable import OoidgetAppKit

/// A view that notes what it is told.
private class Noting: NSView {
    var heard: [String] = []
    var takesKeys = false
    var flipped = false
    var takes: Set<NSEvent.EventType> = []
    var moves: [String] = []

    override var isFlipped: Bool { flipped }
    override var acceptsFirstResponder: Bool { takesKeys }
    override func viewWillMove(toWindow newWindow: NSWindow?) { moves.append("will") }
    private func note(_ event: NSEvent, _ pass: () -> Void) {
        let at = convert(event.locationInWindow, from: nil)
        let words = event.type == .keyDown ? event.characters ?? "" : "\(Int(at.x)),\(Int(at.y))"
        heard.append("\(event.type) \(words)")
        if !takes.contains(event.type) { pass() }
    }
    override func mouseDown(with event: NSEvent) { note(event) { super.mouseDown(with: event) } }
    override func mouseDragged(with event: NSEvent) { note(event) { super.mouseDragged(with: event) } }
    override func mouseUp(with event: NSEvent) { note(event) { super.mouseUp(with: event) } }
    override func mouseMoved(with event: NSEvent) { note(event) { super.mouseMoved(with: event) } }
    override func mouseEntered(with event: NSEvent) { note(event) {} }
    override func mouseExited(with event: NSEvent) { note(event) {} }
    override func keyDown(with event: NSEvent) { note(event) { super.keyDown(with: event) } }
}

/// A window of 200 by 100 holding a plain view with another in it.
@MainActor private struct Tree {
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100))
    let outer = Noting(frame: .zero)
    let inner = Noting(frame: CGRect(x: 10, y: 20, width: 50, height: 30))

    init() {
        window.contentView = outer
        outer.addSubview(inner)
    }

    func event(_ type: NSEvent.EventType, _ x: Double, _ y: Double) -> NSEvent {
        NSEvent(_type: type, window: window, location: CGPoint(x: x, y: y))
    }
}

@MainActor @Suite struct AppKitTests {
    @Test func pointsAreMeasuredFromTheBottomUnlessAViewIsFlipped() {
        let tree = Tree()
        defer { tree.window.close() }
        #expect(tree.inner.convert(CGPoint(x: 15, y: 25), from: nil) == CGPoint(x: 5, y: 5))
        tree.inner.flipped = true
        #expect(tree.inner.convert(CGPoint(x: 15, y: 25), from: nil) == CGPoint(x: 5, y: 25))
        // (in a flipped holder, a frame is measured down from its top)
        tree.outer.flipped = true
        #expect(tree.inner.convert(CGPoint.zero, to: nil) == CGPoint(x: 10, y: 80))
        #expect(
            tree.inner.convert(CGRect(x: 0, y: 0, width: 5, height: 5), to: tree.outer).origin == CGPoint(x: 10, y: 20))
    }

    @Test func theFrontmostViewUnderAPointIsHitAndAHiddenOneIsNot() {
        let tree = Tree()
        defer { tree.window.close() }
        let front = NSView(frame: CGRect(x: 0, y: 0, width: 30, height: 40))
        tree.outer.addSubview(front)
        #expect(tree.outer.hitTest(CGPoint(x: 20, y: 30)) === front)
        front.isHidden = true
        #expect(tree.outer.hitTest(CGPoint(x: 20, y: 30)) === tree.inner)
        #expect(tree.outer.hitTest(CGPoint(x: 150, y: 90)) === tree.outer)
        #expect(tree.outer.hitTest(CGPoint(x: 250, y: 90)) == nil)
    }

    @Test func aPressStaysWithItsViewAndWhatAViewLeavesGoesUp() {
        let tree = Tree()
        defer { tree.window.close() }
        tree.inner.takes = [.leftMouseDragged]
        NSApp.sendEvent(tree.event(.leftMouseDown, 15, 25))
        NSApp.sendEvent(tree.event(.leftMouseDragged, 150, 90))
        NSApp.sendEvent(tree.event(.leftMouseUp, 150, 90))
        #expect(tree.inner.heard == ["leftMouseDown 5,5", "leftMouseDragged 140,70", "leftMouseUp 140,70"])
        #expect(tree.outer.heard == ["leftMouseDown 15,25", "leftMouseUp 150,90"])
    }

    @Test func theKeysGoToTheViewThatTookThemAndAMonitorMayKeepThem() throws {
        let tree = Tree()
        defer { tree.window.close() }
        tree.inner.takesKeys = true
        tree.inner.takes = [.keyDown, .leftMouseDown]
        let key = tree.event(.keyDown, 0, 0)._typed(keyCode: 0, characters: "a")
        NSApp.sendEvent(key)
        #expect(tree.outer.heard == ["keyDown a"])
        NSApp.sendEvent(tree.event(.leftMouseDown, 15, 25))
        #expect(tree.window.firstResponder === tree.inner)
        NSApp.sendEvent(key)
        #expect(tree.inner.heard.last == "keyDown a")
        let monitor = try #require(NSEvent.addLocalMonitorForEvents(matching: .keyDown) { _ in nil })
        NSApp.sendEvent(key)
        NSEvent.removeMonitor(monitor)
        #expect(tree.inner.heard.count == 2)
        tree.inner.removeFromSuperview()
        #expect(tree.window.firstResponder === tree.window)
    }

    @Test func aTrackedViewHearsThePointerComeMoveAndGo() {
        let tree = Tree()
        defer { tree.window.close() }
        tree.inner.addTrackingArea(
            NSTrackingArea(rect: tree.inner.bounds, options: [.mouseEnteredAndExited, .mouseMoved], owner: tree.inner))
        tree.inner.takes = [.mouseMoved]
        for x in [15.0, 16, 150] { NSApp.sendEvent(tree.event(.mouseMoved, x, 25)) }
        #expect(
            tree.inner.heard == ["mouseEntered 5,5", "mouseMoved 5,5", "mouseMoved 6,5", "mouseExited 140,5"])
    }

    @Test func anAreaSmallerThanItsViewIsEnteredWhereItIsAndLeftOnce() {
        let tree = Tree()
        defer { tree.window.close() }
        let area = CGRect(x: 20, y: 10, width: 10, height: 10)
        tree.inner.addTrackingArea(NSTrackingArea(rect: area, options: [.mouseEnteredAndExited], owner: tree.inner))
        // (in the view beside the area, in the area, still in it, beside it, out of the view)
        for x in [15.0, 35, 36, 55, 150] { NSApp.sendEvent(tree.event(.mouseMoved, x, 35)) }
        #expect(tree.inner.heard == ["mouseEntered 25,15", "mouseExited 45,15"])
    }

    @Test func aViewOnAnotherDoesNotLeaveItAndOnlyWhatWasEnteredIsLeft() {
        let tree = Tree()
        defer { tree.window.close() }
        for view in [tree.outer, tree.inner] {
            view.addTrackingArea(
                NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .inVisibleRect], owner: view))
        }
        NSApp.sendEvent(tree.event(.mouseMoved, 150, 90))
        NSApp.sendEvent(tree.event(.mouseExited, -1, -1))
        #expect(tree.outer.heard == ["mouseEntered 150,90", "mouseExited -1,-1"])
        #expect(tree.inner.heard.isEmpty)
        tree.outer.heard = []
        NSApp.sendEvent(tree.event(.mouseMoved, 150, 90))
        NSApp.sendEvent(tree.event(.mouseMoved, 15, 25))
        #expect(tree.outer.heard == ["mouseEntered 150,90"])
        #expect(tree.inner.heard == ["mouseEntered 5,5"])
    }

    @Test func anAreasOwnerIsToldAndADragEntersOnlyWhereTheAreaAsks() {
        let tree = Tree()
        defer { tree.window.close() }
        let owner = Noting(frame: .zero)
        let dragged = Noting(frame: .zero)
        tree.inner.addTrackingArea(
            NSTrackingArea(rect: tree.inner.bounds, options: [.mouseEnteredAndExited, .mouseMoved], owner: owner))
        tree.inner.addTrackingArea(
            NSTrackingArea(
                rect: tree.inner.bounds, options: [.mouseEnteredAndExited, .enabledDuringMouseDrag], owner: dragged))
        owner.takes = [.mouseMoved]
        NSApp.sendEvent(tree.event(.leftMouseDown, 150, 90))
        NSApp.sendEvent(tree.event(.leftMouseDragged, 15, 25))
        #expect(owner.heard.isEmpty)
        #expect(dragged.heard.count == 1)
        NSApp.sendEvent(tree.event(.leftMouseUp, 15, 25))
        NSApp.sendEvent(tree.event(.mouseMoved, 15, 25))
        // (the owners are in no window: they are told where the pointer is in the window's own coordinates)
        #expect(owner.heard == ["mouseEntered 15,25", "mouseMoved 15,25"])
        #expect(tree.inner.heard.isEmpty)
    }

    @Test func everyKeyTheHostNamesIsTold() {
        let tree = Tree()
        defer { tree.window.close() }
        var input = _InputTranslator()
        // (the virtual keys the Linux host can send: its KeysymVk.h)
        let named = [8, 9, 13, 16, 17, 18, 19, 20, 27, 32, 33, 34, 35, 36, 37, 38, 39, 40, 45, 46, 91, 92]
        let marks = [186, 187, 188, 189, 190, 191, 192, 219, 220, 221, 222]
        let all = named + marks + Array(48...57) + Array(65...90) + Array(96...105) + Array(112...123)
        for code in all {
            var events = input.events(for: .key(key: code, modifiers: .init()), in: tree.window, time: 0)
            if events.isEmpty { events = input.events(for: .char(text: "x", modifiers: .init()), in: tree.window) }
            #expect(events.count == 1, "key \(code)")
            #expect(events.first?.keyCode != _MacKeys.noKey, "key \(code)")
        }
        let f5 = input.events(for: .key(key: 116, modifiers: .init()), in: tree.window, time: 0)
        #expect(f5.map(\.keyCode) == [96])
        let shift = input.events(for: .key(key: 16, modifiers: .init(shift: true)), in: tree.window, time: 0)
        #expect(shift.map(\.type) == [.flagsChanged])
        let released = input.events(for: .keyup(key: 16, modifiers: .init()), in: tree.window, time: 0)
        #expect(released.map(\.type) == [.flagsChanged])
    }

    @Test func anOptionShortcutIsToldWithNoTextComing() {
        let tree = Tree()
        defer { tree.window.close() }
        var input = _InputTranslator()
        // (with Alt held the host types nothing: Linux and Windows post a system character, which no slot gets)
        let events = input.events(for: .key(key: 65, modifiers: .init(alt: true)), in: tree.window, time: 0)
        #expect(events.map(\.keyCode) == [0])
        #expect(events.map(\.charactersIgnoringModifiers) == ["a"])
        #expect(events.map(\.modifierFlags) == [.option])
        #expect(events.map(\.characters) == [""])
    }

    @Test func aViewMasksFollowTheirHoldersSize() {
        let tree = Tree()
        defer { tree.window.close() }
        tree.inner.autoresizingMask = [.width]
        tree.window.setContentSize(CGSize(width: 260, height: 100))
        #expect(tree.inner.frame == CGRect(x: 10, y: 20, width: 110, height: 30))
    }

    @Test func aPathIsWrittenWhereItsViewStands() {
        final class Filled: NSView {
            override func draw(_ dirtyRect: CGRect) {
                NSColor.black.setFill()
                NSBezierPath(rect: CGRect(x: 1, y: 2, width: 3, height: 4)).fill()
            }
        }
        let tree = Tree()
        defer { tree.window.close() }
        tree.inner.addSubview(Filled(frame: CGRect(x: 0, y: 0, width: 50, height: 30)))
        var expected = Painter()
        // (the view's bottom left is at 10, 20 from the window's: 80 down from its top)
        expected.fill(ListPath([.move(11, 78), .line(14, 78), .line(14, 74), .line(11, 74), .close]), _RGBA(0, 0, 0))
        #expect(tree.window._display() == expected.bytes)
    }

    @Test func theHostsInputIsToldAsAppKitTellsIt() {
        let tree = Tree()
        defer { tree.window.close() }
        var input = _InputTranslator()
        let none = SlotEvent.Modifiers()
        func events(_ event: SlotEvent, _ time: Double = 0) -> [NSEvent] {
            input.events(for: event, in: tree.window, time: time)
        }
        let down = SlotEvent.down(x: 5, y: 10, w: 200, h: 100, modifiers: .init(ctrl: true))
        let up = SlotEvent.up(x: 5, y: 10, w: 200, h: 100, modifiers: none)
        let first = events(down)
        #expect(first.map(\.type) == [.leftMouseDown])
        #expect(first[0].locationInWindow == CGPoint(x: 5, y: 90))
        #expect(first[0].modifierFlags == .command)
        #expect(events(.move(x: 9, y: 10, w: 200, h: 100, modifiers: none)).map(\.type) == [.leftMouseDragged])
        #expect(events(up).map(\.clickCount) == [1])
        #expect(events(down, 0.2).map(\.clickCount) == [2])
        #expect(events(down, 2).map(\.clickCount) == [1])
        // (a key that types waits for its text; one with Control does not)
        #expect(events(.key(key: 65, modifiers: none)).isEmpty)
        let typed = events(.char(text: "A", modifiers: .init(shift: true)))
        #expect(typed.map(\.keyCode) == [0])
        #expect(typed.map(\.characters) == ["A"])
        #expect(events(.key(key: 65, modifiers: .init(ctrl: true))).map(\.charactersIgnoringModifiers) == ["a"])
        #expect(events(.key(key: 13, modifiers: none)).map(\.keyCode) == [36])
        #expect(events(.char(text: "é", modifiers: none)).map(\.keyCode) == [_MacKeys.noKey])
    }

    @Test func aViewThatSavesWithoutRestoringShiftsNoLaterView() {
        final class Leaky: NSView {
            override func draw(_ dirtyRect: CGRect) {
                NSGraphicsContext.saveGraphicsState()
                NSColor.black.setFill()
                NSBezierPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1)).fill()
            }
        }
        final class Plain: NSView {
            override func draw(_ dirtyRect: CGRect) {
                NSBezierPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1)).fill()
            }
        }
        func shown(_ first: NSView) -> [UInt8] {
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100))
            defer { window.close() }
            window.contentView = NSView(frame: .zero)
            first.frame = CGRect(x: 30, y: 30, width: 10, height: 10)
            window.contentView?.addSubview(first)
            let later = Plain(frame: CGRect(x: 100, y: 50, width: 10, height: 10))
            window.contentView?.addSubview(later)
            return window._display()
        }
        let leaky = shown(Leaky())
        let tidy = shown(Plain())
        // (the second view's drawing is the same bytes at the end, wherever the first left the context)
        #expect(leaky.suffix(60) == tidy.suffix(60))
    }

    @Test func aLineKeepsTheEndsAndJoinsItWasGiven() {
        let context = CGContext()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        defer { NSGraphicsContext.current = nil }
        NSColor.black.setStroke()
        let path = NSBezierPath()
        path.move(to: .zero)
        path.line(to: CGPoint(x: 5, y: 5))
        path.lineCapStyle = .square
        path.lineJoinStyle = .bevel
        path.stroke()
        // (a stroke ends in its cap, its join and a solid colour: kind byte and four bytes of it)
        let bytes = context.painter.bytes
        #expect(Array(bytes.suffix(7).prefix(2)) == [2, 2])
        path.lineCapStyle = .butt
        path.lineJoinStyle = .miter
        let before = bytes.count
        path.stroke()
        #expect(Array(context.painter.bytes[before...].suffix(7).prefix(2)) == [0, 0])
    }

    @Test func aCapitalKeepsItsCaseWithoutItsModifiers() {
        let tree = Tree()
        defer { tree.window.close() }
        var input = _InputTranslator()
        let shifted = SlotEvent.Modifiers(shift: true)
        _ = input.events(for: .key(key: 65, modifiers: shifted), in: tree.window, time: 0)
        let typed = input.events(for: .char(text: "A", modifiers: shifted), in: tree.window)
        #expect(typed.map(\.charactersIgnoringModifiers) == ["A"])
    }

    @Test func aViewMovedWithinItsWindowKeepsTheKeysAndIsNotToldItLeft() {
        let tree = Tree()
        defer { tree.window.close() }
        let other = Noting(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        tree.outer.addSubview(other)
        tree.inner.takesKeys = true
        #expect(tree.window.makeFirstResponder(tree.inner))
        tree.inner.moves = []
        other.addSubview(tree.inner)
        #expect(tree.window.firstResponder === tree.inner)
        #expect(tree.inner.superview === other)
        #expect(tree.inner.moves.isEmpty)
    }

    @Test func everyViewOfASubtreeIsToldItWillMoveBeforeAnyHasMoved() {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100))
        defer { window.close() }
        let log = Log()
        let root = Moving(log, "root")
        let child = Moving(log, "child")
        root.addSubview(child)
        window.contentView = root
        #expect(log.lines == ["will root", "will child", "did root", "did child"])
        log.lines = []
        window.contentView = nil
        #expect(log.lines == ["will root", "will child", "did root", "did child"])
        #expect(root.window == nil && child.window == nil)
    }

    @Test func aViewTakenFromAnotherWhenItBecomesTheContent() {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100))
        defer { window.close() }
        let holder = NSView(frame: .zero)
        let view = NSView(frame: .zero)
        holder.addSubview(view)
        window.contentView = view
        #expect(view.superview == nil && holder.subviews.isEmpty)
        #expect(view.window === window)
    }

    @Test func modifierChangesGoTheWayKeysDo() {
        let tree = Tree()
        defer { tree.window.close() }
        final class Flags: NSView {
            var changes = 0
            override var acceptsFirstResponder: Bool { false }
            override func flagsChanged(with event: NSEvent) { changes += 1 }
        }
        let flags = Flags(frame: .zero)
        tree.window.contentView = flags
        // (nothing holds the keys: the content view hears them, as it hears a key down)
        NSApp.sendEvent(NSEvent(_type: .flagsChanged, window: tree.window))
        #expect(flags.changes == 1)
    }
}

/// What views were told, in order.
private final class Log { var lines: [String] = [] }

private final class Moving: NSView {
    let log: Log
    let name: String
    init(_ log: Log, _ name: String) {
        self.log = log
        self.name = name
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { nil }
    override func viewWillMove(toWindow newWindow: NSWindow?) { log.lines.append("will \(name)") }
    override func viewDidMoveToWindow() { log.lines.append("did \(name)") }
}
