public import Foundation

/// What a menu asks of whoever it is shown for: AppKit's.
@MainActor public protocol NSMenuItemValidation: AnyObject {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool
}

@MainActor public protocol NSMenuDelegate: AnyObject {
    func menuNeedsUpdate(_ menu: NSMenu)
    func menuWillOpen(_ menu: NSMenu)
    func menuDidClose(_ menu: NSMenu)
}

extension NSMenuDelegate {
    public func menuNeedsUpdate(_ menu: NSMenu) {}
    public func menuWillOpen(_ menu: NSMenu) {}
    public func menuDidClose(_ menu: NSMenu) {}
}

/// One entry of a menu, with the action it sends and where it sends it.
@MainActor open class NSMenuItem: NSObject {
    public typealias StateValue = NSControl.StateValue

    public init(title: String, action: Selector?, keyEquivalent: String) {
        self.title = title
        self.action = action
        self.keyEquivalent = keyEquivalent
        super.init()
    }

    public convenience init(title: String, action: Selector?, keyEquivalent: String, modifier: NSEvent.ModifierFlags) {
        self.init(title: title, action: action, keyEquivalent: keyEquivalent)
        keyEquivalentModifierMask = modifier
    }

    open class func separator() -> NSMenuItem {
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        item.isSeparatorItem = true
        return item
    }

    open var title: String
    open var action: Selector?
    /// Where the action is sent: nil, along the responder chain from the first responder.
    open weak var target: AnyObject?
    open var keyEquivalent: String
    open var keyEquivalentModifierMask: NSEvent.ModifierFlags = .command
    open var representedObject: Any?
    open var state = StateValue.off
    open var isEnabled = true
    open var isHidden = false
    open var tag = 0
    open var indentationLevel = 0
    open var toolTip: String?
    open var image: NSImage?
    open var isAlternate = false
    open private(set) var isSeparatorItem = false
    open weak var menu: NSMenu?
    open var submenu: NSMenu? {
        didSet {
            oldValue?.supermenu = nil
            submenu?.supermenu = menu
        }
    }
    open var hasSubmenu: Bool { submenu != nil }

    /// Sends the action, as AppKit does when the item is chosen (nothing for an item with none).
    open func _perform() {
        guard isEnabled, let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }
}

/// A list of items, for a context menu or a menu bar's menu.
@MainActor open class NSMenu: NSObject {
    public init(title: String) {
        self.title = title
        super.init()
    }

    public override convenience init() { self.init(title: "") }

    open var title: String
    open private(set) var items: [NSMenuItem] = []
    open weak var delegate: (any NSMenuDelegate)?
    open weak var supermenu: NSMenu?
    /// Whether items with a target (or none, along the chain) that cannot take their action are disabled for the menu.
    open var autoenablesItems = true
    open var minimumWidth: CGFloat = 0
    open var showsStateColumn = true
    open var numberOfItems: Int { items.count }

    open func addItem(_ newItem: NSMenuItem) { insertItem(newItem, at: items.count) }

    open func insertItem(_ newItem: NSMenuItem, at index: Int) {
        precondition(newItem.menu == nil, "an item is in one menu at a time")
        items.insert(newItem, at: min(max(index, 0), items.count))
        newItem.menu = self
        newItem.submenu?.supermenu = self
    }

    @discardableResult open func addItem(withTitle title: String, action: Selector?, keyEquivalent: String)
        -> NSMenuItem
    {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        addItem(item)
        return item
    }

    open func removeItem(_ item: NSMenuItem) {
        guard let index = items.firstIndex(where: { $0 === item }) else { return }
        removeItem(at: index)
    }

    open func removeItem(at index: Int) {
        guard items.indices.contains(index) else { return }
        let item = items.remove(at: index)
        item.menu = nil
    }

    open func removeAllItems() { while !items.isEmpty { removeItem(at: items.count - 1) } }
    open func item(at index: Int) -> NSMenuItem? { items.indices.contains(index) ? items[index] : nil }
    open func item(withTitle title: String) -> NSMenuItem? { items.first { $0.title == title } }
    open func item(withTag tag: Int) -> NSMenuItem? { items.first { $0.tag == tag } }
    open func index(of item: NSMenuItem) -> Int { items.firstIndex { $0 === item } ?? -1 }

    /// Asks the delegate for what it shows, and enables or disables each item as its target says it can take it.
    open func update() {
        delegate?.menuNeedsUpdate(self)
        guard autoenablesItems else { return }
        for item in items where !item.isSeparatorItem {
            guard let action = item.action else {
                // (a title that opens a submenu is on; one with nothing to do is off)
                item.isEnabled = item.submenu != nil
                continue
            }
            let receiver: Any? =
                item.target.flatMap { _responds($0, to: action) ? $0 : nil }
                ?? (item.target == nil ? NSApp.target(forAction: action, to: nil, from: item) : nil)
            if let validation = receiver as? NSMenuItemValidation {
                item.isEnabled = validation.validateMenuItem(item)
            } else {
                item.isEnabled = receiver != nil
            }
        }
        for item in items { item.submenu?.update() }
    }

    /// Shows the menu at a point of a view. With a menu of the host's own (`_Desktop.popUp`) the call waits and returns
    /// whether an item was chosen. Drawn in the window (`_Desktop.showMenu`) it returns at once, with false, and the
    /// item chosen later is performed then.
    @discardableResult open func popUp(positioning item: NSMenuItem?, at location: CGPoint, in view: NSView?) -> Bool {
        update()
        delegate?.menuWillOpen(self)
        if let popUp = _Desktop.popUp {
            defer { delegate?.menuDidClose(self) }
            guard let chosen = popUp(self, location, view) else { return false }
            chosen._perform()
            return true
        }
        guard let view, let show = _Desktop.showMenu else {
            _Desktop._report("a menu is not shown: there is no window to show it in")
            delegate?.menuDidClose(self)
            return false
        }
        // (held until it is closed, as the menu on screen is)
        show(self, location, view) { self.delegate?.menuDidClose(self) }
        return false
    }

    open class func popUpContextMenu(_ menu: NSMenu, with event: NSEvent, for view: NSView) {
        let at = view.convert(event.locationInWindow, from: nil)
        menu.popUp(positioning: nil, at: at, in: view)
    }
}
