import Foundation
import Testing

@testable import OoidgetAppKit

/// A view with two methods by selector, written as Tango's `objc-transform` writes a Mac app's `@objc` methods.
private final class Actions: NSView, SelectorDispatching {
    var heard: [String] = []
    var takesKeys = true
    override var acceptsFirstResponder: Bool { takesKeys }

    func copy(_ sender: Any?) { heard.append("copy \(sender as? String ?? "-")") }
    private func renamed(_ item: NSWindow) { heard.append("renamed \(item.title)") }
    override func selectAll(_ sender: Any?) { heard.append("selectAll") }

    func _perform(_ selector: Selector, with argument: Any?) -> Bool {
        switch selector.name {
        case "copy:":
            copy(argument)
            return true
        case "renamed:":
            guard let argument = argument as? NSWindow else { return false }
            renamed(argument)
            return true
        case "selectAll:":
            selectAll(argument)
            return true
        default: return false
        }
    }
    func _responds(to selector: Selector) -> Bool { ["copy:", "renamed:", "selectAll:"].contains(selector.name) }
}

/// A view whose override no rewrite told of: AppKit's standard action reaches it through the defaults.
private final class Plain: NSView {
    var cancelled = 0
    override var acceptsFirstResponder: Bool { true }
    override func cancelOperation(_ sender: Any?) { cancelled += 1 }
}

private final class Delegate: NSObject, NSWindowDelegate, SelectorDispatching {
    var pasted = 0
    func _perform(_ selector: Selector, with argument: Any?) -> Bool {
        guard selector.name == "paste:" else { return false }
        pasted += 1
        return true
    }
    func _responds(to selector: Selector) -> Bool { selector.name == "paste:" }
}

/// A target that is no `NSObject`, as a Swift class with `@objc` methods may be.
private final class Plainly: SelectorDispatching {
    var runs = 0
    func _perform(_ selector: Selector, with argument: Any?) -> Bool {
        guard selector.name == "run" else { return false }
        runs += 1
        return true
    }
    func _responds(to selector: Selector) -> Bool { selector.name == "run" }
}

private final class Observer: NSObject, SelectorDispatching {
    var names: [String] = []
    func _perform(_ selector: Selector, with argument: Any?) -> Bool {
        guard selector.name == "changed:", let note = argument as? Notification else { return false }
        names.append(note.name.rawValue)
        return true
    }
    func _responds(to selector: Selector) -> Bool { selector.name == "changed:" }
}

// (serialized: the notification tests count the one registry of selector observers)
@MainActor @Suite(.serialized) struct SelectorTests {
    private func window(with content: NSView) -> NSWindow {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100))
        window.contentView = content
        return window
    }

    @Test func aSelectorIsItsName() {
        let named: Selector = "copy:"
        #expect(named == Selector("copy:"))
        #expect(named != Selector("copy"))
        #expect(named.description == "copy:")
    }

    @Test func anActionWithATargetGoesToItAndOnlyWithItsArgumentsType() {
        let view = Actions()
        #expect(NSApp.sendAction(Selector("copy:"), to: view, from: "menu"))
        #expect(!NSApp.sendAction(Selector("renamed:"), to: view, from: "not a window"))
        #expect(!NSApp.sendAction(Selector("paste:"), to: view, from: nil))
        #expect(view.heard == ["copy menu"])
        #expect(view.responds(to: Selector("copy:")))
        #expect(!view.responds(to: Selector("paste:")))
        #expect(!view.responds(to: nil))
    }

    @Test func aTargetNeedNotBeAnObjectOfFoundations() {
        let target = Plainly()
        #expect(NSApp.sendAction(Selector("run"), to: target, from: nil))
        #expect(NSApp.target(forAction: Selector("run"), to: target, from: nil) as AnyObject? === target)
        // (a target that has no such method takes nothing, and nothing else is tried)
        #expect(!NSApp.sendAction(Selector("copy:"), to: target, from: nil))
        #expect(target.runs == 1)
    }

    @Test func anActionWithoutATargetGoesAlongTheKeyWindowsChainToItsDelegate() {
        let outer = Actions()
        let inner = Actions()
        outer.addSubview(inner)
        let window = window(with: outer)
        defer { window.close() }
        let delegate = Delegate()
        window.delegate = delegate
        #expect(window.makeFirstResponder(inner))
        #expect(NSApp.keyWindow === window)
        #expect(NSApp.sendAction(Selector("copy:"), to: nil, from: "a"))
        #expect(inner.heard == ["copy a"] && outer.heard.isEmpty)
        // (the inner view has no paste: the window's delegate does)
        #expect(NSApp.target(forAction: Selector("paste:"), to: nil, from: nil) as AnyObject? === delegate)
        #expect(NSApp.sendAction(Selector("paste:"), to: nil, from: nil))
        #expect(delegate.pasted == 1)
        #expect(!NSApp.sendAction(Selector("undo:"), to: nil, from: nil))
        // (`tryToPerform` goes up from where it starts)
        #expect(inner.tryToPerform(Selector("renamed:"), with: window))
        #expect(inner.heard.last == "renamed ")
    }

    @Test func aStandardActionReachesAnOverrideNoRewriteToldOf() {
        let outer = Plain()
        let inner = Actions()
        outer.addSubview(inner)
        let window = window(with: outer)
        defer { window.close() }
        #expect(window.makeFirstResponder(inner))
        #expect(NSApp.sendAction(Selector("cancelOperation:"), to: nil, from: nil))
        #expect(outer.cancelled == 1)
        inner.doCommand(by: Selector("cancelOperation:"))
        #expect(outer.cancelled == 2)
        inner.doCommand(by: Selector("selectAll:"))
        #expect(inner.heard == ["selectAll"])
        #expect(!outer.responds(to: Selector("cancelOperation:")))
    }

    /// (the tests' main actor is not on the main thread here, so delivery waits for it, as a post from another thread
    ///  does in an app)
    private func settle(until done: () -> Bool = { false }) async {
        for _ in 0..<100 where !done() { await Task.yield() }
        for _ in 0..<10 { await Task.yield() }
    }

    @Test func aNotificationCallsItsObserverOnceAndNotAfterItIsGone() async {
        let center = NotificationCenter()
        let name = Notification.Name("changed")
        let before = NotificationCenter._selectorObservers.count
        var observer: Observer? = Observer()
        center.addObserver(observer!, selector: Selector("changed:"), name: name, object: nil)
        // (added again, as a Mac app does after removing it: still once)
        center.addObserver(observer!, selector: Selector("changed:"), name: name, object: nil)
        #expect(NotificationCenter._selectorObservers.count == before + 1)
        center.post(name: name, object: nil)
        center.post(name: Notification.Name("other"), object: nil)
        await settle { observer?.names.isEmpty == false }
        #expect(observer?.names == ["changed"])
        weak var gone = observer
        observer = nil
        #expect(gone == nil)
        // (the next post finds it gone, and drops its registration)
        center.post(name: name, object: nil)
        await settle()
        #expect(NotificationCenter._selectorObservers.count == before)
    }

    @Test func aRemovedObserverIsNotCalled() async {
        let center = NotificationCenter()
        let name = Notification.Name("changed")
        let window = NSObject()
        let observer = Observer()
        let before = NotificationCenter._selectorObservers.count
        center.addObserver(observer, selector: Selector("changed:"), name: name, object: window)
        center.addObserver(observer, selector: Selector("changed:"), name: Notification.Name("kept"), object: nil)
        // (by name and object, as upstream does when its window changes: the other stays)
        center.removeObserver(observer, name: nil, object: window)
        center.post(name: name, object: window)
        center.post(name: Notification.Name("kept"), object: nil)
        await settle { !observer.names.isEmpty }
        #expect(observer.names == ["kept"])
        // (and all of them, as `close()` does)
        center.removeObserver(observer)
        #expect(NotificationCenter._selectorObservers.count == before)
        center.post(name: Notification.Name("kept"), object: nil)
        await settle()
        #expect(observer.names == ["kept"])
    }
}
