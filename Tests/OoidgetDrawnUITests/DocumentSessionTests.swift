import Foundation
import Observation
import OoidgetAppKit
import OoidgetTesting
import OoidgetUTType
import Testing

@testable import OoidgetDrawnUI

nonisolated final class TextDocument: ReferenceFileDocument, @unchecked Sendable {
    static let readableContentTypes: [UTType] = [.data]
    var text = "first"
    init() {}
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.data, as: UTF8.self)
    }
    func snapshot(contentType: UTType) throws -> String { text }
    func fileWrapper(snapshot: String, configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(data: Data(snapshot.utf8))
    }

    @MainActor func edit(_ new: String, _ undo: UndoManager) {
        let old = text
        undo.beginUndoGrouping()
        undo.registerUndo(withTarget: self) { document in MainActor.assumeIsolated { document.edit(old, undo) } }
        text = new
        undo.endUndoGrouping()
    }
}

@Suite @MainActor struct DocumentSessionTests {
    private func wait(_ done: () -> Bool) async throws {
        for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(10)) }
    }

    private func read(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }

    /// A document with a file is written as it is changed and undone; closing writes what is waiting.
    @Test func aDocumentWithAFileSavesItsChanges() async throws {
        let folder = try TemporaryFolder(prefix: "ooidget-document")
        let file = folder.url.appendingPathComponent("a.txt")
        let document = TextDocument()
        let session = DocumentSession(document: document, url: file)
        session.delay = .milliseconds(10)
        document.edit("second", session.undo)
        #expect(read(file) == nil)
        try await wait { read(file) == "second" }
        #expect(read(file) == "second")
        session.undo.undo()
        session.close()
        #expect(read(file) == "first")
    }

    /// A window is titled with its file's name, or the new document's; a first save retitles it.
    @Test func theTitleFollowsTheFileSaved() throws {
        let folder = try TemporaryFolder(prefix: "ooidget-document")
        let file = folder.url.appendingPathComponent("Named.txt")
        #expect(DocumentSession(document: TextDocument(), url: file).title == "Named")
        #expect(DocumentSession(document: TextDocument(), url: nil).title == "Untitled")
        let session = DocumentSession(document: TextDocument(), url: nil, untitled: "Untitled (Pinch copy)")
        session.chooseFile = { file }
        let view = try Driven(
            NavigationSplitView {
                Text("side")
            } detail: {
                Text("detail")
            }.documentTitle { session.title },
            size: CGSize(width: 900, height: 400))
        #expect(view.texts.contains("Untitled (Pinch copy)"))
        // (a window draws again for what its frame read and is told has changed)
        nonisolated(unsafe) var told = false
        withObservationTracking {
            _ = session.title
        } onChange: {
            told = true
        }
        session.save()
        #expect(told)
        #expect(view.texts.contains("Named") && !view.texts.contains("Untitled (Pinch copy)"), "\(view.texts)")
    }

    /// A window's close: a changed document with no file asks where it is saved first, and stays open if that is
    /// cancelled; one with a file, or with nothing changed, closes at once.
    @Test func closingAsksWhereOnlyForAChangedNewDocument() throws {
        let folder = try TemporaryFolder(prefix: "ooidget-document")
        let file = folder.url.appendingPathComponent("e.txt")
        let document = TextDocument()
        let session = DocumentSession(document: document, url: nil)
        session.draftFolder = folder.url.appendingPathComponent("drafts")
        var asked = 0
        session.chooseFile = {
            asked += 1
            return nil
        }
        #expect(session.closeRequested())
        #expect(asked == 0)
        document.edit("second", session.undo)
        #expect(!session.closeRequested())
        #expect(asked == 1)
        session.chooseFile = {
            asked += 1
            return file
        }
        #expect(session.closeRequested())
        #expect(asked == 2 && read(file) == "second" && session.url == file)

        let saved = TextDocument()
        let fromFile = DocumentSession(document: saved, url: file, untitled: "e")
        fromFile.chooseFile = {
            Issue.record("a document with a file asks nothing")
            return nil
        }
        saved.edit("third", fromFile.undo)
        #expect(fromFile.closeRequested())
        #expect(read(file) == "third")
    }

    /// A new document is written only when asked, to the file chosen.
    @Test func aNewDocumentAsksWhereOnlyWhenSaved() async throws {
        let folder = try TemporaryFolder(prefix: "ooidget-document")
        let file = folder.url.appendingPathComponent("b.txt")
        let document = TextDocument()
        let session = DocumentSession(document: document, url: nil)
        var asked = 0
        session.chooseFile = {
            asked += 1
            return file
        }
        session.delay = .milliseconds(10)
        session.draftFolder = folder.url.appendingPathComponent("drafts")
        document.edit("second", session.undo)
        try await wait { session.draft != nil }
        #expect(asked == 0 && read(file) == nil)
        let draft = try #require(session.draft)
        #expect(read(draft) == "second")
        session.save()
        #expect(asked == 1 && read(file) == "second" && session.url == file)
        #expect(read(draft) == nil)
    }

    /// What something else wrote is not written over: our changes go to a draft.
    @Test func aFileChangedOnDiskIsNotWrittenOver() async throws {
        let folder = try TemporaryFolder(prefix: "ooidget-document")
        let file = folder.url.appendingPathComponent("c.txt")
        try "theirs".write(to: file, atomically: true, encoding: .utf8)
        let document = TextDocument()
        let session = DocumentSession(document: document, url: file)
        session.draftFolder = folder.url.appendingPathComponent("drafts")
        try await Task.sleep(for: .milliseconds(20))
        try "theirs, newer".write(to: file, atomically: true, encoding: .utf8)
        document.edit("ours", session.undo)
        session.close()
        #expect(read(file) == "theirs, newer")
        #expect(read(try #require(session.draft)) == "ours")
    }

    /// An edit and a close in one turn: the group not yet closed is saved. A turn's group ended and begun again by hand
    /// still closes with the turn, or nothing after it would ever be told.
    @Test func aTurnsGroupIsSavedAtCloseAndClosesWhenBegunAgain() async throws {
        let folder = try TemporaryFolder(prefix: "ooidget-document")
        let file = folder.url.appendingPathComponent("d.txt")
        let document = TextDocument()
        try "first".write(to: file, atomically: true, encoding: .utf8)
        let session = DocumentSession(document: document, url: file)
        session.undo.registerUndo(withTarget: document) { _ in }
        document.text = "at close"
        session.close()
        #expect(read(file) == "at close")

        let undo = UndoManager()
        var told = 0
        undo._onChange = { told += 1 }
        undo.registerUndo(withTarget: document) { _ in }
        undo.endUndoGrouping()
        undo.beginUndoGrouping()
        undo.registerUndo(withTarget: document) { _ in }
        try await wait { told == 2 }
        #expect(told == 2 && undo.groupingLevel == 0)
    }

    @Test func flagsAndTheirValuesAreNotDocuments() throws {
        let folder = try TemporaryFolder(prefix: "ooidget-document")
        let file = folder.url.appendingPathComponent("e.txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
        let path = file.path
        #expect(_Scenes.documentArguments(["--log", path, folder.url.path, "-x=1", path]) == [path])
    }
}
