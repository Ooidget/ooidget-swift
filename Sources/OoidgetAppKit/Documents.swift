public import Foundation

// MARK: Key-value observation

/// What changed in an observed property, as AppKit's observers are told.
public struct NSKeyValueObservedChange<Value> {
    public var kind = NSKeyValueChange.setting
    public var newValue: Value?
    public var oldValue: Value?
    public var isPrior = false
}

public enum NSKeyValueChange: UInt, Sendable {
    case setting = 1
    case insertion, removal, replacement
}

public struct NSKeyValueObservingOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let new = NSKeyValueObservingOptions(rawValue: 1)
    public static let old = NSKeyValueObservingOptions(rawValue: 2)
    public static let initial = NSKeyValueObservingOptions(rawValue: 4)
    public static let prior = NSKeyValueObservingOptions(rawValue: 8)
}

/// An observer of one property, until it is invalidated or let go of.
@MainActor public final class NSKeyValueObservation: NSObject {
    fileprivate var cancel: (() -> Void)?
    public func invalidate() {
        cancel?()
        cancel = nil
    }
    isolated deinit { invalidate() }
}

/// What is observed here are the properties a type says it changes (`_notify(_:)`), not every property: Swift without
/// Objective-C has no key-value coding to watch the rest. `NSApplication.effectiveAppearance` is one.
@MainActor private final class Observers {
    struct Entry {
        let id: Int
        let keyPath: AnyKeyPath
        let notify: (Any?, Any?) -> Void
    }
    static var entries: [ObjectIdentifier: [Entry]] = [:]
    static var next = 0
}

extension NSObjectProtocol where Self: NSObject {
    /// Calls `changeHandler` when `keyPath` is told to have changed (`_notify`), with the new value if `.new` is asked:
    /// `NSApp.observe(\.effectiveAppearance) { _, _ in ... }`.
    @MainActor public func observe<Value>(
        _ keyPath: KeyPath<Self, Value>, options: NSKeyValueObservingOptions = [],
        changeHandler: @escaping (Self, NSKeyValueObservedChange<Value>) -> Void
    ) -> NSKeyValueObservation {
        let key = ObjectIdentifier(self)
        Observers.next += 1
        let id = Observers.next
        let observation = NSKeyValueObservation()
        Observers.entries[key, default: []].append(
            Observers.Entry(
                id: id, keyPath: keyPath,
                notify: { [unowned self] old, new in
                    changeHandler(
                        self,
                        NSKeyValueObservedChange(
                            newValue: options.contains(.new) ? new as? Value : nil,
                            oldValue: options.contains(.old) ? old as? Value : nil))
                }))
        observation.cancel = { Observers.entries[key]?.removeAll { $0.id == id } }
        if options.contains(.initial) {
            changeHandler(
                self, NSKeyValueObservedChange(newValue: options.contains(.new) ? self[keyPath: keyPath] : nil))
        }
        return observation
    }

    /// Tells the observers of `keyPath` that it changed.
    @MainActor public func _notify<Value>(_ keyPath: KeyPath<Self, Value>, old: Value? = nil) {
        for entry in Observers.entries[ObjectIdentifier(self)] ?? [] where entry.keyPath == keyPath {
            entry.notify(old, self[keyPath: keyPath])
        }
    }
}

// MARK: Documents

/// The app's open documents, and the ones it was last given. The documents themselves (`NSDocument`) are the app's: this
/// keeps the list, and asks the app's delegate to open or make one through `_Desktop`.
@MainActor open class NSDocumentController: NSObject {
    public static let shared = NSDocumentController()

    open private(set) var recentDocumentURLs: [URL] = []
    open var maximumRecentDocumentCount = 10

    open func noteNewRecentDocumentURL(_ url: URL) {
        recentDocumentURLs.removeAll { $0 == url }
        recentDocumentURLs.insert(url, at: 0)
        if recentDocumentURLs.count > maximumRecentDocumentCount {
            recentDocumentURLs.removeLast(recentDocumentURLs.count - maximumRecentDocumentCount)
        }
    }

    open func clearRecentDocuments(_ sender: Any?) { recentDocumentURLs = [] }

    /// Makes an untitled document: what the app does for "New" (`_Desktop.newDocument`).
    open func newDocument(_ sender: Any?) { _Desktop.newDocument?() }

    /// Asks which to open and opens it (`_Desktop.openDocument`, with a file panel's answer).
    open func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        // (a document that is a folder, a package, is chosen as a folder: a file chooser would only go into it)
        if _Desktop.documentsArePackages {
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
        }
        guard panel.runModal() == .OK else { return }
        for url in panel.urls { openDocument(withContentsOf: url, display: true) { _, _, _ in } }
    }

    open func openDocument(
        withContentsOf url: URL, display displayDocument: Bool,
        completionHandler: @escaping (AnyObject?, Bool, Error?) -> Void
    ) {
        guard let open = _Desktop.openDocument else {
            completionHandler(nil, false, CocoaError(.fileReadUnsupportedScheme))
            return
        }
        noteNewRecentDocumentURL(url)
        open(url, displayDocument, completionHandler)
    }

    /// A copy of a file opened as a new, unsaved document (as "Duplicate" and a gallery's examples do).
    @discardableResult open func duplicateDocument(
        withContentsOf url: URL, copying duplicateByCopying: Bool, displayName displayNameOrNil: String?
    ) throws -> AnyObject {
        guard let duplicate = _Desktop.duplicateDocument else { throw CocoaError(.fileReadUnsupportedScheme) }
        return try duplicate(url, duplicateByCopying, displayNameOrNil)
    }
}
