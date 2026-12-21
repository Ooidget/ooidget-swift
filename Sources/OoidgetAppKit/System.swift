public import Foundation
public import OoidgetKit
public import OoidgetUTType

/// What the adapters reach the desktop through: set by whoever shows a window; replaced by tests.
@MainActor public enum _Desktop {
    /// Text onto the system's clipboard; false when it did not take it.
    public static var copy: ((String) -> Bool)?
    /// A file shown in the file manager.
    public static var reveal: ((URL) -> Void)?
    /// A web address opened in the person's browser.
    public static var open: (URL) -> Bool = { url in
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["xdg-open", url.absoluteString]
        process.standardInput = FileHandle.nullDevice
        // (it runs even where it is missing or finds nothing to open with, and says so only as it ends)
        process.terminationHandler = { ended in
            guard ended.terminationStatus != 0 else { return }
            let what = "xdg-open could not open \(url.absoluteString) (status \(ended.terminationStatus))\n"
            FileHandle.standardError.write(Data("ooidget adapters: \(what)".utf8))
        }
        do {
            try process.run()
            return true
        } catch {
            _report("could not open \(url.absoluteString): \(error)")
            return false
        }
    }

    /// Shows a menu where it is asked for and says which item was chosen; nil when none is (or nothing shows menus).
    public static var popUp: ((NSMenu, CGPoint, NSView?) -> NSMenuItem?)?
    /// A menu drawn in the view's window, which performs what is chosen; `closed` once it is gone.
    public static var showMenu: ((NSMenu, CGPoint, NSView, _ closed: @escaping @MainActor () -> Void) -> Void)?
    /// A symbol's stand-in: what draws it in a rect of a context, in a colour; nil for a name with none.
    public static var symbol: ((String) -> (@MainActor (CGContext, CGRect, CGColor) -> Void)?)?
    /// Asks an alert's question and says how it was answered. Without it, the last button answers.
    public static var runAlert: ((NSAlert) -> NSApplication.ModalResponse)?
    /// Shows a file panel and says what it chose; empty for none. Without it, a panel is cancelled.
    public static var runFilePanel: ((NSSavePanel) -> [URL])?
    /// Shows a file panel without waiting, and tells what it chose (empty for none) when it is answered.
    public static var beginFilePanel: ((NSSavePanel, @escaping ([URL]) -> Void) -> Void)?
    /// The pointer's shape over the window.
    public static var setCursor: ((NSCursor) -> Void)?
    /// A sound from a file; whether it played.
    public static var playSound: ((String) -> Bool)?
    /// The desktop's beep.
    public static var beep: (() -> Void)?
    /// Makes an untitled document, as the app does for New.
    public static var newDocument: (() -> Void)?
    /// Opens a file as a document; told how it went.
    public static var openDocument: ((URL, Bool, @escaping (AnyObject?, Bool, Error?) -> Void) -> Void)?
    /// Opens a copy of a file as an unsaved document.
    public static var duplicateDocument: ((URL, Bool, String?) throws -> AnyObject)?
    /// Whether the app's documents are folders (packages).
    public static var documentsArePackages = false

    public static func _report(_ what: String) {
        FileHandle.standardError.write(Data("ooidget adapters: \(what)\n".utf8))
    }
}

/// The clipboard. Writing text goes to the system's; reading gives only what this process wrote, as the host has no call
/// that reads another program's. Other kinds (pictures, an app's own) are kept here and go no further.
@MainActor public final class NSPasteboard {
    public struct PasteboardType: Hashable, Sendable, ExpressibleByStringLiteral {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(_ rawValue: String) { self.rawValue = rawValue }
        public init(stringLiteral value: String) { rawValue = value }
        public static let string = PasteboardType(rawValue: "public.utf8-plain-text")
        public static let fileURL = PasteboardType(rawValue: "public.file-url")
        // swift-format-ignore: AlwaysUseLowerCamelCase
        public static let URL = PasteboardType(rawValue: "public.url")
        public static let png = PasteboardType(rawValue: "public.png")
        public static let tiff = PasteboardType(rawValue: "public.tiff")
        public static let pdf = PasteboardType(rawValue: "com.adobe.pdf")
        public static let html = PasteboardType(rawValue: "public.html")
        public static let rtf = PasteboardType(rawValue: "public.rtf")
    }

    public struct ReadingOptionKey: Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let urlReadingFileURLsOnly = ReadingOptionKey(rawValue: "NSPasteboardURLReadingFileURLsOnlyKey")
        public static let urlReadingContentsConformToTypes = ReadingOptionKey(
            rawValue: "NSPasteboardURLReadingContentsConformToTypesKey")
    }

    public static let general = NSPasteboard()
    public init() {}

    /// A pasteboard of an app's own, by name (a drag's, or a private one): kept apart from the general one.
    public init(name: String) {}
    public static func withUniqueName() -> NSPasteboard { NSPasteboard() }

    private var written: [PasteboardType: Data] = [:]
    /// Bumped by each clear, as AppKit's `changeCount` is.
    public private(set) var changeCount = 0

    public var types: [PasteboardType]? { written.isEmpty ? nil : Array(written.keys) }

    public var pasteboardItems: [NSPasteboardItem]? {
        guard !written.isEmpty else { return nil }
        let item = NSPasteboardItem()
        for (type, data) in written { item.setData(data, forType: type) }
        return [item]
    }

    public func canReadObject(forClasses classArray: [AnyClass], options: [ReadingOptionKey: Any]? = nil) -> Bool {
        readObjects(forClasses: classArray, options: options)?.isEmpty == false
    }

    @discardableResult public func clearContents() -> Int {
        written = [:]
        changeCount += 1
        return changeCount
    }

    @discardableResult public func setString(_ string: String, forType type: PasteboardType) -> Bool {
        written[type] = Data(string.utf8)
        guard type == .string else { return true }
        let taken = _Desktop.copy?(string) ?? false
        if !taken { _Desktop._report("the system's clipboard took nothing: the text is pasted within this app only") }
        return taken
    }

    @discardableResult public func setData(_ data: Data?, forType type: PasteboardType) -> Bool {
        written[type] = data
        return data != nil
    }

    public func string(forType type: PasteboardType) -> String? {
        written[type].flatMap { String(data: $0, encoding: .utf8) }
    }

    public func data(forType type: PasteboardType) -> Data? { written[type] }

    /// The first of the types that is on the pasteboard.
    public func availableType(from types: [PasteboardType]) -> PasteboardType? { types.first { written[$0] != nil } }

    /// Files and addresses as URLs (`NSURL.self`) or text (`NSString.self`), where they are on the pasteboard.
    public func readObjects(forClasses classArray: [AnyClass], options: [ReadingOptionKey: Any]? = nil) -> [Any]? {
        var found: [Any] = []
        let wantsURLs = classArray.contains { $0 == NSURL.self }
        let filesOnly = (options?[.urlReadingFileURLsOnly] as? Bool) ?? false
        if wantsURLs {
            for type in [PasteboardType.fileURL] + (filesOnly ? [] : [.URL]) {
                if let text = string(forType: type), let url = URL(string: text) { found.append(url as NSURL) }
            }
        }
        if classArray.contains(where: { $0 == NSString.self }), let text = string(forType: .string) {
            found.append(text as NSString)
        }
        return found.isEmpty ? nil : found
    }

    @discardableResult public func writeObjects(_ objects: [any NSPasteboardWriting]) -> Bool {
        for object in objects { _ = object._write(to: self) }
        return true
    }
}

/// One item on a pasteboard: the kinds of data it carries.
@MainActor public final class NSPasteboardItem: NSObject {
    private var values: [NSPasteboard.PasteboardType: Data] = [:]
    public override init() { super.init() }
    public var types: [NSPasteboard.PasteboardType] { Array(values.keys) }
    public func setData(_ data: Data, forType type: NSPasteboard.PasteboardType) { values[type] = data }
    public func setString(_ string: String, forType type: NSPasteboard.PasteboardType) {
        values[type] = Data(string.utf8)
    }
    public func data(forType type: NSPasteboard.PasteboardType) -> Data? { values[type] }
    public func string(forType type: NSPasteboard.PasteboardType) -> String? {
        values[type].flatMap { String(data: $0, encoding: .utf8) }
    }
}

/// What can be put on a pasteboard as itself: a string, a URL.
@MainActor public protocol NSPasteboardWriting {
    func _write(to pasteboard: NSPasteboard) -> Bool
}

extension NSString: NSPasteboardWriting {
    public func _write(to pasteboard: NSPasteboard) -> Bool {
        MainActor.assumeIsolated { pasteboard.setString(self as String, forType: .string) }
    }
}

extension NSURL: NSPasteboardWriting {
    public func _write(to pasteboard: NSPasteboard) -> Bool {
        MainActor.assumeIsolated {
            pasteboard.setString(absoluteString ?? "", forType: isFileURL ? .fileURL : .URL)
        }
    }
}

@MainActor public final class NSWorkspace {
    public static let shared = NSWorkspace()
    static let center = NotificationCenter()
    /// The first of the files shown in the file manager.
    public func activateFileViewerSelecting(_ urls: [URL]) {
        guard let first = urls.first else { return }
        guard let reveal = _Desktop.reveal else { return _Desktop._report("no window to reveal \(first.path) from") }
        reveal(first)
    }
    @discardableResult public func open(_ url: URL) -> Bool { _Desktop.open(url) }
    public func icon(forFile fullPath: String) -> NSImage {
        NSImage(size: CGSize(width: 128, height: 128))
    }
    public func icon(for content: UTType) -> NSImage {
        NSImage(size: CGSize(width: 128, height: 128))
    }
}

extension URL {
    /// Linux has no security scopes: as on a Mac for a URL that carries none, nothing is held and nothing released.
    public func startAccessingSecurityScopedResource() -> Bool { false }
    public func stopAccessingSecurityScopedResource() {}
}
