public import Foundation
public import OoidgetKit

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

    public static func _report(_ what: String) {
        FileHandle.standardError.write(Data("ooidget adapters: \(what)\n".utf8))
    }
}

/// The clipboard. Writing goes to the system's; reading gives only what this process wrote, as the host has no call
/// that reads another program's.
@MainActor public final class NSPasteboard {
    public struct PasteboardType: Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let string = PasteboardType(rawValue: "public.utf8-plain-text")
    }
    public static let general = NSPasteboard()
    private var written: [PasteboardType: String] = [:]

    @discardableResult public func clearContents() -> Int {
        written = [:]
        return 0
    }
    @discardableResult public func setString(_ string: String, forType type: PasteboardType) -> Bool {
        written[type] = string
        guard type == .string else { return true }
        let taken = _Desktop.copy?(string) ?? false
        if !taken { _Desktop._report("the system's clipboard took nothing: the text is pasted within this app only") }
        return taken
    }
    public func string(forType type: PasteboardType) -> String? { written[type] }
}

@MainActor public final class NSWorkspace {
    public static let shared = NSWorkspace()
    /// The first of the files shown in the file manager.
    public func activateFileViewerSelecting(_ urls: [URL]) {
        guard let first = urls.first else { return }
        guard let reveal = _Desktop.reveal else { return _Desktop._report("no window to reveal \(first.path) from") }
        reveal(first)
    }
    @discardableResult public func open(_ url: URL) -> Bool { _Desktop.open(url) }
}

extension URL {
    /// Linux has no security scopes: as on a Mac for a URL that carries none, nothing is held and nothing released.
    public func startAccessingSecurityScopedResource() -> Bool { false }
    public func stopAccessingSecurityScopedResource() {}
}
