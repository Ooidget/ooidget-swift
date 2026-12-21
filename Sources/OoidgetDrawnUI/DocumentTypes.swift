import Foundation
import Observation
import OoidgetAppKit
import OoidgetKit
import OoidgetUTType

#if canImport(Glibc)
    import Glibc
#endif

// The newer document model: a document object read through a reader and written through a writer, by snapshots of its
// contents. Its APIs take Foundation's `FileWrapper` and `Subprogress`, which Linux's Foundation does not have: the
// wrapper is the module's own (a file or a folder of them) and progress is a value with no reading yet.

/// A part of work told how far it has gone. (Nothing reads it here yet.)
public struct Subprogress: Sendable {
    public init() {}
}

/// A file coordinator, as Foundation has on Apple's systems.
public final class NSFileCoordinator: @unchecked Sendable {
    public init() {}
}

/// A file, whole or a folder of files, as Foundation's `FileWrapper` on Apple's systems: what a document's
/// configuration carries, and what a reader or writer of the newer document model gives its snapshot from.
public final class FileWrapper: @unchecked Sendable {
    public struct ReadingOptions: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
    }

    public struct WritingOptions: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let atomic = WritingOptions(rawValue: 1)
    }

    private enum Content {
        case file(Data)
        case directory([String: FileWrapper])
        case link
    }

    private let content: Content

    private init(content: Content) { self.content = content }

    public convenience init(data: Data) { self.init(content: .file(data)) }
    public convenience init(regularFileWithContents data: Data) { self.init(content: .file(data)) }
    public convenience init(directoryWithFileWrappers children: [String: FileWrapper]) {
        self.init(content: .directory(children))
    }

    public convenience init(url: URL, options: ReadingOptions = []) throws {
        try self.init(at: url.resolvingSymlinksInPath())
    }

    private convenience init(at url: URL) throws {
        let files = FileManager.default
        let attributes = try files.attributesOfItem(atPath: url.path)
        switch attributes[.type] as? FileAttributeType {
        case .typeDirectory?:
            var children: [String: FileWrapper] = [:]
            for name in try files.contentsOfDirectory(atPath: url.path) {
                children[name] = try FileWrapper(at: url.appendingPathComponent(name))
            }
            self.init(content: .directory(children))
        case .typeRegular?:
            self.init(content: .file(try Data(contentsOf: url)))
        default:
            self.init(content: .link)
        }
    }

    public var isDirectory: Bool { if case .directory = content { true } else { false } }
    public var isSymbolicLink: Bool { if case .link = content { true } else { false } }
    public var isRegularFile: Bool { !isDirectory && !isSymbolicLink }

    public var fileWrappers: [String: FileWrapper]? {
        if case .directory(let children) = content { children } else { nil }
    }

    public var regularFileContents: Data? {
        if case .file(let data) = content { data } else { nil }
    }

    /// The bytes of a regular file (empty for a folder).
    public var data: Data { regularFileContents ?? Data() }

    public func write(to url: URL, options: WritingOptions = [], originalContentsURL: URL? = nil) throws {
        let url = url.resolvingSymlinksInPath()
        if case .file(let data) = content {
            try data.write(to: url, options: options.contains(.atomic) ? .atomic : [])
            return
        }
        guard options.contains(.atomic) else { return try place(at: url) }
        let files = FileManager.default
        let fresh = url.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).writing")
        defer { try? files.removeItem(at: fresh) }
        try place(at: fresh)
        #if canImport(Glibc)
            Glibc.sync()
        #endif
        if (try? files.attributesOfItem(atPath: url.path)) == nil {
            try files.moveItem(at: fresh, to: url)
        } else {
            #if canImport(Glibc)
                if renameat2(AT_FDCWD, fresh.path, AT_FDCWD, url.path, Self.exchange) != 0 {
                    throw CocoaError(
                        .fileWriteUnknown,
                        userInfo: [
                            NSFilePathErrorKey: url.path,
                            NSUnderlyingErrorKey: POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO),
                        ])
                }
            #else
                try files.removeItem(at: url)
                try files.moveItem(at: fresh, to: url)
            #endif
        }
    }

    private func place(at url: URL) throws {
        switch content {
        case .directory(let children):
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
            for (name, child) in children {
                // A name is one component: an asset called `../x` writes nothing outside.
                guard !name.isEmpty, name != ".", name != "..", !name.contains("/") else {
                    throw CocoaError(.fileWriteInvalidFileName)
                }
                try child.place(at: url.appendingPathComponent(name))
            }
        case .file(let data):
            try data.write(to: url)
        case .link:
            throw CocoaError(.fileWriteUnknown)
        }
    }

    #if canImport(Glibc)
        /// `RENAME_EXCHANGE` from `<linux/fs.h>`.
        private static let exchange: UInt32 = 2
    #endif
}

extension FileWrapper {
    static func _read(contentsOf url: URL) throws -> FileWrapper {
        try FileWrapper(url: url, options: [])
    }
    func _write(to url: URL) throws {
        try write(to: url, options: .atomic, originalContentsURL: nil)
    }
}

#if canImport(Glibc)
    // The C library's, which its headers declare only for GNU sources.
    @_silgen_name("renameat2")
    private func renameat2(
        _ olddirfd: Int32, _ oldpath: UnsafePointer<CChar>, _ newdirfd: Int32, _ newpath: UnsafePointer<CChar>,
        _ flags: UInt32
    ) -> Int32
#endif

/// Reads a snapshot of a document's contents from its source (usually a file).
@MainActor public protocol DocumentReader<Snapshot> {
    associatedtype Snapshot
    associatedtype Source = URL
    func read(from source: sending Self.Source, progress: consuming Subprogress) async throws -> sending Self.Snapshot
}

/// Writes a snapshot of a document's contents to its destination (usually a file).
@MainActor public protocol DocumentWriter<Snapshot> {
    associatedtype Snapshot
    associatedtype Destination = URL
    func write(
        snapshot: sending Self.Snapshot, to destination: sending Self.Destination, previous: sending Self.Snapshot?,
        progress: consuming Subprogress
    ) async throws
}

/// A document object that is read from files.
@MainActor public protocol ReadableDocument: AnyObject {
    associatedtype Reader: DocumentReader
    typealias ReadConfiguration = DocumentReadConfiguration
    static var readableContentTypes: [UTType] { get }
    func reader(configuration: sending Self.ReadConfiguration) -> sending Self.Reader
    func apply(snapshot: sending Self.Reader.Snapshot, previous: sending Self.Reader.Snapshot?) async throws
}

/// A document object that is written to files.
@MainActor public protocol WritableDocument: AnyObject {
    associatedtype Writer: DocumentWriter
    typealias WriteConfiguration = DocumentWriteConfiguration
    static var writableContentTypes: [UTType] { get }
    func writer(configuration: sending Self.WriteConfiguration) -> sending Self.Writer
    func snapshot(contentType: UTType) async throws -> sending Self.Writer.Snapshot
}

extension ReadableDocument where Self: WritableDocument {
    public static var writableContentTypes: [UTType] { readableContentTypes }
}

/// A document object that is both read and written.
@MainActor public protocol Document: ReadableDocument, WritableDocument {}

/// What a reader is given: the kind of file it reads.
public struct DocumentReadConfiguration: Hashable, CustomStringConvertible, Sendable {
    public var contentType: UTType
    public init(contentType: UTType) { self.contentType = contentType }
    public var description: String { "Document read \(contentType.identifier)" }
}

/// What a writer is given: the kind of file it writes.
public struct DocumentWriteConfiguration: Hashable, CustomStringConvertible, Sendable {
    public var contentType: UTType
    public init(contentType: UTType) { self.contentType = contentType }
    public var description: String { "Document write \(contentType.identifier)" }
}

/// Where a new document came from, when it was made by an action rather than opened as a file.
public struct DocumentCreationSource: Hashable, Sendable {
    let id: String
    public init(id: String) { self.id = id }
}

/// What a document's maker is told when it makes one: where it came from.
public struct DocumentCreationContext: Hashable, CustomStringConvertible, Sendable {
    public var creationSource: DocumentCreationSource?
    public init(creationSource: DocumentCreationSource? = nil) { self.creationSource = creationSource }
    public var description: String {
        "Document from \(creationSource?.id ?? "nowhere")"
    }
}

/// Where a document is opened from or made for: its file, when last changed, and a coordinator for it.
@Observable @MainActor public final class URLDocumentConfiguration: Hashable, CustomStringConvertible {
    public var fileURL: URL?
    public var lastContentModificationDate: Date?
    init(fileURL: URL? = nil, lastContentModificationDate: Date? = nil) {
        self.fileURL = fileURL
        self.lastContentModificationDate = lastContentModificationDate
    }
    public func makeFileCoordinator() -> NSFileCoordinator { NSFileCoordinator() }
    nonisolated public var description: String { "URLDocumentConfiguration" }
    nonisolated public static func == (a: URLDocumentConfiguration, b: URLDocumentConfiguration) -> Bool { a === b }
    nonisolated public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// Reads a snapshot from a file through a file wrapper.
@MainActor public struct FileWrapperDocumentReader<Snapshot>: DocumentReader {
    public typealias ReadConfiguration = DocumentReadConfiguration
    public typealias Source = URL
    let makeSnapshot: @MainActor (FileWrapper) async throws -> sending Snapshot
    public init(
        _ configuration: sending FileWrapperDocumentReader<Snapshot>.ReadConfiguration,
        makeSnapshot: @escaping @MainActor (FileWrapper) async throws -> sending Snapshot
    ) {
        self.makeSnapshot = makeSnapshot
    }
    public func read(from source: sending URL, progress: consuming Subprogress) async throws -> sending Snapshot {
        let data = try Data(contentsOf: source)
        return try await makeSnapshot(FileWrapper(data: data))
    }
}

/// Writes a snapshot to a file through a file wrapper.
@MainActor public struct FileWrapperDocumentWriter<Snapshot>: DocumentWriter {
    public typealias WriteConfiguration = DocumentWriteConfiguration
    public typealias Destination = URL
    let makeFileWrapper: @MainActor (Snapshot, FileWrapper?) async throws -> FileWrapper
    public init(
        _ configuration: sending FileWrapperDocumentWriter<Snapshot>.WriteConfiguration,
        makeFileWrapper: @escaping @MainActor (Snapshot, FileWrapper?) async throws -> FileWrapper
    ) {
        self.makeFileWrapper = makeFileWrapper
    }
    public func write(
        snapshot: sending Snapshot, to destination: sending URL, previous: sending Snapshot?,
        progress: consuming Subprogress
    ) async throws {
        let old = try? FileWrapper(data: Data(contentsOf: destination))
        let wrapper = try await makeFileWrapper(snapshot, old)
        try wrapper.data.write(to: destination, options: .atomic)
    }
}

/// What a document group does for a document of the newer model: made, or opened, by an asynchronous maker.
@MainActor private func _readableDocumentGroup<Document: AnyObject, Content: View>(
    make: @escaping @MainActor (URLDocumentConfiguration, DocumentCreationContext) async throws -> Document,
    editor: @escaping (Document) -> Content, allowCreating: Bool
) -> @MainActor (inout [_SceneInfo]) -> Void {
    return { _ in
        @MainActor func show(_ document: Document, url: URL?) {
            let name = url?.deletingPathExtension().lastPathComponent ?? "Untitled"
            let view = editor(document).documentTitle { name }
            _Scenes.openDocumentWindow(
                title: name, view: AnyView(view), undo: UndoManager(), onSave: {}, onClose: {})
        }
        if allowCreating {
            _Desktop.newDocument = {
                Task { @MainActor in
                    do {
                        show(try await make(URLDocumentConfiguration(), DocumentCreationContext()), url: nil)
                    } catch { _Desktop._report("a new document could not be made: \(error)") }
                }
            }
        }
        _Desktop.openDocument = { url, _, done in
            Task { @MainActor in
                do {
                    let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                        .contentModificationDate
                    let configuration = URLDocumentConfiguration(fileURL: url, lastContentModificationDate: date)
                    let document = try await make(configuration, DocumentCreationContext())
                    show(document, url: url)
                    done(document, false, nil)
                } catch { done(nil, false, error) }
            }
        }
    }
}

extension DocumentGroup
where Document: Observable, Document: OoidgetDrawnUI.ReadableDocument, Document.Reader.Source == URL {
    public init(
        viewer: @escaping (Document) -> Content,
        makeReadableDocument:
            @escaping @MainActor (URLDocumentConfiguration, DocumentCreationContext) async throws
            -> Document
    ) {
        self.init(describe: _readableDocumentGroup(make: makeReadableDocument, editor: viewer, allowCreating: false))
    }
}

extension DocumentGroup
where
    Document: Observable, Document: OoidgetDrawnUI.Document, Document.Reader.Source == URL,
    Document.Writer.Destination == URL
{
    public init(
        allowCreating: Bool = true, editor: @escaping (Document) -> Content,
        makeDocument: @escaping @MainActor (URLDocumentConfiguration, DocumentCreationContext) async throws -> Document
    ) {
        self.init(describe: _readableDocumentGroup(make: makeDocument, editor: editor, allowCreating: allowCreating))
    }
}
