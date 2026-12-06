public import Foundation
public import OoidgetUTType

extension NSApplication {
    /// How a modal loop ended: a panel's button, or an alert's.
    public struct ModalResponse: RawRepresentable, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        // swift-format-ignore: AlwaysUseLowerCamelCase
        public static let OK = ModalResponse(rawValue: 1)
        public static let cancel = ModalResponse(rawValue: 0)
        public static let stop = ModalResponse(rawValue: -1000)
        public static let abort = ModalResponse(rawValue: -1001)
        public static let `continue` = ModalResponse(rawValue: -1002)
        public static let alertFirstButtonReturn = ModalResponse(rawValue: 1000)
        public static let alertSecondButtonReturn = ModalResponse(rawValue: 1001)
        public static let alertThirdButtonReturn = ModalResponse(rawValue: 1002)
    }
}

/// A view that sends an action: the least of AppKit's controls the app's sources name.
@MainActor open class NSControl: NSView {
    public struct StateValue: RawRepresentable, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let mixed = StateValue(rawValue: -1)
        public static let off = StateValue(rawValue: 0)
        public static let on = StateValue(rawValue: 1)
    }

    open weak var target: AnyObject?
    open var action: Selector?
    open var isEnabled = true
    open var stringValue = ""
    open var intValue: Int32 = 0
    open var doubleValue = 0.0
    open var tag = 0
    open var font: NSFont?
    open var toolTip: String?

    /// Sends the action to the target, as the control does when it is used.
    @discardableResult open func sendAction(_ action: Selector?, to target: Any?) -> Bool {
        guard let action else { return false }
        return NSApp.sendAction(action, to: target, from: self)
    }
}

@MainActor open class NSButton: NSControl {
    open var title = ""
    open var keyEquivalent = ""
    open var state = NSControl.StateValue.off
    open var image: NSImage?
    open var isBordered = true
    open var bezelStyle = 1

    public convenience init(title: String, target: AnyObject?, action: Selector?) {
        self.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
    }
}

/// A question the app asks, with buttons. No dialog is drawn yet: `runModal()` and `beginSheetModal` answer through
/// `_Desktop.runAlert` when something shows alerts, and otherwise with the last button, which is the one that declines.
@MainActor open class NSAlert: NSObject {
    public enum Style: UInt, Sendable {
        case warning = 0
        case informational = 1
        case critical = 2
    }

    public override init() { super.init() }

    open var messageText = ""
    open var informativeText = ""
    open var alertStyle = Style.warning
    open var icon: NSImage?
    open var accessoryView: NSView?
    open var showsHelp = false
    open var showsSuppressionButton = false
    open private(set) var buttons: [NSButton] = []
    open weak var delegate: AnyObject?

    @discardableResult open func addButton(withTitle title: String) -> NSButton {
        let button = NSButton(title: title, target: nil, action: nil)
        // (the first is the default, answering Return)
        if buttons.isEmpty { button.keyEquivalent = "\r" }
        buttons.append(button)
        return button
    }

    /// The window the alert is in: made when asked for, as large as its text.
    open private(set) lazy var window: NSWindow = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 420, height: 160))

    /// Asks, and waits for the answer.
    @discardableResult open func runModal() -> NSApplication.ModalResponse {
        if let answer = _Desktop.runAlert { return answer(self) }
        // (no dialog is drawn: the button that declines answers, a "Cancel" or else the last; none given is AppKit's "OK")
        let declining = buttons.firstIndex { $0.title == "Cancel" } ?? max(buttons.count, 1) - 1
        _Desktop._report("an alert is not shown (\"\(messageText)\"): answered with its button \(declining + 1)")
        return NSApplication.ModalResponse(rawValue: 1000 + declining)
    }

    open func beginSheetModal(
        for sheetWindow: NSWindow, completionHandler handler: ((NSApplication.ModalResponse) -> Void)? = nil
    ) {
        let answer = runModal()
        guard let handler else { return }
        // (AppKit calls it later, from its loop)
        Task { @MainActor in handler(answer) }
    }
}

/// A panel that chooses where a file is saved, or (`NSOpenPanel`) which files are opened: the desktop's dialog, through
/// `_Desktop.runFilePanel`. Without one, it is cancelled.
@MainActor open class NSSavePanel: NSObject {
    public override init() { super.init() }

    open var title: String?
    open var message: String?
    open var prompt: String?
    open var nameFieldStringValue = ""
    open var nameFieldLabel: String?
    open var directoryURL: URL?
    open var allowedContentTypes: [UTType] = []
    open var allowsOtherFileTypes = false
    open var canCreateDirectories = true
    open var showsHiddenFiles = false
    open var isExtensionHidden = true
    open var accessoryView: NSView?
    /// What the panel chose: the file's place.
    open var url: URL? { _chosen.first }
    open var _chosen: [URL] = []

    /// Asks, and waits for the answer.
    @discardableResult open func runModal() -> NSApplication.ModalResponse {
        _chosen = _named(_Desktop.runFilePanel?(self) ?? [])
        return _chosen.isEmpty ? .cancel : .OK
    }

    /// A file chosen to be saved gets the extension of the first kind allowed when its name has none of them, as AppKit
    /// adds it (unless the panel allows other kinds).
    open func _named(_ urls: [URL]) -> [URL] {
        guard self is NSOpenPanel == false, !allowsOtherFileTypes,
            let first = allowedContentTypes.first?.preferredFilenameExtension
        else { return urls }
        let allowed = Set(allowedContentTypes.flatMap(\._allExtensions))
        return urls.map { url in
            allowed.contains(url.pathExtension.lowercased()) ? url : url.appendingPathExtension(first)
        }
    }

    open func begin(completionHandler handler: @escaping (NSApplication.ModalResponse) -> Void) {
        // (without waiting where the desktop's dialog can answer later; else as `runModal`, and told after)
        guard let begin = _Desktop.beginFilePanel else {
            let answer = runModal()
            Task { @MainActor in handler(answer) }
            return
        }
        begin(self) { [self] chosen in
            _chosen = chosen
            handler(chosen.isEmpty ? .cancel : .OK)
        }
    }

    open func beginSheetModal(
        for window: NSWindow, completionHandler handler: ((NSApplication.ModalResponse) -> Void)? = nil
    ) {
        begin { handler?($0) }
    }
}

@MainActor open class NSOpenPanel: NSSavePanel {
    open var canChooseFiles = true
    open var canChooseDirectories = false
    open var allowsMultipleSelection = false
    open var resolvesAliases = true
    open var canDownloadUbiquitousContents = true
    open var urls: [URL] { _chosen }
}

/// The colour panel, shared. It shows nothing yet, so the colour never changes by itself; a change made to `color` is
/// sent to the target's action, as the panel does when a colour is picked.
@MainActor open class NSColorPanel: NSObject {
    public static let shared = NSColorPanel()
    open var showsAlpha = false
    open var isContinuous = true
    open private(set) var isVisible = false
    open private(set) weak var target: AnyObject?
    open private(set) var action: Selector?
    open var color = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

    open func setTarget(_ target: AnyObject?) { self.target = target }
    open func setAction(_ action: Selector?) { self.action = action }
    open func orderFront(_ sender: Any?) { isVisible = true }
    open func orderOut(_ sender: Any?) { isVisible = false }
    open func close() { isVisible = false }

    /// Picks a colour, as the person does in the panel.
    open func _pick(_ picked: NSColor) {
        color = picked
        guard let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }
}
