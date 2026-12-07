// Foundation on Linux has no `UndoManager`: this is the part of it apps use, with its grouping. With `groupsByEvent`, what is
// registered in one turn of the main queue is one step; without it, steps are what `beginUndoGrouping` and
// `endUndoGrouping` enclose. One difference: without either, Apple's stops the program, and here a registration is a step
// of its own.
public import Foundation

@MainActor open class UndoManager: NSObject {
    private struct Step {
        var actions: [() -> Void] = []
        var name = ""
    }

    private var undoStack: [Step] = []
    private var redoStack: [Step] = []
    private var open = Step()
    public private(set) var groupingLevel = 0
    public private(set) var isUndoing = false
    public private(set) var isRedoing = false
    public var groupsByEvent = true
    /// Told after each step that changed something: made, undone or redone (what saving as one goes needs).
    public var _onChange: (() -> Void)?
    /// Whether the outermost open level is this turn's, closed when the turn is over.
    private var eventGroupIsOpen = false
    /// Tells this turn's group from one opened after it was closed early.
    private var eventGroups = 0
    /// This turn's group was ended by hand: one begun in its place is this turn's too, and closes with it.
    private var endedEventGroup = false

    public override init() { super.init() }

    public var canUndo: Bool { !open.actions.isEmpty && !isUndoing || !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var undoActionName: String {
        groupingLevel > 0 && !open.actions.isEmpty ? open.name : undoStack.last?.name ?? ""
    }
    public var redoActionName: String { redoStack.last?.name ?? "" }

    public func beginUndoGrouping() {
        if groupingLevel == 0 { open = Step() }
        groupingLevel += 1
        if groupingLevel == 1, endedEventGroup {
            endedEventGroup = false
            closeWithTheTurn()
        }
    }

    public func endUndoGrouping() {
        precondition(groupingLevel > 0, "endUndoGrouping without a group")
        groupingLevel -= 1
        guard groupingLevel == 0 else { return }
        if eventGroupIsOpen {
            endedEventGroup = true
            DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.endedEventGroup = false } }
        }
        eventGroupIsOpen = false
        let closed = open
        open = Step()
        if isUndoing {
            if !closed.actions.isEmpty { redoStack.append(closed) }
        } else {
            if !isRedoing { redoStack.removeAll() }
            if !isRedoing || !closed.actions.isEmpty { undoStack.append(closed) }
        }
        if !closed.actions.isEmpty { _onChange?() }
    }

    public func registerUndo<Target: AnyObject>(withTarget target: Target, handler: @escaping (Target) -> Void) {
        let action = { [weak target] in
            if let target { handler(target) }
        }
        if groupingLevel == 0 {
            if groupsByEvent {
                openEventGroup()
            } else {
                beginUndoGrouping()
                open.actions.append(action)
                endUndoGrouping()
                return
            }
        }
        open.actions.append(action)
        // Something new is to be undone: what was undone before it cannot be redone.
        if !isUndoing, !isRedoing { redoStack.removeAll() }
    }

    private func openEventGroup() {
        beginUndoGrouping()
        // (a group begun in an ended one's place already closes with the turn)
        if !eventGroupIsOpen { closeWithTheTurn() }
    }

    private func closeWithTheTurn() {
        eventGroupIsOpen = true
        eventGroups += 1
        let this = eventGroups
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.eventGroupIsOpen, self.eventGroups == this else { return }
                self.endUndoGrouping()
                self.endedEventGroup = false
            }
        }
    }

    /// Names the step being made, or the one just made.
    public func setActionName(_ name: String) {
        if groupingLevel > 0 {
            open.name = name
        } else if isUndoing, !redoStack.isEmpty {
            redoStack[redoStack.count - 1].name = name
        } else if !undoStack.isEmpty {
            undoStack[undoStack.count - 1].name = name
        }
    }

    /// Ends this turn's group now rather than when the turn is over (a document about to be closed).
    public func _closeEventGroup() {
        if eventGroupIsOpen { closeAll() }
        endedEventGroup = false
    }

    private func closeAll() {
        while groupingLevel > 0 { endUndoGrouping() }
    }

    public func undo() {
        closeAll()
        guard let step = undoStack.popLast() else { return }
        isUndoing = true
        replay(step)
        isUndoing = false
    }

    public func redo() {
        closeAll()
        guard let step = redoStack.popLast() else { return }
        isRedoing = true
        replay(step)
        isRedoing = false
    }

    /// Runs a step's actions, newest first; what they register is the step the other way.
    private func replay(_ step: Step) {
        beginUndoGrouping()
        open.name = step.name
        for action in step.actions.reversed() { action() }
        closeAll()
    }

    public func removeAllActions() {
        undoStack = []
        redoStack = []
        open = Step()
        groupingLevel = 0
        eventGroupIsOpen = false
    }
}
