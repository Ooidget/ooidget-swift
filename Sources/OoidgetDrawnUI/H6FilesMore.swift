import CoreTransferable
import Foundation
import OoidgetAppKit
import OoidgetUTType

extension View {
    public func contentToolbar<T: ToolbarContent>(
        for placement: ContentToolbarPlacement, @ToolbarContentBuilder content: () -> T
    ) -> some View {
        self
    }
    @_disfavoredOverload public func contentToolbar<T: View>(
        for placement: ContentToolbarPlacement, @ViewBuilder content: () -> T
    ) -> some View {
        self
    }
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self, isEnabled: Bool = true,
        action: @escaping ([T], DropSession) -> Void
    ) -> some View {
        self
    }
    public func exportableToServices<T: Transferable>(_ export: @escaping () -> [T]) -> some View {
        self
    }
    public func exportableToServices<T: Transferable>(
        _ export: @escaping () -> [T], onEdit: @escaping ([T]) -> Bool
    ) -> some View {
        self
    }
    public func fileDialogURLEnabled(_ enabled: Predicate<URL>) -> some View { self }
    public func fileExporterFilenameLabel(_ labelKey: LocalizedStringKey) -> some View { self }
    public func fileExporterFilenameLabel(_ labelResource: LocalizedStringResource) -> some View { self }
    public func fileExporterFilenameLabel(_ label: Text?) -> some View { self }
    public func fileExporterFilenameLabel<S: StringProtocol>(_ label: S) -> some View { self }

    public func fileExporter<T: FileDocument>(
        isPresented: Binding<Bool>, document: T?, contentType: UTType, defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> some View {
        self
    }
    public func fileExporter<T: ReferenceFileDocument>(
        isPresented: Binding<Bool>, document: T?, contentType: UTType, defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> some View {
        self
    }
    public func fileExporter<T: WritableDocument>(
        isPresented: Binding<Bool>, document: T?, contentType: UTType? = nil, defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void,
        onCancellation: (() -> Void)? = nil
    ) -> some View where T.Writer.Destination == URL {
        self
    }
    public func fileExporter<T: FileDocument>(
        isPresented: Binding<Bool>, document: T?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View {
        self
    }
    public func fileExporter<T: ReferenceFileDocument>(
        isPresented: Binding<Bool>, document: T?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View {
        self
    }
    public func fileExporter<T: Collection>(
        isPresented: Binding<Bool>, documents: T, contentType: UTType,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void
    ) -> some View where T.Element: FileDocument {
        self
    }
    public func fileExporter<T: Collection>(
        isPresented: Binding<Bool>, documents: T, contentType: UTType,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void
    ) -> some View where T.Element: ReferenceFileDocument {
        self
    }
    public func fileExporter<T: Collection>(
        isPresented: Binding<Bool>, documents: T, contentTypes: [UTType] = [],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping () -> Void = {}
    ) -> some View where T.Element: FileDocument {
        self
    }
    public func fileExporter<T: Collection>(
        isPresented: Binding<Bool>, documents: T, contentTypes: [UTType] = [],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping () -> Void = {}
    ) -> some View where T.Element: ReferenceFileDocument {
        self
    }
    public func fileExporter<T: Collection>(
        isPresented: Binding<Bool>, documents: T, contentTypes: [UTType] = [],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: (() -> Void)? = nil
    ) -> some View where T.Element: WritableDocument, T.Element.Writer.Destination == URL {
        self
    }
    public func fileExporter<T: Transferable>(
        isPresented: Binding<Bool>, item: T?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View {
        self
    }
    public func fileExporter<T: Collection, U: Transferable>(
        isPresented: Binding<Bool>, items: T, contentTypes: [UTType] = [],
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View where U == T.Element {
        self
    }
    public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType],
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> some View {
        self
    }
    public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void
    ) -> some View {
        self
    }
    public func fileMover(
        isPresented: Binding<Bool>, file: URL?,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void
    ) -> some View {
        self
    }
    public func fileMover(
        isPresented: Binding<Bool>, file: URL?,
        onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void
    ) -> some View {
        self
    }
    public func fileMover<T: Collection>(
        isPresented: Binding<Bool>, files: T,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void
    ) -> some View where T.Element == URL {
        self
    }
    public func fileMover<T: Collection>(
        isPresented: Binding<Bool>, files: T,
        onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void
    ) -> some View where T.Element == URL {
        self
    }

    public func navigationDocument<T: Transferable>(_ item: T) -> some View { self }
    public func navigationDocument(_ url: URL) -> some View { self }
    public func navigationDocument<T: Transferable>(
        _ item: T, preview: SharePreview<Never, Never>
    ) -> some View {
        self
    }
    public func navigationDocument<T: Transferable, U: Transferable>(
        _ item: T, preview: SharePreview<Never, U>
    ) -> some View {
        self
    }
    public func navigationDocument<T: Transferable, U: Transferable>(
        _ item: T, preview: SharePreview<U, Never>
    ) -> some View {
        self
    }
    public func navigationDocument<T: Transferable, U: Transferable, V: Transferable>(
        _ item: T, preview: SharePreview<U, V>
    ) -> some View {
        self
    }
    public func pasteDestination<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping ([T]) -> Void,
        validator: @escaping ([T]) -> [T] = { $0 }
    ) -> some View {
        self
    }
}
