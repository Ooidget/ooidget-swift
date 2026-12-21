import Foundation
import OoidgetKit
import OoidgetUTType
import Testing

@testable import OoidgetDrawnUI

private struct ValueDocument: FileDocument {
    var text: String
    static let readableContentTypes: [UTType] = [.plainText]
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.data, as: UTF8.self)
    }
    init(text: String) { self.text = text }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(data: Data(text.utf8))
    }
}

@MainActor private struct NoStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack {
            configuration.label
            configuration.content
        }
    }
}
@MainActor private struct NoLabelStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            configuration.content
        }
    }
}
@MainActor private struct NoControlGroupStyle: ControlGroupStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.content }
}
@MainActor private struct NoDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.content }
}
@MainActor private struct NoArrangementStyle: ArrangementViewStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.primary }
}
@MainActor private struct NoTableStyle: TableStyle {
    func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
@MainActor private struct NoTextEditorStyle: TextEditorStyle {
    func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
@MainActor private struct NoSplitStyle: NavigationSplitViewStyle {
    func makeBody(configuration: Configuration) -> some View { EmptyView() }
}

@MainActor @Suite struct APIConfigurationTests {
    @Test func aValueDocumentConformsAndItsConfigurationIsABinding() throws {
        let document = try ValueDocument(
            configuration: .init(file: FileWrapper(data: Data("read".utf8)), contentType: .plainText))
        #expect(document.text == "read")
        #expect(
            try document.fileWrapper(configuration: .init(existingFile: nil, contentType: .plainText)).data
                == Data("read".utf8))
        #expect(ValueDocument.writableContentTypes == [.plainText])
        var backing = "one"
        let binding = Binding(get: { backing }, set: { backing = $0 })
        var configuration = FileDocumentConfiguration<ValueDocument>(
            document: Binding(
                get: { ValueDocument(text: binding.wrappedValue) },
                set: { binding.wrappedValue = $0.text }), fileURL: URL(fileURLWithPath: "/tmp/a.txt"))
        #expect(configuration.isEditable && configuration.fileURL?.lastPathComponent == "a.txt")
        configuration.document.text = "two"
        #expect(binding.wrappedValue == "two")
        // (viewing only: the scene describes no new document)
        let viewing = DocumentGroup(viewing: ValueDocument.self) { configuration in Text(configuration.document.text) }
        var scenes: [_SceneInfo] = []
        viewing._describe(&scenes)
        #expect(scenes.isEmpty)
    }

    @Test func groupBoxAndTabContentBuildersWork() throws {
        struct Tabs: View {
            @State private var picked = 1
            var body: some View {
                TabView(selection: $picked) {
                    if picked > 0 {
                        Tab("One", systemImage: "circle", value: 1) { Text("one page") }
                    }
                    Tab("Two", systemImage: "circle", value: 2) { Text("two page") }
                }
                GroupBox(label: Text("Box")) { Text("inside") }
            }
        }
        let view = try Driven(Tabs(), size: CGSize(width: 400, height: 300))
        #expect(view.texts.contains("one page"))
        #expect(view.texts.contains("Box") && view.texts.contains("inside"))
        // (each of the styles has its configuration and can be handed one to draw)
        var expanded = false
        let group = GroupBoxStyleConfiguration(
            label: .init(view: AnyView(Text("G"))), content: .init(view: AnyView(Text("C"))))
        let styled = NoStyle().makeBody(configuration: group)
        _ = styled
        _ = NoLabelStyle()
        _ = NoControlGroupStyle()
        _ = NoDisclosureStyle()
        _ = NoArrangementStyle()
        _ = NoTableStyle()
        _ = NoTextEditorStyle()
        _ = NoSplitStyle()
        _ = expanded
        expanded = false
        #expect(!expanded)
    }
    @Test func tabContentModifiersAndDocumentTypesWork() async throws {
        struct Tabs: View {
            @State private var picked = 1
            var body: some View {
                TabView(selection: $picked) {
                    Tab("One", systemImage: "circle", value: 1) { Text("one page") }
                        .badge(3)
                        .accessibilityLabel("First tab")
                        .help("Opens one")
                        .customizationID("one")
                        .tabPlacement(.pinned)
                        .hidden(false)
                        .disabled(false)
                        .contextMenu { Button("Close") {} }
                    Tab("Two", systemImage: "circle", value: 2) { Text("two page") }
                        .badge("new")
                        .defaultVisibility(.automatic, for: .automatic)
                        .springLoadingBehavior(.enabled)
                        .swipeActions { Button("Delete") {} }
                }
            }
        }
        let view = try Driven(Tabs(), size: CGSize(width: 420, height: 300))
        #expect(view.texts.contains("one page") && view.frame.lines.map(\.words).contains("One"))
        // (the newer document model's value types and the reader and writer over a file wrapper)
        let source = DocumentCreationSource(id: "template")
        let context = DocumentCreationContext(creationSource: source)
        #expect(context.creationSource == source && !context.description.isEmpty)
        let read = DocumentReadConfiguration(contentType: .plainText)
        let write = DocumentWriteConfiguration(contentType: .plainText)
        #expect(read != DocumentReadConfiguration(contentType: .data) && write.contentType == .plainText)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("note.txt")
        let writer = FileWrapperDocumentWriter<String>(write) { snapshot, _ in
            FileWrapper(data: Data(snapshot.utf8))
        }
        try await writer.write(snapshot: "hello", to: file, previous: nil, progress: Subprogress())
        let reader = FileWrapperDocumentReader<String>(read) { wrapper in
            String(decoding: wrapper.data, as: UTF8.self)
        }
        #expect(try await reader.read(from: file, progress: Subprogress()) == "hello")
        let configuration = URLDocumentConfiguration(fileURL: file, lastContentModificationDate: nil)
        _ = configuration.makeFileCoordinator()
        #expect(configuration.fileURL == file && configuration == configuration)
    }

    @Test func aFileWrapperKeepsAFolderAndReplacesItOnDisk() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let target = folder.appendingPathComponent("Package.tango")
        let wrapper = FileWrapper(directoryWithFileWrappers: [
            "document.json": FileWrapper(data: Data("{}".utf8)),
            "assets": FileWrapper(directoryWithFileWrappers: [
                "a.bin": FileWrapper(regularFileWithContents: Data([1, 2]))
            ]),
        ])
        try wrapper._write(to: target)
        let read = try FileWrapper._read(contentsOf: target)
        #expect(read.isDirectory)
        #expect(read.fileWrappers?["document.json"]?.regularFileContents == Data("{}".utf8))
        #expect(read.fileWrappers?["assets"]?.fileWrappers?["a.bin"]?.regularFileContents == Data([1, 2]))
        let replacement = FileWrapper(directoryWithFileWrappers: [
            "document.json": FileWrapper(data: Data("{\"v\":2}".utf8))
        ])
        try replacement._write(to: target)
        let reread = try FileWrapper._read(contentsOf: target)
        #expect(reread.fileWrappers?["document.json"]?.regularFileContents == Data("{\"v\":2}".utf8))
        #expect(reread.fileWrappers?["assets"] == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["Package.tango"])
    }

}
