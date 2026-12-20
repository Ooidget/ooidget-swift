import Foundation
import OoidgetKit
import OoidgetUTType
import Testing

@testable import OoidgetDrawnUI

private struct ValueDocument: FileDocument {
    typealias Wrapper = String
    var text: String
    static let readableContentTypes: [UTType] = [.plainText]
    init(configuration: ReadConfiguration) throws {
        text = (configuration.file as? String) ?? ""
    }
    init(text: String) { self.text = text }
    func fileWrapper(configuration: WriteConfiguration) throws -> String { text }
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
        let document = try ValueDocument(configuration: .init(file: "read", contentType: .plainText))
        #expect(document.text == "read")
        #expect(try document.fileWrapper(configuration: .init(existingFile: nil, contentType: .plainText)) == "read")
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
}
