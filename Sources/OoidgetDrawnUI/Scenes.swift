public import Foundation
import Observation
import OoidgetAppKit
import OoidgetKit
public import OoidgetUTType
public import OpenCombine

// The app and its scenes, as SwiftUI's: a scene says what windows an app has, `App.main()` opens the one the app
// presents at launch, and `openWindow(id:)` opens another by its id. Not here: restoring windows, tabs of one window's
// scenes, a menu bar (the commands an app says are kept, and read by `_Scenes.commands`).

// MARK: Scenes

/// The body of a scene or commands that has none: never read.
func _noBody() -> Never { fatalError("this has no body to read") }

/// What a scene comes to for the runner: a window to open, by what it is called.
public struct _SceneInfo {
    public enum Kind: Sendable { case window, group, settings, document }
    public enum Launch: Sendable { case automatic, presented, suppressed }
    public var kind: Kind
    public var id: String?
    public var title: String
    public var size: CGSize?
    public var launch = Launch.automatic
    /// The window is the size its view asks for (`windowResizability(.contentSize)`).
    public var contentSized = false
    public var commands: [any Commands] = []
    /// The window's view, made when it opens.
    public var make: @MainActor () -> AnyView
}

@MainActor public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
    func _describe(_ into: inout [_SceneInfo])
}
extension Scene {
    public func _describe(_ into: inout [_SceneInfo]) { body._describe(&into) }
}
extension Never: Scene {
    public func _describe(_ into: inout [_SceneInfo]) {}
}

/// Scenes one after another.
public struct _SceneList: Scene {
    let scenes: [any Scene]
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public func _describe(_ into: inout [_SceneInfo]) {
        for scene in scenes { scene._describe(&into) }
    }
}

@MainActor @resultBuilder public struct SceneBuilder {
    public static func buildBlock<T: Scene>(_ content: T) -> T { content }
    @_disfavoredOverload public static func buildBlock<each Content: Scene>(_ content: repeat each Content)
        -> some Scene
    {
        var scenes: [any Scene] = []
        for scene in repeat each content { scenes.append(scene) }
        return _SceneList(scenes: scenes)
    }
    /// A primitive's body, which says nothing and is never read.
    public static func buildBlock() -> Never { fatalError("a scene without a body has none to read") }
    public static func buildExpression<T: Scene>(_ content: T) -> T { content }
    public static func buildOptional(_ scene: (any Scene & _LimitedAvailabilitySceneMarker)?) -> some Scene {
        let base: any Scene = scene ?? _SceneList(scenes: [])
        return _LimitedAvailabilityScene(base: base)
    }
    public static func buildEither(first scene: _SceneList) -> _SceneList { scene }
    public static func buildEither(second scene: _SceneList) -> _SceneList { scene }
    public static func buildLimitedAvailability<T: Scene>(_ scene: T) -> any Scene & _LimitedAvailabilitySceneMarker {
        _LimitedAvailabilityScene(base: scene)
    }
}

public protocol _LimitedAvailabilitySceneMarker {}

struct _LimitedAvailabilityScene: Scene, _LimitedAvailabilitySceneMarker {
    let base: any Scene
    typealias Body = Never
    var body: Never { _noBody() }
    func _describe(_ into: inout [_SceneInfo]) { base._describe(&into) }
}

/// Commands said on a scene or a group of scenes. A menu bar reads every scene's commands, so the
/// commands are kept once, on the group's first scene, rather than copied onto every window's scene.
struct _CommandScene<Base: Scene>: Scene {
    let base: Base
    let command: any Commands
    typealias Body = Never
    var body: Never { _noBody() }
    func _describe(_ into: inout [_SceneInfo]) {
        var found: [_SceneInfo] = []
        base._describe(&found)
        if !found.isEmpty { found[0].commands.append(command) }
        into += found
    }
}

/// A scene changed by what is said after it.
public struct _ModifiedScene<Base: Scene>: Scene {
    let base: Base
    let change: @MainActor (inout _SceneInfo) -> Void
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public func _describe(_ into: inout [_SceneInfo]) {
        var found: [_SceneInfo] = []
        base._describe(&found)
        for index in found.indices { change(&found[index]) }
        into += found
    }
}

public protocol WindowStyle {
    associatedtype _Body: View
}
public struct WindowResizability: Sendable, Equatable {
    let kind: Int
    public static var automatic: WindowResizability {
        get { WindowResizability(kind: 0) }
        set {}
    }
    public static var contentSize: WindowResizability {
        get { WindowResizability(kind: 1) }
        set {}
    }
    public static var contentMinSize: WindowResizability {
        get { WindowResizability(kind: 2) }
        set {}
    }
}
public struct SceneRestorationBehavior: Sendable {
    public static let automatic = SceneRestorationBehavior()
    public static let disabled = SceneRestorationBehavior()
    public static let enabled = SceneRestorationBehavior()
}
public struct WindowInteractionBehavior: Sendable {
    public static let automatic = WindowInteractionBehavior()
    public static let enabled = WindowInteractionBehavior()
    public static let disabled = WindowInteractionBehavior()
}
public struct SceneLaunchBehavior: Sendable {
    let launch: _SceneInfo.Launch
    public static let automatic = SceneLaunchBehavior(launch: .automatic)
    public static let presented = SceneLaunchBehavior(launch: .presented)
    public static let suppressed = SceneLaunchBehavior(launch: .suppressed)
}

extension Scene {
    private func changed(_ change: @escaping @MainActor (inout _SceneInfo) -> Void) -> _ModifiedScene<Self> {
        _ModifiedScene(base: self, change: change)
    }
    public func commands<C: Commands>(@CommandsBuilder content: () -> C) -> some Scene {
        _CommandScene(base: self, command: content())
    }
    public func defaultSize(width: CGFloat, height: CGFloat) -> some Scene {
        changed { $0.size = CGSize(width: width, height: height) }
    }
    public func defaultSize(_ size: CGSize) -> some Scene { changed { $0.size = size } }
    public func defaultLaunchBehavior(_ behavior: SceneLaunchBehavior) -> some Scene {
        changed { $0.launch = behavior.launch }
    }
    public func windowResizability(_ resizability: WindowResizability) -> some Scene {
        changed { $0.contentSized = resizability == .contentSize }
    }
    public func windowStyle<S: WindowStyle>(_ style: S) -> some Scene { changed { _ in } }
    public func windowBackgroundDragBehavior(_ behavior: WindowInteractionBehavior) -> some Scene { changed { _ in } }
    public func restorationBehavior(_ behavior: SceneRestorationBehavior) -> some Scene { changed { _ in } }
    public func defaultPosition(_ position: UnitPoint) -> some Scene { changed { _ in } }
    public func keyboardShortcut(
        _ key: KeyEquivalent, modifiers: EventModifiers = .command,
        localization: KeyboardShortcut.Localization = .automatic
    ) -> some Scene {
        changed { _ in }
    }
    public func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> some Scene {
        changed { _ in }
    }
}

/// A window of one kind of view, opened by its id.
public struct Window<Content: View>: Scene {
    let title: String
    let id: String
    let content: Content
    public typealias Body = Never
    public var body: Never { return _noBody() }

    public init(_ titleKey: LocalizedStringKey, id: String, @ViewBuilder content: () -> Content) {
        self.title = titleKey.key
        self.id = id
        self.content = content()
    }
    public init(_ title: Text, id: String, @ViewBuilder content: () -> Content) {
        self.title = title.string
        self.id = id
        self.content = content()
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, id: String, @ViewBuilder content: () -> Content
    ) {
        self.title = titleResource.key
        self.id = id
        self.content = content()
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, id: String, @ViewBuilder content: () -> Content) {
        self.title = String(title)
        self.id = id
        self.content = content()
    }
    public func _describe(_ into: inout [_SceneInfo]) {
        let content = content
        into.append(_SceneInfo(kind: .window, id: id, title: title, make: { AnyView(content) }))
    }
}

/// Windows of one kind of view, as many as are opened.
public struct WindowGroup<Content: View>: Scene {
    let title: String
    let id: String?
    let content: Content
    public typealias Body = Never
    public var body: Never { return _noBody() }

    init(storedTitle: String, id: String?, content: Content) {
        self.title = storedTitle
        self.id = id
        self.content = content
    }
    public init(@ViewBuilder content: () -> Content) {
        self.init(storedTitle: "", id: nil, content: content())
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(storedTitle: String(title), id: nil, content: content())
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, id: String, @ViewBuilder content: () -> Content
    ) {
        self.init(storedTitle: String(title), id: id, content: content())
    }
    public func _describe(_ into: inout [_SceneInfo]) {
        let content = content
        into.append(_SceneInfo(kind: .group, id: id, title: title, make: { AnyView(content) }))
    }
}

/// The app's settings window, opened by its menu item or `openSettings()`.
public struct Settings<Content: View>: Scene {
    let content: Content
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public func _describe(_ into: inout [_SceneInfo]) {
        let content = content
        into.append(_SceneInfo(kind: .settings, id: _Scenes.settingsID, title: "Settings", make: { AnyView(content) }))
    }
}

public struct OpenSettingsAction {
    let action: @MainActor () -> Void
    @MainActor public func callAsFunction() { action() }
}
public struct DismissWindowAction {
    let action: @MainActor (String?) -> Void
    @MainActor public func callAsFunction() { action(nil) }
    @MainActor public func callAsFunction(id: String) { action(id) }
}

// MARK: Documents

/// What a document is read from: its file and the kind of file it is.
public struct FileDocumentReadConfiguration {
    public let file: FileWrapper
    public let contentType: UTType
    public init(file: FileWrapper, contentType: UTType) {
        self.file = file
        self.contentType = contentType
    }
}
public struct FileDocumentWriteConfiguration {
    public let existingFile: FileWrapper?
    public let contentType: UTType
    public init(existingFile: FileWrapper?, contentType: UTType) {
        self.existingFile = existingFile
        self.contentType = contentType
    }
}

/// A document that is a value: its file is written from the value itself, and read into one.
public protocol FileDocument {
    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }
    init(configuration: ReadConfiguration) throws
    typealias ReadConfiguration = FileDocumentReadConfiguration
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper
    typealias WriteConfiguration = FileDocumentWriteConfiguration
}
extension FileDocument {
    public static var writableContentTypes: [UTType] { readableContentTypes }
}

/// What a document group's editor is given for a value document: its value, changed through the binding.
@MainActor public struct FileDocumentConfiguration<Document: FileDocument> {
    @Binding public var document: Document
    public var fileURL: URL?
    public var isEditable = true
    public init(document: Binding<Document>, fileURL: URL?) {
        _document = document
        self.fileURL = fileURL
    }
}

/// A document that is one object, kept as the person edits it and saved from a snapshot of it.
public protocol ReferenceFileDocument: ObservableObject {
    associatedtype Snapshot
    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }
    init(configuration: ReadConfiguration) throws
    typealias ReadConfiguration = FileDocumentReadConfiguration
    func snapshot(contentType: UTType) throws -> Snapshot
    func fileWrapper(snapshot: Snapshot, configuration: WriteConfiguration) throws -> FileWrapper
    typealias WriteConfiguration = FileDocumentWriteConfiguration
}
extension ReferenceFileDocument {
    public static var writableContentTypes: [UTType] { readableContentTypes }
}

/// What a document group's editor is given for the object it shows.
@MainActor public struct ReferenceFileDocumentConfiguration<Document: ReferenceFileDocument> {
    @ObservedObject public var document: Document
    public var fileURL: URL?
    public var isEditable = true
    public init(document: Document, fileURL: URL?) {
        self.document = document
        self.fileURL = fileURL
    }
}

/// A value document as the session of an object document sees it: each snapshot is the value itself.
nonisolated final class FileDocumentBox<Document: FileDocument>: ObservableObject, ReferenceFileDocument,
    @unchecked Sendable
{
    var document: Document
    let objectWillChange = ObservableObjectPublisher()
    typealias Snapshot = Document
    static var readableContentTypes: [UTType] { Document.readableContentTypes }
    static var writableContentTypes: [UTType] { Document.writableContentTypes }
    init(_ document: Document) { self.document = document }
    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnknown)
    }
    func snapshot(contentType: UTType) throws -> Document { document }
    func fileWrapper(snapshot: Document, configuration: WriteConfiguration) throws -> FileWrapper {
        try snapshot.fileWrapper(configuration: configuration)
    }
}

/// The window of an open document, kept with the open files so that a file opens once.
@MainActor private func _documentWindow<Document: ReferenceFileDocument>(
    _ session: DocumentSession<Document>, view: AnyView, url: URL?, document: Document
) {
    var key = url.map(_OpenFiles.key)
    session.mayUse = { _ in false }
    session.mayUse = { target in _OpenFiles.documents[_OpenFiles.key(target)] == nil }
    session.moved = { _, new in
        if let key { _OpenFiles.documents[key] = nil }
        key = _OpenFiles.key(new)
        _OpenFiles.documents[_OpenFiles.key(new)] = document
    }
    let opened = _Scenes.openDocumentWindow(
        title: session.title, view: AnyView(view.documentTitle { session.title }), undo: session.undo,
        onSave: { session.save() },
        onClose: {
            session.close()
            if let key { _OpenFiles.documents[key] = nil }
        },
        onCloseRequest: { session.closeRequested() })
    if opened, let key { _OpenFiles.documents[key] = document }
}

@MainActor private func _documentReadable<Document: ReferenceFileDocument>(_ url: URL) throws -> Document {
    let file = try FileWrapper._read(contentsOf: url)
    let kind = Document.readableContentTypes.first ?? .data
    return try Document(configuration: FileDocumentReadConfiguration(file: file, contentType: kind))
}

/// What a document group does for an object document.
@MainActor private func _referenceDocumentGroup<Document: ReferenceFileDocument, Content: View>(
    newDocument: (() -> Document)?, editor: @escaping (ReferenceFileDocumentConfiguration<Document>) -> Content
) -> @MainActor (inout [_SceneInfo]) -> Void {
    return { into in
        @MainActor func show(_ document: Document, url: URL?, untitled: String = "Untitled") {
            let session = DocumentSession(document: document, url: url, untitled: untitled)
            let view = AnyView(editor(.init(document: document, fileURL: url)))
            _documentWindow(session, view: view, url: url, document: document)
        }
        if let newDocument { _Desktop.newDocument = { show(newDocument(), url: nil) } }
        _Desktop.documentsArePackages =
            !Document.readableContentTypes.isEmpty
            && Document.readableContentTypes.allSatisfy { $0.conforms(to: .package) }
        _Desktop.duplicateDocument = { url, _, name in
            let document = try _documentReadable(url) as Document
            let copied = name ?? url.deletingPathExtension().lastPathComponent
            show(document, url: nil, untitled: "Untitled (\(copied) copy)")
            return document
        }
        _Desktop.openDocument = { url, _, done in
            if let open = _OpenFiles.documents[_OpenFiles.key(url)] { return done(open, true, nil) }
            do {
                let document = try _documentReadable(url) as Document
                show(document, url: url)
                done(document, false, nil)
            } catch { done(nil, false, error) }
        }
        if let newDocument {
            into.append(
                _SceneInfo(
                    kind: .document, id: nil, title: "Untitled",
                    make: { AnyView(editor(ReferenceFileDocumentConfiguration(document: newDocument(), fileURL: nil))) }
                ))
        }
    }
}

/// What a document group does for a value document.
@MainActor private func _fileDocumentGroup<Document: FileDocument, Content: View>(
    newDocument: (() -> Document)?, editor: @escaping (FileDocumentConfiguration<Document>) -> Content
) -> @MainActor (inout [_SceneInfo]) -> Void {
    return { into in
        @MainActor func show(_ document: Document, url: URL?, untitled: String = "Untitled") -> FileDocumentBox<
            Document
        > {
            let box = FileDocumentBox(document)
            let session = DocumentSession(document: box, url: url, untitled: untitled)
            let binding = Binding(
                get: { box.document },
                set: { value in
                    box.document = value
                    box.objectWillChange.send()
                    session.changed()
                })
            let view = AnyView(editor(FileDocumentConfiguration(document: binding, fileURL: url)))
            _documentWindow(session, view: view, url: url, document: box)
            return box
        }
        if let newDocument { _Desktop.newDocument = { _ = show(newDocument(), url: nil) } }
        _Desktop.documentsArePackages =
            !Document.readableContentTypes.isEmpty
            && Document.readableContentTypes.allSatisfy { $0.conforms(to: .package) }
        func read(_ url: URL) throws -> Document {
            let file = try FileWrapper._read(contentsOf: url)
            let kind = Document.readableContentTypes.first ?? .data
            return try Document(configuration: FileDocumentReadConfiguration(file: file, contentType: kind))
        }
        _Desktop.duplicateDocument = { url, _, name in
            let document = try read(url)
            let copied = name ?? url.deletingPathExtension().lastPathComponent
            return show(document, url: nil, untitled: "Untitled (\(copied) copy)")
        }
        _Desktop.openDocument = { url, _, done in
            if let open = _OpenFiles.documents[_OpenFiles.key(url)] { return done(open, true, nil) }
            do {
                let document = try read(url)
                let box = show(document, url: url)
                done(box, false, nil)
            } catch { done(nil, false, error) }
        }
        if let newDocument {
            into.append(
                _SceneInfo(
                    kind: .document, id: nil, title: "Untitled",
                    make: {
                        let document = newDocument()
                        let box = FileDocumentBox(document)
                        let session = DocumentSession(document: box, url: nil)
                        let binding = Binding(
                            get: { box.document },
                            set: { value in
                                box.document = value
                                box.objectWillChange.send()
                                session.changed()
                            })
                        return AnyView(editor(FileDocumentConfiguration(document: binding, fileURL: nil)))
                    }))
        }
    }
}

/// Windows each of a document: one opens on a new document of the app's making, and files of its readable types open
/// in one of their own. `FileDocument` is a value written and read whole; `ReferenceFileDocument` an object saved from
/// a snapshot of itself.
public struct DocumentGroup<Document, Content: View>: Scene {
    let describe: @MainActor (inout [_SceneInfo]) -> Void
    public typealias Body = Never
    public var body: Never { return _noBody() }

    init(describe: @escaping @MainActor (inout [_SceneInfo]) -> Void) { self.describe = describe }
    public func _describe(_ into: inout [_SceneInfo]) { describe(&into) }
}

extension DocumentGroup where Document: ReferenceFileDocument {
    public init(
        newDocument: @escaping () -> Document,
        @ViewBuilder editor: @escaping (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) {
        self.init(describe: _referenceDocumentGroup(newDocument: newDocument, editor: editor))
    }
    public init(
        viewing: Document.Type, @ViewBuilder viewer: @escaping (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) {
        self.init(describe: _referenceDocumentGroup(newDocument: nil, editor: viewer))
    }
}
extension DocumentGroup where Document: FileDocument {
    public init(
        newDocument: @escaping () -> Document,
        @ViewBuilder editor: @escaping (FileDocumentConfiguration<Document>) -> Content
    ) {
        self.init(describe: _fileDocumentGroup(newDocument: newDocument, editor: editor))
    }
    public init(viewing: Document.Type, @ViewBuilder viewer: @escaping (FileDocumentConfiguration<Document>) -> Content)
    {
        self.init(describe: _fileDocumentGroup(newDocument: nil, editor: viewer))
    }
}

// MARK: Commands

public struct CommandGroupPlacement: Hashable, Sendable {
    let name: String
    public static let appInfo = CommandGroupPlacement(name: "appInfo")
    public static let appSettings = CommandGroupPlacement(name: "appSettings")
    public static let appTermination = CommandGroupPlacement(name: "appTermination")
    public static let appVisibility = CommandGroupPlacement(name: "appVisibility")
    public static let systemServices = CommandGroupPlacement(name: "systemServices")
    public static let newItem = CommandGroupPlacement(name: "newItem")
    public static let saveItem = CommandGroupPlacement(name: "saveItem")
    public static let importExport = CommandGroupPlacement(name: "importExport")
    public static let printItem = CommandGroupPlacement(name: "printItem")
    public static let undoRedo = CommandGroupPlacement(name: "undoRedo")
    public static let pasteboard = CommandGroupPlacement(name: "pasteboard")
    public static let textEditing = CommandGroupPlacement(name: "textEditing")
    public static let textFormatting = CommandGroupPlacement(name: "textFormatting")
    public static let toolbar = CommandGroupPlacement(name: "toolbar")
    public static let sidebar = CommandGroupPlacement(name: "sidebar")
    public static let windowSize = CommandGroupPlacement(name: "windowSize")
    public static let windowList = CommandGroupPlacement(name: "windowList")
    public static let singleWindowList = CommandGroupPlacement(name: "singleWindowList")
    public static let windowArrangement = CommandGroupPlacement(name: "windowArrangement")
    public static let help = CommandGroupPlacement(name: "help")
}

/// The menu items an app says it has: kept as views, for what shows menus to read.
@MainActor public protocol Commands {
    associatedtype Body: Commands
    @CommandsBuilder var body: Body { get }
    func _menus(_ into: inout [_CommandMenu])
}
extension Commands {
    public func _menus(_ into: inout [_CommandMenu]) {
        CommandLinking.link?(self)
        body._menus(&into)
    }
}
extension Never: Commands {
    public func _menus(_ into: inout [_CommandMenu]) {}
}
extension Optional: Commands where Wrapped: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public func _menus(_ into: inout [_CommandMenu]) {
        if let wrapped = self { wrapped._menus(&into) }
    }
}

/// A menu's items, said as views: where they go (a title, or a place in a menu there is) and what they are.
public struct _CommandMenu {
    public var title: String?
    public var placement: CommandGroupPlacement?
    public var edge: String
    public var items: AnyView
}

public struct _CommandList: Commands {
    let commands: [any Commands]
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public func _menus(_ into: inout [_CommandMenu]) {
        for command in commands { command._menus(&into) }
    }
}

@MainActor @resultBuilder public struct CommandsBuilder {
    public static func buildExpression<T: Commands>(_ content: T) -> T { content }
    public static func buildBlock() -> EmptyCommands { EmptyCommands() }
    public static func buildBlock<T: Commands>(_ content: T) -> T { content }
    public static func buildBlock<C0: Commands, C1: Commands>(_ c0: C0, _ c1: C1) -> some Commands {
        _CommandList(commands: [c0, c1])
    }
    public static func buildBlock<C0: Commands, C1: Commands, C2: Commands>(_ c0: C0, _ c1: C1, _ c2: C2)
        -> some Commands
    { _CommandList(commands: [c0, c1, c2]) }
    public static func buildBlock<C0: Commands, C1: Commands, C2: Commands, C3: Commands>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3
    ) -> some Commands { _CommandList(commands: [c0, c1, c2, c3]) }
    public static func buildBlock<C0: Commands, C1: Commands, C2: Commands, C3: Commands, C4: Commands>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4
    ) -> some Commands { _CommandList(commands: [c0, c1, c2, c3, c4]) }
    public static func buildBlock<C0: Commands, C1: Commands, C2: Commands, C3: Commands, C4: Commands, C5: Commands>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5
    ) -> some Commands { _CommandList(commands: [c0, c1, c2, c3, c4, c5]) }
    public static func buildBlock<
        C0: Commands, C1: Commands, C2: Commands, C3: Commands, C4: Commands, C5: Commands, C6: Commands
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6) -> some Commands {
        _CommandList(commands: [c0, c1, c2, c3, c4, c5, c6])
    }
    public static func buildBlock<
        C0: Commands, C1: Commands, C2: Commands, C3: Commands, C4: Commands, C5: Commands, C6: Commands,
        C7: Commands
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7) -> some Commands {
        _CommandList(commands: [c0, c1, c2, c3, c4, c5, c6, c7])
    }
    public static func buildBlock<
        C0: Commands, C1: Commands, C2: Commands, C3: Commands, C4: Commands, C5: Commands, C6: Commands,
        C7: Commands, C8: Commands
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8)
        -> some Commands
    { _CommandList(commands: [c0, c1, c2, c3, c4, c5, c6, c7, c8]) }
    public static func buildBlock<
        C0: Commands, C1: Commands, C2: Commands, C3: Commands, C4: Commands, C5: Commands, C6: Commands,
        C7: Commands, C8: Commands, C9: Commands
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9)
        -> some Commands
    { _CommandList(commands: [c0, c1, c2, c3, c4, c5, c6, c7, c8, c9]) }
    public static func buildOptional(_ commands: _CommandList?) -> _CommandList {
        commands ?? _CommandList(commands: [])
    }
    public static func buildEither<T: Commands, U: Commands>(first: T) -> _ConditionalContent<T, U> {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<T: Commands, U: Commands>(second: U) -> _ConditionalContent<T, U> {
        _ConditionalContent(branch: .second(second))
    }
    public static func buildIf<T: Commands>(_ content: T?) -> T? { content }
    public static func buildLimitedAvailability(_ content: any Commands) -> some Commands {
        _CommandList(commands: [content])
    }
}

/// Items in a place of a menu there is: in place of, before or after what is there.
public struct CommandGroup<Content: View>: Commands {
    let placement: CommandGroupPlacement
    let edge: String
    let content: Content
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(replacing placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        (self.placement, edge, self.content) = (placement, "replacing", addition())
    }
    public init(before placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        (self.placement, edge, self.content) = (placement, "before", addition())
    }
    public init(after placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        (self.placement, edge, self.content) = (placement, "after", addition())
    }
    public func _menus(_ into: inout [_CommandMenu]) {
        into.append(_CommandMenu(title: nil, placement: placement, edge: edge, items: AnyView(content)))
    }
}

extension _ConditionalContent: Commands where First: Commands, Second: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public func _menus(_ into: inout [_CommandMenu]) {
        switch branch {
        case .first(let commands): commands._menus(&into)
        case .second(let commands): commands._menus(&into)
        }
    }
}

/// A menu of the app's own.
public struct CommandMenu<Content: View>: Commands {
    let title: String
    let content: Content
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(_ nameKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = nameKey.key
        self.content = content()
    }
    @_disfavoredOverload public init(_ name: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.title = name.key
        self.content = content()
    }
    public init(_ name: Text, @ViewBuilder content: () -> Content) {
        self.title = name.string
        self.content = content()
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ name: S, @ViewBuilder content: () -> Content) {
        self.title = String(name)
        self.content = content()
    }
    public func _menus(_ into: inout [_CommandMenu]) {
        into.append(_CommandMenu(title: title, placement: nil, edge: "menu", items: AnyView(content)))
    }
}

// MARK: The app

/// The delegate an app is given, made once and set as the application's.
@propertyWrapper @MainActor
public struct NSApplicationDelegateAdaptor<DelegateType: NSObject & NSApplicationDelegate>:
    _AppDelegateAdaptor, DynamicProperty
{
    private final class Box {
        var value: DelegateType?
    }
    private let box = Box()
    private let make: () -> DelegateType

    fileprivate init(_make type: DelegateType.Type) {
        make = { DelegateType() }
    }
    public init(_ type: DelegateType.Type = DelegateType.self) {
        self.init(_make: type)
    }
    public var wrappedValue: DelegateType {
        if let value = box.value { return value }
        let value = make()
        box.value = value
        return value
    }
    public func _install() { NSApp.delegate = wrappedValue }
}
extension NSApplicationDelegateAdaptor where DelegateType: ObservableObject {
    public init(_ delegateType: DelegateType.Type = DelegateType.self) {
        self.init(_make: delegateType)
    }
    public var projectedValue: ObservedObject<DelegateType>.Wrapper {
        ObservedObject(wrappedValue: wrappedValue).projectedValue
    }
}
extension NSApplicationDelegateAdaptor where DelegateType: Observable {
    public init(_ delegateType: DelegateType.Type = DelegateType.self) {
        self.init(_make: delegateType)
    }
}
@MainActor public protocol _AppDelegateAdaptor { func _install() }

@MainActor public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
    init()
    static func main()
}

extension App {
    /// Opens the window the app presents (the first that says so, else the first there is) and runs until it is closed.
    public static func main() {
        MainActor.assumeIsolated {
            // (before the app's own code, which may ask `Bundle.main` what its Info.plist says)
            ShippedFiles.readInfoPlist()
            let app = Self()
            for child in Mirror(reflecting: app).children {
                (child.value as? any _AppDelegateAdaptor)?._install()
            }
            var scenes: [_SceneInfo] = []
            app.body._describe(&scenes)
            do { try _Scenes.run(scenes, name: String(describing: Self.self)) } catch {
                FileHandle.standardError.write(Data("\(error)\n".utf8))
                exit(1)
            }
        }
    }
}

/// The documents open now, by their files.
@MainActor enum _OpenFiles {
    static var documents: [String: AnyObject] = [:]
    /// A file by where it really is, so that a link to it is the same file.
    static func key(_ url: URL) -> String { url.resolvingSymlinksInPath().standardizedFileURL.path }
}

/// The scenes of the running app, and the windows opened of them.
@MainActor public enum _Scenes {
    public static let settingsID = "com.apple.SwiftUI.settings"
    /// The scenes the app has said.
    public private(set) static var scenes: [_SceneInfo] = []
    /// The menus its commands say.
    public static var commands: [_CommandMenu] {
        var found: [_CommandMenu] = []
        for scene in scenes { for command in scene.commands { command._menus(&found) } }
        return found
    }
    private static var opened: [String: AnyObject] = [:]
    /// How each open window is asked to close, and the AppKit window it is: for `dismissWindow`.
    private static var closers: [String: () -> Void] = [:]
    private static var windows: [String: NSWindow] = [:]
    private static var application: Application?

    private static var appName = ""

    public static func run(_ all: [_SceneInfo], name: String) throws {
        scenes = all
        appName = name.hasSuffix("App") ? String(name.dropLast(3)) : name
        let host = try AdapterFonts.application(name: name)
        application = host
        #if os(Linux)
            // An app's own square PNG, shipped beside its program as a SwiftPM resource: the compositor's window icon
            // (where the host gives windows one) and the icon AppKit code reads from `NSApp.applicationIconImage`.
            if let icon = ShippedFiles.url(of: "ooidget-app-icon.png") {
                _ = try? host.setIcon(file: icon.path)
                if let image = NSImage(contentsOf: icon) { NSApp.applicationIconImage = image }
                ShippedFiles.addToMainBundle(["CFBundleIconName": "ooidget-app-icon"])
            }
        #endif
        let first =
            all.first { $0.launch == .presented }
            ?? all.first { $0.kind == .document || $0.kind == .group || $0.kind == .window && $0.launch != .suppressed }
        guard let first else { throw OoidgetError(description: "the app has no scene to open") }
        try open(first, in: host)
        // (files named on the command line, as "Open With" does: the app's delegate opens them, as it does the Mac's)
        let files = _Scenes.documentArguments(Array(CommandLine.arguments.dropFirst()))
        if !files.isEmpty {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    NSApp.delegate?.application(NSApp, open: files.map { URL(fileURLWithPath: $0) })
                }
            }
        }
        host.run()
    }

    /// The files among a program's arguments: existing paths with an extension, not a flag nor the value after one.
    static func documentArguments(_ arguments: [String]) -> [String] {
        var found: [String] = []
        var afterFlag = false
        for argument in arguments {
            if argument.hasPrefix("-") {
                afterFlag = !argument.contains("=")
                continue
            }
            let isValue = afterFlag
            afterFlag = false
            if !isValue, !URL(fileURLWithPath: argument).pathExtension.isEmpty,
                FileManager.default.fileExists(atPath: argument)
            {
                found.append(argument)
            }
        }
        return found
    }

    /// The window of a scene by its id, opened if it is not (a second one of a window group).
    public static func open(id: String) {
        guard let scene = scenes.first(where: { $0.id == id }), let host = application else {
            return _Desktop._report("openWindow(id: \(id)): no scene of that name")
        }
        do { try open(scene, in: host) } catch { _Desktop._report("could not open \(id): \(error)") }
    }

    /// Holds a window while it is open.
    private static func keep<V: View>(
        _ window: SceneWindow<V>, as key: String, closing: @escaping () -> Void = {}
    ) {
        opened[key] = window
        windows[key] = window.appKitWindow
        // (a request: the host asks the window's close request, as its own button does, so a document can save first)
        closers[key] = { [weak window] in _ = window?.window.requestClose() }
        window.onClosed = {
            closing()
            opened[key] = nil
            windows[key] = nil
            closers[key] = nil
        }
    }

    /// Closes a scene's window, as `dismissWindow` asks: the one with that id, or (with none) the one in front.
    public static func dismiss(id: String?) {
        let key: String?
        if let id {
            if closers[id] == nil {
                return _Desktop._report("dismissWindow(id: \(id)): no window of that name is open")
            }
            key = id
        } else {
            key = windows.first { $0.value === NSApp.keyWindow }?.key ?? windows.keys.first
        }
        if let key { closers[key]?() }
    }

    /// Whether a document window draws the app's menu bar in its own top. False where the
    /// desktop's menu bar is outside the window, as the Mac's screen bar is: the shortcuts stay,
    /// the bar takes no room.
    public static var drawsDocumentMenuBar = true

    /// The size a document's window opens at: the document scene's own (`.defaultSize`), or 1440 by 900.
    private static var documentSize: CGSize {
        scenes.first { $0.kind == .document }?.size ?? CGSize(width: 1440, height: 900)
    }

    /// A window's view with the app's menu bar over it, where the desktop draws no menu bar of its own (macOS keeps
    /// the menus in the screen's bar, outside every window); the view alone where it does. A window without a document
    /// has nothing to save.
    private static func withMenuBar(_ view: AnyView) -> AnyView {
        guard drawsDocumentMenuBar else { return view }
        let bar = MenuBar(app: appName, commands: scenes.flatMap(\.commands), save: {})
        return AnyView(VStack(spacing: 0) { bar; view })
    }

    /// A window for a document: always a new one. False when none could be made.
    @discardableResult static func openDocumentWindow(
        title: String, view: AnyView, undo: UndoManager, onSave: @escaping () -> Void,
        onClose: @escaping () -> Void, onCloseRequest: (() -> Bool)? = nil
    ) -> Bool {
        guard let host = application else {
            _Desktop._report("no app is running to open \(title)")
            return false
        }
        let bar = MenuBar(app: appName, commands: scenes.flatMap(\.commands), save: onSave)
        let root = VStack(spacing: 0) {
            if _Scenes.drawsDocumentMenuBar {
                bar
            } else {
                bar.frame(height: 0).clipped().allowsHitTesting(false)
            }
            view
        }
        .environment(changing: {
            $0.openWindow = OpenWindowAction { id in _Scenes.open(id: id) }
            $0.openSettings = OpenSettingsAction { _Scenes.open(id: settingsID) }
            $0.dismissWindow = DismissWindowAction { _Scenes.dismiss(id: $0) }
            $0.scenePhase = .active
            $0.undoManager = undo
        })
        do {
            let window = try SceneWindow(host, title: title, view: root, size: documentSize)
            if let onCloseRequest { window.onCloseRequest(onCloseRequest) }
            keep(window, as: "document-\(UUID().uuidString)", closing: onClose)
            return true
        } catch {
            _Desktop._report("could not open \(title): \(error)")
            return false
        }
    }

    private static func open(_ scene: _SceneInfo, in host: Application) throws {
        let key = scene.id ?? scene.title
        if scene.kind != .group, opened[key] != nil { return }
        var size = scene.size ?? CGSize(width: 900, height: 640)
        let root = withMenuBar(scene.make())
            .environment(changing: {
                $0.openWindow = OpenWindowAction { id in _Scenes.open(id: id) }
                $0.openSettings = OpenSettingsAction { _Scenes.open(id: settingsID) }
                $0.dismissWindow = DismissWindowAction { _Scenes.dismiss(id: $0) }
                $0.scenePhase = .active
            })
        if scene.contentSized {
            // (the scene's size, as far as the content takes it)
            let asked = ViewHost(host, view: root, size: size).fittingSize(Proposal(size))
            size = SceneWindow<AnyView>.windowSize(asked) ?? size
        }
        let window = try SceneWindow(host, title: scene.title, view: root, size: size)
        if scene.contentSized { window.sizeToContent() }
        keep(window, as: key)
    }
}
