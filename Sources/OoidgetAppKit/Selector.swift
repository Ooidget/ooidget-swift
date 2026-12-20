public import Foundation

/// A method's name, as Objective-C names it (`copy:`, `run`). Swift off Apple's systems has no Objective-C, so a
/// selector is only its name, and a class answers to it through `SelectorDispatching`.
public struct Selector: Hashable, Sendable, CustomStringConvertible, ExpressibleByStringLiteral {
    public let name: String

    public init(_ name: String) { self.name = name }
    public init(stringLiteral name: String) { self.name = name }

    public var description: String { name }
}

/// What a class has in place of the Objective-C runtime's lookup: its methods by selector. An app's sources written for
/// the Mac get it from a build-time rewrite of their `@objc` methods (Tango's `objc-transform`), which also turns each
/// `#selector(...)` into `Selector("name:")`.
@MainActor public protocol SelectorDispatching: AnyObject {
    /// Calls the method the selector names with the argument; false when there is none, or the argument is not of its
    /// type.
    func _perform(_ selector: Selector, with argument: Any?) -> Bool
    func _responds(to selector: Selector) -> Bool
}

/// Whether an object has a method of that name (one of its rewritten `@objc` methods).
@MainActor func _responds(_ object: Any?, to selector: Selector) -> Bool {
    (object as? SelectorDispatching)?._responds(to: selector) ?? false
}

/// Calls the method of that name, if the object has one; whether it did.
@MainActor @discardableResult func _send(_ object: Any?, _ selector: Selector, with argument: Any?) -> Bool {
    (object as? SelectorDispatching)?._perform(selector, with: argument) ?? false
}

@MainActor extension NSObjectProtocol where Self: NSObject {
    /// Whether the object has a method of that name (one of its `@objc` methods). AppKit's standard actions are not
    /// counted: Swift cannot tell whether a class overrides one (`NSResponder._standardAction`).
    public func responds(to selector: Selector?) -> Bool {
        guard let selector else { return false }
        return _responds(self, to: selector)
    }
}

extension NSApplication {
    /// Sends an action as AppKit does: to the target when there is one; otherwise along the key window's responder
    /// chain from its first responder, then to the window's delegate, the application and its delegate. A standard action
    /// (`selectAll:`...) no one has a method for goes to the first responder, whose default passes it along the chain.
    /// Whether one took it.
    ///
    /// Not as AppKit: the main window's chain, which AppKit tries after the key window's when they differ, is not tried
    /// (there is no main window apart from the key one yet). A standard action overridden without `@objc` is found only
    /// after every responder that has it rewritten, wherever they are in the chain.
    @discardableResult public func sendAction(_ action: Selector, to target: Any?, from sender: Any?) -> Bool {
        if let target {
            return _send(target, action, with: sender)
        }
        if let found = self.target(forAction: action, to: nil, from: sender) {
            return _send(found, action, with: sender)
        }
        guard let first = keyWindow?.firstResponder, let standard = first._standardAction(action) else { return false }
        standard(sender)
        return true
    }

    /// What `sendAction(_:to:from:)` would send the action to.
    public func target(forAction action: Selector, to target: Any?, from sender: Any?) -> Any? {
        if let target { return _responds(target, to: action) ? target : nil }
        return _actionChain().first { _responds($0, to: action) }
    }

    /// The key window's responders, its delegate, the application and its delegate, in that order.
    func _actionChain() -> [NSObject] {
        var chain: [NSObject] = []
        if let window = keyWindow {
            var responder: NSResponder? = window.firstResponder
            while let current = responder, !chain.contains(where: { $0 === current }) {
                chain.append(current)
                responder = current.nextResponder
            }
            if !chain.contains(where: { $0 === window }) { chain.append(window) }
            if let delegate = window._actionDelegate { chain.append(delegate) }
        }
        chain.append(self)
        if let delegate = _actionDelegate { chain.append(delegate) }
        return chain
    }
}

extension NSResponder {
    /// Tries the action here and then along the next responders; whether one took it.
    @discardableResult public func tryToPerform(_ action: Selector, with object: Any?) -> Bool {
        var responder: NSResponder? = self
        var seen: [NSResponder] = []
        while let current = responder, !seen.contains(where: { $0 === current }) {
            if _send(current, action, with: object) { return true }
            seen.append(current)
            responder = current.nextResponder
        }
        return false
    }
}

extension NotificationCenter {
    @MainActor static let _selectorObservers = SelectorObservers()

    /// Calls the observer's method by name for each notification, on the main actor, as long as the observer lives and
    /// until it is removed. Adding the same observer, selector, name and object again replaces the registration, so it is
    /// not called twice.
    @MainActor public func addObserver(
        _ observer: Any, selector: Selector, name: Notification.Name?, object: Any?
    ) {
        guard let observer = observer as? NSObject else { return }
        Self._selectorObservers.add(observer, selector, name, object as AnyObject?, center: self)
    }

    /// Removes every registration of the observer here: its selector ones, and Foundation's.
    @MainActor public func removeObserver(_ observer: NSObject) {
        Self._selectorObservers.remove(observer, name: nil, object: nil, center: self)
        removeObserver(observer as Any)
    }

    /// Removes the observer's registrations for that name and object here (either nil: any), selector ones and
    /// Foundation's.
    @MainActor public func removeObserver(_ observer: NSObject, name: Notification.Name?, object: Any?) {
        Self._selectorObservers.remove(observer, name: name, object: object as AnyObject?, center: self)
        removeObserver(observer as Any, name: name, object: object)
    }
}

/// The registrations of `addObserver(_:selector:name:object:)`, each a Foundation observer of a block.
@MainActor final class SelectorObservers {
    private struct Key: Hashable {
        let observer: ObjectIdentifier
        let selector: Selector
        let name: Notification.Name?
        let object: ObjectIdentifier?
        let center: ObjectIdentifier
    }

    private var tokens: [Key: NSObjectProtocol] = [:]

    /// How many registrations there are (for tests).
    var count: Int { tokens.count }

    func add(
        _ observer: NSObject, _ selector: Selector, _ name: Notification.Name?, _ object: AnyObject?,
        center: NotificationCenter
    ) {
        let key = Key(
            observer: ObjectIdentifier(observer), selector: selector, name: name,
            object: object.map(ObjectIdentifier.init),
            center: ObjectIdentifier(center))
        if let old = tokens.removeValue(forKey: key) { center.removeObserver(old) }
        let weakObserver = WeakBox(observer)
        let weakCenter = WeakCenter(center)
        tokens[key] = center.addObserver(forName: name, object: object, queue: nil) { [weak self] notification in
            // (posted on another thread, it is called later on the main actor: a Mac app's observers are called on the
            //  posting thread, which AppKit's own notifications never leave)
            let posted = Posted(notification)
            let deliver = { @MainActor in
                guard let observer = weakObserver.value else {
                    if let token = self?.tokens.removeValue(forKey: key) { weakCenter.value?.removeObserver(token) }
                    return
                }
                // (removed while this waited for the main actor)
                guard self?.tokens[key] != nil else { return }
                _send(observer, selector, with: posted.notification)
            }
            if Thread.isMainThread {
                MainActor.assumeIsolated { deliver() }
            } else {
                Task { @MainActor in deliver() }
            }
        }
    }

    func remove(_ observer: NSObject, name: Notification.Name?, object: AnyObject?, center: NotificationCenter) {
        let id = ObjectIdentifier(observer)
        let object = object.map(ObjectIdentifier.init)
        let gone = tokens.keys.filter {
            $0.observer == id && $0.center == ObjectIdentifier(center) && (name == nil || $0.name == name)
                && (object == nil || $0.object == object)
        }
        for key in gone {
            if let token = tokens.removeValue(forKey: key) { center.removeObserver(token) }
        }
    }
}

private final class WeakBox: @unchecked Sendable {
    weak var value: NSObject?
    init(_ value: NSObject) { self.value = value }
}

/// The center a registration is in, not kept alive by its own block.
private final class WeakCenter: @unchecked Sendable {
    weak var value: NotificationCenter?
    init(_ value: NotificationCenter) { self.value = value }
}

/// A notification taken to the main actor; Foundation off Apple's systems does not call it `Sendable`.
private struct Posted: @unchecked Sendable {
    let notification: Notification
    init(_ notification: Notification) { self.notification = notification }
}
