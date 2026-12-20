public import Foundation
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

@MainActor @resultBuilder public enum SceneBuilder {
    public static func buildBlock(_ first: any Scene, _ rest: any Scene...) -> _SceneList {
        _SceneList(scenes: [first] + rest)
    }
    /// A primitive's body, which says nothing and is never read.
    public static func buildBlock() -> Never { fatalError("a scene without a body has none to read") }
    public static func buildOptional(_ scene: _SceneList?) -> _SceneList { scene ?? _SceneList(scenes: []) }
    public static func buildEither(first scene: _SceneList) -> _SceneList { scene }
    public static func buildEither(second scene: _SceneList) -> _SceneList { scene }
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

public struct WindowStyle: Sendable {
    public static let automatic = WindowStyle()
    public static let hiddenTitleBar = WindowStyle()
    public static let titleBar = WindowStyle()
    public static let plain = WindowStyle()
}
public struct WindowResizability: Sendable, Equatable {
    let kind: Int
    public static let automatic = WindowResizability(kind: 0)
    public static let contentSize = WindowResizability(kind: 1)
    public static let contentMinSize = WindowResizability(kind: 2)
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
        let made = content()
        return changed { $0.commands.append(made) }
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
    public func windowStyle(_ style: WindowStyle) -> some Scene { changed { _ in } }
    public func windowBackgroundDragBehavior(_ behavior: WindowInteractionBehavior) -> some Scene { changed { _ in } }
    public func restorationBehavior(_ behavior: SceneRestorationBehavior) -> some Scene { changed { _ in } }
    public func defaultPosition(_ position: UnitPoint) -> some Scene { changed { _ in } }
    public func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> some Scene {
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

    public init<S: StringProtocol>(_ title: S, id: String, @ViewBuilder content: () -> Content) {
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

    public init(@ViewBuilder content: () -> Content) {
        title = ""
        id = nil
        self.content = content()
    }
    public init<S: StringProtocol>(_ title: S, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = String(title)
        self.id = id
        self.content = content()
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

/// What a document is read from. The file wrapper is the app's own type (Foundation has none off Apple's systems).
public struct FileDocumentReadConfiguration<Wrapper> {
    public let file: Wrapper
    public let contentType: UTType
    public init(file: Wrapper, contentType: UTType) {
        self.file = file
        self.contentType = contentType
    }
}
public struct FileDocumentWriteConfiguration<Wrapper> {
    public let existingFile: Wrapper?
    public let contentType: UTType
    public init(existingFile: Wrapper?, contentType: UTType) {
        self.existingFile = existingFile
        self.contentType = contentType
    }
}

/// A document that is one object, kept as the person edits it and saved from a snapshot of it.
public protocol ReferenceFileDocument: ObservableObject {
    associatedtype Snapshot
    /// The type a document's files are wrapped in: Foundation's `FileWrapper` on Apple's systems.
    associatedtype Wrapper
    typealias ReadConfiguration = FileDocumentReadConfiguration<Wrapper>
    typealias WriteConfiguration = FileDocumentWriteConfiguration<Wrapper>
    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }
    init(configuration: FileDocumentReadConfiguration<Wrapper>) throws
    func snapshot(contentType: UTType) throws -> Snapshot
    func fileWrapper(snapshot: Snapshot, configuration: FileDocumentWriteConfiguration<Wrapper>) throws -> Wrapper
}
extension ReferenceFileDocument {
    public static var writableContentTypes: [UTType] { readableContentTypes }
}

/// What a document group's editor is given for the document it shows.
@MainActor public struct ReferenceFileDocumentConfiguration<Document: ReferenceFileDocument> {
    @ObservedObject public var document: Document
    public var fileURL: URL?
    public init(document: Document, fileURL: URL?) {
        self.document = document
        self.fileURL = fileURL
    }
    public var isEditable: Bool { true }
}

/// Windows each of a document: a new one opens on a new document of the app's making.
/// A file wrapper the document group can make from a file on disk: the app's own type says how (Foundation's has `init(url:)`).
public protocol _FileWrapperReadable { static func _read(contentsOf url: URL) throws -> Any }

public struct DocumentGroup<Document: ReferenceFileDocument, Content: View>: Scene {
    let newDocument: () -> Document
    let editor: (ReferenceFileDocumentConfiguration<Document>) -> Content
    public typealias Body = Never
    public var body: Never { return _noBody() }

    public init(
        newDocument: @escaping () -> Document,
        @ViewBuilder editor: @escaping (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) {
        self.newDocument = newDocument
        self.editor = editor
    }
    public func _describe(_ into: inout [_SceneInfo]) {
        let (make, editor) = (newDocument, editor)
        // (the app's New, Open and the gallery's copies make a window each, as a document group does)
        @MainActor func show(_ document: Document, url: URL?, untitled: String = "Untitled") {
            let session = DocumentSession(document: document, url: url, untitled: untitled)
            let view = editor(.init(document: document, fileURL: url))
            var key = url.map(_OpenFiles.key)
            session.mayUse = { _OpenFiles.documents[_OpenFiles.key($0)] == nil }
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
                })
            if opened, let key { _OpenFiles.documents[key] = document }
        }
        _Desktop.newDocument = { show(make(), url: nil) }
        _Desktop.documentsArePackages =
            !Document.readableContentTypes.isEmpty
            && Document.readableContentTypes.allSatisfy { $0.conforms(to: .package) }
        if let readable = Document.Wrapper.self as? any _FileWrapperReadable.Type {
            @MainActor func read(_ url: URL) throws -> Document {
                guard let file = try readable._read(contentsOf: url) as? Document.Wrapper else {
                    throw CocoaError(.fileReadUnknown)
                }
                let kind = Document.readableContentTypes.first ?? .data
                return try Document(configuration: FileDocumentReadConfiguration(file: file, contentType: kind))
            }
            _Desktop.duplicateDocument = { url, _, name in
                let document = try read(url)
                // (as AppKit titles such a copy: tango's `tasks/mac/windows/editor.jpg`, a gallery example's)
                let copied = name ?? url.deletingPathExtension().lastPathComponent
                show(document, url: nil, untitled: "Untitled (\(copied) copy)")
                return document
            }
            _Desktop.openDocument = { url, _, done in
                // (a file already open has its one editor: a second would write over it)
                if let open = _OpenFiles.documents[_OpenFiles.key(url)] { return done(open, true, nil) }
                do {
                    let document = try read(url)
                    show(document, url: url)
                    done(document, false, nil)
                } catch { done(nil, false, error) }
            }
        }
        into.append(
            _SceneInfo(
                kind: .document, id: nil, title: "Untitled",
                make: {
                    AnyView(editor(ReferenceFileDocumentConfiguration(document: make(), fileURL: nil)))
                }))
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

@MainActor @resultBuilder public enum CommandsBuilder {
    public static func buildBlock(_ first: any Commands, _ rest: any Commands...) -> _CommandList {
        _CommandList(commands: [first] + rest)
    }
    public static func buildBlock() -> Never { fatalError("commands without a body have none to read") }
    public static func buildOptional(_ commands: _CommandList?) -> _CommandList {
        commands ?? _CommandList(commands: [])
    }
    public static func buildEither(first commands: _CommandList) -> _CommandList { commands }
    public static func buildEither(second commands: _CommandList) -> _CommandList { commands }
}

/// Items in a place of a menu there is: in place of, before or after what is there.
public struct CommandGroup<Content: View>: Commands {
    let placement: CommandGroupPlacement
    let edge: String
    let content: Content
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(replacing placement: CommandGroupPlacement, @ViewBuilder content: () -> Content) {
        (self.placement, edge, self.content) = (placement, "replacing", content())
    }
    public init(before placement: CommandGroupPlacement, @ViewBuilder content: () -> Content) {
        (self.placement, edge, self.content) = (placement, "before", content())
    }
    public init(after placement: CommandGroupPlacement, @ViewBuilder content: () -> Content) {
        (self.placement, edge, self.content) = (placement, "after", content())
    }
    public func _menus(_ into: inout [_CommandMenu]) {
        into.append(_CommandMenu(title: nil, placement: placement, edge: edge, items: AnyView(content)))
    }
}

/// A menu of the app's own.
public struct CommandMenu<Content: View>: Commands {
    let title: String
    let content: Content
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.title = String(title)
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
    _AppDelegateAdaptor
{
    private final class Box {
        var value: DelegateType?
    }
    private let box = Box()
    private let make: () -> DelegateType

    public init(_ type: DelegateType.Type) {
        make = { DelegateType() }
    }
    public var wrappedValue: DelegateType {
        if let value = box.value { return value }
        let value = make()
        box.value = value
        return value
    }
    public func _install() { NSApp.delegate = wrappedValue }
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
    private static var application: Application?

    private static var appName = ""

    public static func run(_ all: [_SceneInfo], name: String) throws {
        scenes = all
        appName = name.hasSuffix("App") ? String(name.dropLast(3)) : name
        let host = try AdapterFonts.application(name: name)
        application = host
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
        window.onClosed = {
            closing()
            opened[key] = nil
        }
    }

    /// A window for a document: always a new one. False when none could be made.
    @discardableResult static func openDocumentWindow(
        title: String, view: AnyView, undo: UndoManager, onSave: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) -> Bool {
        guard let host = application else {
            _Desktop._report("no app is running to open \(title)")
            return false
        }
        let bar = MenuBar(app: appName, commands: scenes.flatMap(\.commands), save: onSave)
        let root = VStack(spacing: 0) {
            bar
            view
        }
        .environment(changing: {
            $0.openWindow = OpenWindowAction { id in _Scenes.open(id: id) }
            $0.openSettings = OpenSettingsAction { _Scenes.open(id: settingsID) }
            $0.scenePhase = .active
            $0.undoManager = undo
        })
        do {
            let window = try SceneWindow(host, title: title, view: root, size: CGSize(width: 1440, height: 900))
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
        let root = scene.make()
            .environment(changing: {
                $0.openWindow = OpenWindowAction { id in _Scenes.open(id: id) }
                $0.openSettings = OpenSettingsAction { _Scenes.open(id: settingsID) }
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
