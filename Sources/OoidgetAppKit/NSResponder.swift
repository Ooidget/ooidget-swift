public import Foundation

/// What events pass along: each hands what it does not take to the next.
@MainActor open class NSResponder: NSObject {
    open var nextResponder: NSResponder? { nil }
    open var acceptsFirstResponder: Bool { false }
    open func becomeFirstResponder() -> Bool { true }
    open func resignFirstResponder() -> Bool { true }

    open func mouseDown(with event: NSEvent) { nextResponder?.mouseDown(with: event) }
    open func mouseDragged(with event: NSEvent) { nextResponder?.mouseDragged(with: event) }
    open func mouseUp(with event: NSEvent) { nextResponder?.mouseUp(with: event) }
    open func rightMouseDown(with event: NSEvent) { nextResponder?.rightMouseDown(with: event) }
    open func rightMouseUp(with event: NSEvent) { nextResponder?.rightMouseUp(with: event) }
    open func rightMouseDragged(with event: NSEvent) { nextResponder?.rightMouseDragged(with: event) }
    open func mouseMoved(with event: NSEvent) { nextResponder?.mouseMoved(with: event) }
    open func cursorUpdate(with event: NSEvent) { nextResponder?.cursorUpdate(with: event) }
    open func magnify(with event: NSEvent) { nextResponder?.magnify(with: event) }
    open func rotate(with event: NSEvent) { nextResponder?.rotate(with: event) }
    open func swipe(with event: NSEvent) { nextResponder?.swipe(with: event) }
    open func mouseEntered(with event: NSEvent) { nextResponder?.mouseEntered(with: event) }
    open func mouseExited(with event: NSEvent) { nextResponder?.mouseExited(with: event) }
    open func scrollWheel(with event: NSEvent) { nextResponder?.scrollWheel(with: event) }
    open func keyDown(with event: NSEvent) { nextResponder?.keyDown(with: event) }
    open func keyUp(with event: NSEvent) { nextResponder?.keyUp(with: event) }
    open func flagsChanged(with event: NSEvent) { nextResponder?.flagsChanged(with: event) }

    // MARK: Standard actions (AppKit's NSStandardKeyBindingResponding, as far as apps override them)

    /// Each passes to the next responder, as AppKit's do where a responder has none of its own.
    open func selectAll(_ sender: Any?) { nextResponder?.selectAll(sender) }
    open func cancelOperation(_ sender: Any?) { nextResponder?.cancelOperation(sender) }
    open func insertTab(_ sender: Any?) { nextResponder?.insertTab(sender) }
    open func insertBacktab(_ sender: Any?) { nextResponder?.insertBacktab(sender) }
    open func insertNewline(_ sender: Any?) { nextResponder?.insertNewline(sender) }
    open func deleteBackward(_ sender: Any?) { nextResponder?.deleteBackward(sender) }
    open func deleteForward(_ sender: Any?) { nextResponder?.deleteForward(sender) }
    open func moveUp(_ sender: Any?) { nextResponder?.moveUp(sender) }
    open func moveDown(_ sender: Any?) { nextResponder?.moveDown(sender) }
    open func moveLeft(_ sender: Any?) { nextResponder?.moveLeft(sender) }
    open func moveRight(_ sender: Any?) { nextResponder?.moveRight(sender) }

    /// A command by selector (what a key binding names): to the first responder from here that has the method; a standard
    /// action no one has is called here, and its default passes it along.
    open func doCommand(by selector: Selector) {
        if !tryToPerform(selector, with: nil) { _standardAction(selector)?(nil) }
    }

    /// The standard action a selector names, as a call; nil for any other. Swift cannot tell whether a class overrides
    /// one, so `responds(to:)` does not answer for these: a class's own `@objc` methods, rewritten, answer for it.
    func _standardAction(_ selector: Selector) -> ((Any?) -> Void)? {
        let actions: [String: (Any?) -> Void] = [
            "selectAll:": selectAll, "cancelOperation:": cancelOperation, "insertTab:": insertTab,
            "insertBacktab:": insertBacktab, "insertNewline:": insertNewline, "deleteBackward:": deleteBackward,
            "deleteForward:": deleteForward, "moveUp:": moveUp, "moveDown:": moveDown, "moveLeft:": moveLeft,
            "moveRight:": moveRight,
        ]
        return actions[selector.name]
    }
}
