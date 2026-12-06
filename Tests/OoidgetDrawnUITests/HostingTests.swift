import Foundation
import OoidgetAppKit
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// A window never shown, given the input a host gives its slot.
@MainActor private struct Shown<Root: View> {
    let scene: SceneWindow<Root>
    let log = Log()

    init(_ view: (Log) -> Root) throws {
        scene = try SceneWindow(
            headless: try Driven<Root>.application(), view: view(log), size: CGSize(width: 200, height: 200))
    }

    func element(_ label: String) throws -> Element {
        try #require(scene.view.render().element(label), "no \(label)")
    }

    func click(_ point: CGPoint) throws {
        let none = SlotEvent.Modifiers()
        scene.heard(.down(x: point.x, y: point.y, w: 200, h: 200, modifiers: none))
        scene.heard(.up(x: point.x, y: point.y, w: 200, h: 200, modifiers: none))
        try scene.refresh()
    }

    func click(_ label: String) throws {
        let frame = try element(label).frame
        try click(CGPoint(x: frame.midX, y: frame.midY))
    }

    func key(_ code: Int, _ text: String? = nil) throws {
        scene.heard(.key(key: code, modifiers: .init()))
        if let text { scene.heard(.char(text: text, modifiers: .init())) }
        try scene.refresh()
    }
}

@MainActor @Suite struct HostingTests {
    @Test func anAppKitViewAmongSwiftUIsPartsIsMadeOnceUpdatedAndTakenDown() throws {
        let shown = try Shown(Padded.init)
        defer { shown.scene.window.close() }
        // (its place: under the first button's 30 points)
        try shown.click(CGPoint(x: 10, y: 35))
        try shown.click("Count 0")
        try shown.click(CGPoint(x: 10, y: 35))
        try shown.click("Remove")
        #expect(shown.log.lines == ["made", "down 10,5 value 0", "down 10,5 value 1", "dismantled"])
    }

    @Test func theKeysFollowThePressBetweenSwiftUIAndAppKit() throws {
        let shown = try Shown(Padded.init)
        defer { shown.scene.window.close() }
        try shown.click("Field")
        try shown.key(65, "a")
        try shown.click(CGPoint(x: 10, y: 35))
        try shown.key(66, "b")
        // (what the AppKit view leaves goes up to SwiftUI: its default button)
        try shown.key(13)
        try shown.click("Field")
        try shown.key(67, "c")
        try shown.key(13)
        #expect(shown.log.lines == ["made", "down 10,5 value 0", "key b", "done a", "done ac"])
    }

    @Test func anNSHostingViewInAWindowOfOnesOwnDrawsAndTakesInput() throws {
        _ = try Driven<Padded>.application()
        let log = Log()
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 200))
        defer { window.close() }
        let hosting = NSHostingView(rootView: Padded(log: log))
        window.contentView = hosting
        #expect(!window._display().isEmpty)
        let done = try #require(hosting.drawn?.element("Done")?.frame)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            NSApp.sendEvent(NSEvent(_type: type, window: window, location: CGPoint(x: done.midX, y: 200 - done.midY)))
            _ = window._display()
        }
        #expect(log.lines == ["made", "done "])
    }

    /// The whole way a person's input takes: the host's window, its slot, the events made of it, the application, the
    /// window's views.
    @Test func theHostsInputReachesTheSwiftUIViewAndTheAppKitViewInIt() throws {
        let shown = try Shown(Padded.init)
        defer { shown.scene.window.close() }
        let window = shown.scene.window
        func send(_ event: SlotEvent) throws {
            try #require(window.sendInput(event))
        }
        func click(_ point: CGPoint) throws {
            try #require(window.sendClick(x: point.x, y: point.y))
        }
        func click(_ label: String) throws {
            let frame = try shown.element(label).frame
            try click(CGPoint(x: frame.midX, y: frame.midY))
        }
        func press(_ key: Int, _ text: String? = nil, _ modifiers: SlotEvent.Modifiers = .init()) throws {
            try send(.key(key: key, modifiers: modifiers))
            if let text { try send(.char(text: text, modifiers: modifiers)) }
        }
        try click("Count 0")
        _ = try shown.element("Count 1")
        try click(CGPoint(x: 10, y: 35))
        try press(66, "b")
        // (with Alt no text comes: the key is told all the same, with nothing typed)
        try press(66, nil, .init(alt: true))
        try click("Field")
        try press(65, "a")
        try press(13)
        try click("Remove")
        #expect(shown.log.lines == ["made", "down 10,5 value 1", "key b", "key ", "done a", "dismantled"])
    }

    /// A wheel's point is the client's to the host's input, as a pointer's, wherever the window stands on the screen.
    @Test func aWheelFromTheHostReachesTheViewUnderTheWindowsOwnPoint() throws {
        let shown = try Shown(Padded.init)
        defer { shown.scene.window.close() }
        let none = SlotEvent.Modifiers()
        // (the AppKit view's place is under the first button's 30 points: 10 across, 5 in)
        try #require(shown.scene.window.sendInput(.wheel(x: 10, y: 35, w: 0, h: 0, dx: 0, dy: -1, modifiers: none)))
        #expect(shown.log.lines == ["made", "wheel 10,5 -1"])
    }

    /// A message's point is two 16-bit halves: one further than they reach is outside the window, not wrapped into it.
    @Test func aPointBeyondA16BitMessageIsNotWrappedIntoTheWindow() throws {
        let shown = try Shown(Padded.init)
        defer { shown.scene.window.close() }
        // (65546 is 10 in the low half of a long)
        try #require(shown.scene.window.sendClick(x: 65546, y: 35))
        #expect(shown.log.lines == ["made"])
    }

    @Test func aModifiedKeyGoesTheWayAnyOtherDoesAndLeavesNothingHeld() throws {
        let shown = try Shown(Padded.init)
        defer { shown.scene.window.close() }
        let window = shown.scene.window
        try #require(window.sendClick(x: 10, y: 35))
        // (Shift held: the AppKit view is told it, and the next key, bare, finds nothing held)
        try #require(window.sendInput(.key(key: 66, modifiers: .init(shift: true))))
        try #require(window.sendInput(.char(text: "B", modifiers: .init(shift: true))))
        try #require(window.sendInput(.key(key: 66, modifiers: .init())))
        try #require(window.sendInput(.char(text: "b", modifiers: .init())))
        #expect(shown.log.lines == ["made", "down 10,5 value 0", "key B", "key b"])
    }

    @Test func aSheetOverAnAppKitViewThatHasTheKeysTakesThemAndGivesThemBack() throws {
        let shown = try Shown(Opening.init)
        defer { shown.scene.window.close() }
        // (the AppKit view in the middle takes the keys, and opens a sheet at "o")
        try shown.click(CGPoint(x: 100, y: 100))
        try shown.key(79, "o")
        try shown.key(65, "a")
        // (Return is the sheet's default button, which closes it)
        try shown.key(13)
        try shown.key(66, "b")
        #expect(shown.log.lines == ["made", "accepted", "key b"])
    }

    @Test func whatTheSwiftUIViewDoesNotUseGoesOnUpTheViews() throws {
        _ = try Driven<Padded>.application()
        let log = Log()
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 200))
        defer { window.close() }
        let holder = Holder(frame: .zero)
        window.contentView = holder
        let hosting = NSHostingView(rootView: Padded(log: log))
        hosting.frame = holder.bounds
        holder.addSubview(hosting)
        _ = window._display()
        let button = try #require(hosting.drawn?.element("Count 0")?.frame)
        func send(_ type: NSEvent.EventType, _ x: Double, _ y: Double, key: (UInt16, String)? = nil) {
            let event = NSEvent(_type: type, window: window, location: CGPoint(x: x, y: 200 - y))
            if let key { _ = event._typed(keyCode: key.0, characters: key.1) }
            NSApp.sendEvent(event)
            _ = window._display()
        }
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp, .scrollWheel] {
            send(type, button.midX, button.midY)
        }
        send(.keyDown, 0, 0, key: (36, "\r"))
        // (nothing scrolls under the button; beside the parts, nothing takes a press; F5 is no one's)
        #expect(holder.heard == ["scrollWheel"])
        holder.heard = []
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp] {
            send(type, 195, 195)
        }
        send(.keyDown, 0, 0, key: (96, "\u{f708}"))
        #expect(holder.heard == ["leftMouseDown", "leftMouseUp", "rightMouseDown", "rightMouseUp", "keyDown"])
    }

    /// Displays until the window asks for no more, as its host would, and says how often.
    private func settled(_ window: NSWindow, atMost: Int = 40) -> Int {
        var asked = false
        window._displayWanted = { asked = true }
        var displays = 0
        repeat {
            asked = false
            _ = window._display()
            displays += 1
        } while asked && displays < atMost
        return displays
    }

    private func window(_ content: NSView) -> NSWindow {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 200))
        window.contentView = content
        return window
    }

    @Test func aStateWrittenWhileAViewIsUpdatedIsShownInAFrameAskedFor() throws {
        _ = try Driven<Reporting>.application()
        let hosting = NSHostingView(rootView: Reporting(step: 0))
        let window = window(hosting)
        defer { window.close() }
        #expect(settled(window) < 4)
        #expect(hosting.drawn?.texts.contains("said 7") == true)
    }

    @Test func aViewThatWritesANewStateAtEveryUpdateIsNotShownForEver() throws {
        _ = try Driven<Reporting>.application()
        let window = window(NSHostingView(rootView: Reporting(step: 1)))
        defer { window.close() }
        #expect(settled(window) < 20)
    }

    @Test func aViewMarkedWhileItIsDrawnOrLaidOutIsShownAgain() {
        let drawing = Doing(frame: .zero)
        drawing.onDraw = { $0.needsDisplay = true }
        let first = window(drawing)
        defer { first.close() }
        #expect(settled(first) == 2)
        #expect(drawing.draws == 2)
        let holder = Doing(frame: .zero)
        let child = Doing(frame: .zero)
        holder.addSubview(child)
        child.onLayout = { $0.superview?.needsLayout = true }
        let second = window(holder)
        defer { second.close() }
        #expect(settled(second) == 2)
        #expect(holder.layouts == 2)
    }

    /// Draws as a host would, each time one is asked for, and says how many of each kind of ask there were.
    private func drawn(_ window: NSWindow, times: Int) -> (wanted: Int, again: Int) {
        var asks = (wanted: 0, again: 0)
        window._displayWanted = { asks.wanted += 1 }
        window._displayAgain = { asks.again += 1 }
        for _ in 0..<times { _ = window._display() }
        return asks
    }

    @Test func aViewThatMarksItselfAtEveryDrawIsAskedForEightTimesAtTheDisplaysPace() {
        let endless = Doing(frame: .zero)
        endless.onDraw = { $0.needsDisplay = true }
        endless.always = true
        let window = window(endless)
        defer { window.close() }
        let asks = drawn(window, times: 30)
        #expect(asks.again == 8)
        #expect(asks.wanted == 0)
    }

    @Test func aSizeOrAnIntrinsicSizeChangedWhileADrawIsMadeIsShownInTheNextFrame() {
        // (the window's own content view has no view over it to be marked as laid out again)
        let content = Doing(frame: .zero)
        content.onDraw = { $0.invalidateIntrinsicContentSize() }
        let one = window(content)
        defer { one.close() }
        #expect(settled(one) == 2)
        let resizing = Doing(frame: .zero)
        let other = window(resizing)
        defer { other.close() }
        resizing.onDraw = { _ in other.setContentSize(CGSize(width: 300, height: 300)) }
        #expect(settled(other) == 2)
    }

    @Test func anAppKitViewThatSizesItselfAsItIsDrawnIsGivenItsSizeToo() throws {
        _ = try Driven<LateGrowing>.application()
        let log = Log()
        let window = window(NSHostingView(rootView: LateGrowing(log: log)))
        defer { window.close() }
        #expect(settled(window) < 6)
        #expect(log.lines.last == "height 30")
    }

    @Test func anAppKitViewWithNoNumberForASizeIsNotMeasuredAgainAtEveryFrame() throws {
        _ = try Driven<Unmeasured>.application()
        let window = window(NSHostingView(rootView: Unmeasured()))
        defer { window.close() }
        #expect(settled(window) < 4)
    }

    @Test func anAppKitViewThatSizesItselfAsItIsLaidOutIsGivenItsSize() throws {
        _ = try Driven<Growing>.application()
        let log = Log()
        let window = window(NSHostingView(rootView: Growing(log: log)))
        defer { window.close() }
        #expect(settled(window) < 6)
        #expect(log.lines.last == "height 30")
    }
}

/// A view that does one thing the first time it is drawn or laid out.
private final class Doing: NSView {
    var onDraw: ((Doing) -> Void)?
    var onLayout: ((Doing) -> Void)?
    /// Does it at every draw, not the first only.
    var always = false
    private(set) var draws = 0
    private(set) var layouts = 0
    override func draw(_ dirtyRect: CGRect) {
        draws += 1
        if draws == 1 || always { onDraw?(self) }
    }
    override func layout() {
        super.layout()
        layouts += 1
        if layouts == 1 { onLayout?(self) }
    }
}

/// A view that notes what reaches it from the views it holds.
private final class Holder: NSView {
    var heard: [String] = []
    private func note(_ event: NSEvent) { heard.append("\(event.type)") }
    override func mouseDown(with event: NSEvent) { note(event) }
    override func mouseUp(with event: NSEvent) { note(event) }
    override func rightMouseDown(with event: NSEvent) { note(event) }
    override func rightMouseUp(with event: NSEvent) { note(event) }
    override func scrollWheel(with event: NSEvent) { note(event) }
    override func keyDown(with event: NSEvent) { note(event) }
}
