public import Foundation
import Observation
import OoidgetAppKit
import OoidgetUTType

/// One open document: its undo manager, where it is saved, and the saving. As on the Mac, a document that has a file is
/// saved as it is changed; one that has none yet is saved when asked (Ctrl+S), to a file the person chooses, and until
/// then is kept as a draft, so that closing its window loses nothing.
@Observable @MainActor final class DocumentSession<Document: ReferenceFileDocument> {
    let document: Document
    let undo = UndoManager()
    private(set) var url: URL?
    /// A new document's name, until it has a file.
    private let untitled: String
    /// What the window is titled: the file's name without its extension, as a Mac shows it unless told otherwise.
    var title: String { url?.deletingPathExtension().lastPathComponent ?? untitled }
    /// The file as it was when last read or written: one that differs was changed by something else.
    private var stamp: [String: Date] = [:]
    private var unsaved = false
    private var pending: Task<Void, Never>?
    /// Where an unsaved new document is kept.
    private(set) var draft: URL?
    var draftFolder: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(ProcessInfo.processInfo.processName)
        .appendingPathComponent("Drafts")
    /// Whether a file may be saved to (another window may have it), and what to do once the document has a new one.
    var mayUse: (URL) -> Bool = { _ in true }
    var moved: (URL?, URL) -> Void = { _, _ in }
    /// Where a first save goes, asked of the person.
    var chooseFile: () -> URL? = {
        let panel = NSSavePanel()
        panel.allowedContentTypes = Document.writableContentTypes
        // (the extension in the name offered, so that the dialog asks about the file that will be written)
        let ending = Document.writableContentTypes.first?.preferredFilenameExtension
        panel.nameFieldStringValue = ending.map { "Untitled.\($0)" } ?? "Untitled"
        return panel.runModal() == .OK ? panel.url : nil
    }
    /// How long after a change a document is written: changes in a row are one write.
    var delay = Duration.milliseconds(800)

    init(document: Document, url: URL?, untitled: String = "Untitled") {
        self.untitled = untitled
        self.document = document
        self.url = url
        if let url { stamp = Self.stamped(url) }
        undo._onChange = { [weak self] in self?.changed() }
    }

    func changed() {
        unsaved = true
        pending?.cancel()
        let delay = delay
        pending = Task { [weak self] in
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { self?.autosave() }
        }
    }

    /// Writes what has changed where it can go without asking: its file, or its draft.
    private func autosave() {
        pending?.cancel()
        pending = nil
        guard unsaved else { return }
        if let url {
            guard Self.stamped(url) == stamp else {
                // (the other's work is left as it is, and ours is kept beside it)
                _Desktop._report("\(url.path) was changed by something else: it is not written over")
                return keepDraft()
            }
            if write(to: url) {
                stamp = Self.stamped(url)
                unsaved = false
            } else {
                keepDraft()
            }
        } else {
            keepDraft()
        }
    }

    private func keepDraft() {
        let ending = Document.writableContentTypes.first?.preferredFilenameExtension ?? "document"
        let name = url?.deletingPathExtension().lastPathComponent ?? "Untitled"
        let target = draft ?? draftFolder.appendingPathComponent("\(name)-\(UUID().uuidString.prefix(8)).\(ending)")
        do {
            try FileManager.default.createDirectory(at: draftFolder, withIntermediateDirectories: true)
        } catch {
            return _Desktop._report("no folder for drafts: \(error.localizedDescription)")
        }
        if write(to: target) { draft = target }
    }

    /// Saves as asked: to the document's file, or to one the person chooses.
    func save() {
        pending?.cancel()
        pending = nil
        guard let target = url ?? chooseFile() else { return }
        guard target == url || mayUse(target) else {
            return _Desktop._report("\(target.path) is open in another window: not saved over it")
        }
        guard write(to: target) else { return }
        let old = url
        url = target
        stamp = Self.stamped(target)
        unsaved = false
        if let draft { try? FileManager.default.removeItem(at: draft) }
        draft = nil
        if old != target { moved(old, target) }
    }

    /// Writes the document; a failure is said, and is false.
    private func write(to target: URL) -> Bool {
        do {
            let kind = Document.writableContentTypes.first ?? .data
            let snapshot = try document.snapshot(contentType: kind)
            let wrapper = try document.fileWrapper(
                snapshot: snapshot, configuration: FileDocumentWriteConfiguration(existingFile: nil, contentType: kind))
            try wrapper._write(to: target)
            return true
        } catch {
            _Desktop._report("\(target.path) was not saved: \(error.localizedDescription)")
            return false
        }
    }

    /// The window's close was asked for from outside (its own close button, the compositor): what changed is written,
    /// and a document with no file yet is saved where the person says, as the Mac asks before closing one that was never
    /// saved. False keeps the window open (the save was cancelled); true lets it close.
    func closeRequested() -> Bool {
        // (a change of this turn is still in its group, not yet told of)
        undo._closeEventGroup()
        if url == nil, unsaved {
            save()
            return url != nil
        }
        close()
        return true
    }

    /// The window is closing: what has changed is written now, a new document to its draft.
    func close() {
        // (a change of this turn is still in its group, not yet told of)
        undo._closeEventGroup()
        autosave()
        if let draft, unsaved { _Desktop._report("unsaved changes are kept in \(draft.path)") }
    }

    /// When the file, and what is directly in it for a package, were last changed.
    private static func stamped(_ url: URL) -> [String: Date] {
        let files = FileManager.default
        let real = url.resolvingSymlinksInPath()
        let inside = (try? files.contentsOfDirectory(atPath: real.path)) ?? []
        var found: [String: Date] = [:]
        for name in [""] + inside {
            let path = name.isEmpty ? real.path : real.appendingPathComponent(name).path
            found[name] = (try? files.attributesOfItem(atPath: path))?[.modificationDate] as? Date
        }
        return found
    }
}
