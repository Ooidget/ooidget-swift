import Combine
import DeveloperToolsSupport
import Foundation
import Observation
import OoidgetAppKit
import OoidgetCoreGraphics
import OoidgetUTType

public struct PresentedWindowContent<Data, Content>: View where Data: Decodable & Encodable & Hashable, Content: View {
    let content: Content
    public typealias Body = Never
    public var body: Never { _noBody() }
}
extension PresentedWindowContent: Primitive where Data: Decodable & Encodable & Hashable, Content: View {
    func nodes(_ context: Context) -> [Node] { context.holding(content, as: "presented") }
}

public struct BackgroundTask<Input, Output> {
    let kind: Int
    public static var urlSession: BackgroundTask<String, Void> { .init(kind: 0) }
    public static func urlSession(_ identifier: String) -> BackgroundTask<Void, Void> { .init(kind: 1) }
    public static func urlSession(matching predicate: @escaping (String) -> Bool) -> BackgroundTask<String, Void> {
        .init(kind: 2)
    }
}

public protocol MenuBarExtraStyle {}
public struct AutomaticMenuBarExtraStyle: MenuBarExtraStyle { public init() {} }
public struct PullDownMenuBarExtraStyle: MenuBarExtraStyle { public init() {} }
public struct WindowMenuBarExtraStyle: MenuBarExtraStyle { public init() {} }
extension MenuBarExtraStyle where Self == AutomaticMenuBarExtraStyle {
    public static var automatic: AutomaticMenuBarExtraStyle { .init() }
}
extension MenuBarExtraStyle where Self == PullDownMenuBarExtraStyle {
    public static var menu: PullDownMenuBarExtraStyle { .init() }
}
extension MenuBarExtraStyle where Self == WindowMenuBarExtraStyle {
    public static var window: WindowMenuBarExtraStyle { .init() }
}

public struct WindowDragGesture: Gesture {
    public struct Value: Equatable { public init() {} }
    public init() {}
    public func _install(_ target: GestureTarget, _ memory: GestureMemory) {}
}

extension WindowGroup {
    @_disfavoredOverload public init(_ titleKey: LocalizedStringKey, @ViewBuilder makeContent: () -> Content) {
        self.init(storedTitle: String(describing: titleKey), id: nil, content: makeContent())
    }
    @_disfavoredOverload public init(_ title: Text, @ViewBuilder makeContent: () -> Content) {
        self.init(storedTitle: title.string, id: nil, content: makeContent())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder makeContent: () -> Content
    ) {
        self.init(storedTitle: titleResource.key, id: nil, content: makeContent())
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder makeContent: () -> Content) {
        self.init(storedTitle: String(title), id: nil, content: makeContent())
    }
    @_disfavoredOverload public init(@ViewBuilder makeContent: () -> Content) {
        self.init(storedTitle: "", id: nil, content: makeContent())
    }
    @_disfavoredOverload public init(id: String, @ViewBuilder makeContent: () -> Content) {
        self.init(storedTitle: "", id: id, content: makeContent())
    }
    @_disfavoredOverload public init(
        _ titleKey: LocalizedStringKey, id: String, @ViewBuilder makeContent: () -> Content
    ) {
        self.init(storedTitle: String(describing: titleKey), id: id, content: makeContent())
    }
    @_disfavoredOverload public init(_ title: Text, id: String, @ViewBuilder makeContent: () -> Content) {
        self.init(storedTitle: title.string, id: id, content: makeContent())
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, id: String, @ViewBuilder makeContent: () -> Content
    ) {
        self.init(storedTitle: titleResource.key, id: id, content: makeContent())
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, id: String, @ViewBuilder makeContent: () -> Content
    ) {
        self.init(storedTitle: String(title), id: id, content: makeContent())
    }
}

extension MenuBarExtra where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) {
            OoidgetDrawnUI.Label(String(titleResource.key), systemImage: systemImage)
        }
    }
    public init<S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage: String, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) {
            OoidgetDrawnUI.Label(String(titleResource.key), systemImage: systemImage)
        }
    }
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
    public init(
        _ titleKey: LocalizedStringKey, image: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, image: image) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: String, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(String(titleResource.key), image: image) }
    }
    public init<S: StringProtocol>(
        _ title: S, image: String, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, image: image) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: String, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(String(titleResource.key), image: image) }
    }
    @_disfavoredOverload public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(String(titleResource.key), image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: ImageResource, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(String(titleResource.key), image: image.name) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, image: ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, image: ImageResource, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
}
extension MenuBarExtra {
    public init(
        isInserted: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label
    ) {
        self.init(content: content, label: label)
    }
}

extension Scene {
    public func backgroundTask<T, U>(_ task: BackgroundTask<T, U>, action: @escaping (T) async -> U) -> some Scene {
        self
    }
    public func commandsRemoved() -> some Scene { self }
    public func commandsReplaced<C: Commands>(@CommandsBuilder content: () -> C) -> some Scene { self }
    public func defaultAppStorage(_ storage: UserDefaults) -> some Scene { self }
    public func defaultWindowPlacement(
        _ placement: @escaping (WindowLayoutRoot, WindowPlacementContext) -> WindowPlacement
    ) -> some Scene { self }
    public func handlesExternalEvents(matching events: Set<String>) -> some Scene { self }
    public func immersionStyle(selection: Binding<any ImmersionStyle>, in styles: any ImmersionStyle...) -> some Scene {
        self
    }
    public func menuBarExtraStyle<S: MenuBarExtraStyle>(_ style: S) -> some Scene { self }
    public func windowIdealPlacement(
        _ placement: @escaping (WindowLayoutRoot, WindowPlacementContext) -> WindowPlacement
    ) -> some Scene { self }
    public func windowIdealSize(_ size: WindowIdealSize) -> some Scene { self }
    public func windowLevel(_ level: WindowLevel) -> some Scene { self }
    public func windowManagerRole(_ role: WindowManagerRole) -> some Scene { self }
}

extension OpenWindowAction {
    public struct SharingBehavior: Sendable {
        public init() {}
    }
    @MainActor public func callAsFunction<T: Decodable & Encodable & Hashable>(value: T) {}
    @MainActor public func callAsFunction<T: Decodable & Encodable & Hashable>(id: String, value: T) {}
    @MainActor public func callAsFunction(id: String, sharingBehavior: SharingBehavior) throws {}
    @MainActor public func callAsFunction<T: Decodable & Encodable & Hashable>(
        value: T, sharingBehavior: SharingBehavior
    ) throws {}
    @MainActor public func callAsFunction<T: Decodable & Encodable & Hashable>(
        id: String, value: T, sharingBehavior: SharingBehavior
    ) throws {}
}
extension DismissWindowAction {
    @MainActor public func callAsFunction<T: Decodable & Encodable & Hashable>(value: T) {}
    @MainActor public func callAsFunction<T: Decodable & Encodable & Hashable>(id: String, value: T) {}
}
extension OpenURLAction {
    @MainActor public func callAsFunction(_ url: URL, completion: @escaping (Bool) -> Void) {
        callAsFunction(url)
        completion(true)
    }
    @MainActor public func callAsFunction(_ url: URL, prefersInApp: Bool) { callAsFunction(url) }
}

extension NewDocumentButton where Label == Text {
    public init<T: FileDocument>(
        _ titleKey: LocalizedStringKey, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = Text(titleKey)
    }
    @_disfavoredOverload public init<T: FileDocument>(
        _ titleResource: LocalizedStringResource, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = Text(titleResource)
    }
    public init<T: ReferenceFileDocument>(
        _ titleKey: LocalizedStringKey, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = Text(titleKey)
    }
    @_disfavoredOverload public init<T: ReferenceFileDocument>(
        _ titleResource: LocalizedStringResource, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = Text(titleResource)
    }
    public init<T: FileDocument>(
        _ title: Text? = nil, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = title ?? Text("New Document")
    }
    public init<T: ReferenceFileDocument>(
        _ title: Text? = nil, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = title ?? Text("New Document")
    }
    public init<S: StringProtocol, T: FileDocument>(
        _ title: S, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = Text(title)
    }
    public init<S: StringProtocol, T: ReferenceFileDocument>(
        _ title: S, for type: T.Type = T.self, contentType: UTType? = nil,
        prepareDocument: @escaping () async throws -> T? = { nil }
    ) {
        label = Text(title)
    }
}

extension NSWindow {
    @MainActor public final class HostingSheetRepresentation<Content: View> {
        var storage: Content?
        init() {}
        init(rootView: Content) { storage = rootView }
    }
    @MainActor public func beginSheet<Content: View>(
        content: @escaping () -> Content, completionHandler: (() -> Void)? = nil
    ) -> HostingSheetRepresentation<Content> {
        HostingSheetRepresentation(rootView: content())
    }
    @MainActor public func endSheet<Content: View>(_ sheet: HostingSheetRepresentation<Content>) {}
}

extension View {
    public func allowsWindowActivationEvents() -> some View { self }
    public func allowsWindowActivationEvents(_ allows: Bool?) -> some View { self }
    public func focusedSceneObject<T: ObservableObject>(_ object: T) -> some View { self }
    public func focusedSceneObject<T: ObservableObject>(_ object: T?) -> some View { self }
    public func focusedSceneValue<T: AnyObject & Observable>(_ value: T?) -> some View { self }
    public func handlesExternalEvents(preferring preferred: Set<String>, allowing allowed: Set<String>) -> some View {
        self
    }
    public func onCommand(_ selector: Selector, perform action: (() -> Void)?) -> some View { self }
    public func onCopyCommand(perform action: (() -> [NSItemProvider])?) -> some View { self }
    public func onCutCommand(perform action: (() -> [NSItemProvider])?) -> some View { self }
    public func onMoveCommand(perform action: ((MoveCommandDirection) -> Void)?) -> some View { self }
    // swift-format-ignore
    public func onOpenURL(perform action: @escaping (URL) -> ()) -> some View { self }
    public func onOpenURL(prefersInApp: Bool) -> some View { self }
    public func onPasteCommand(
        of types: [String], perform action: @escaping ([NSItemProvider]) -> Void
    ) -> some View { self }
    public func onPasteCommand(
        of types: [UTType], perform action: @escaping ([NSItemProvider]) -> Void
    ) -> some View { self }
    public func onPasteCommand<T>(
        of types: [String], validator: @escaping ([NSItemProvider]) -> T?, perform action: @escaping (T) -> Void
    ) -> some View { self }
    public func onPasteCommand<T>(
        of types: [UTType], validator: @escaping ([NSItemProvider]) -> T?, perform action: @escaping (T) -> Void
    ) -> some View { self }
    public func presentedWindowStyle<S: WindowStyle>(_ style: S) -> some View { self }
    public func windowDismissBehavior(_ behavior: WindowInteractionBehavior) -> some View { self }
    public func windowFullScreenBehavior(_ behavior: WindowInteractionBehavior) -> some View { self }
    public func windowMinimizeBehavior(_ behavior: WindowInteractionBehavior) -> some View { self }
    public func windowResizeAnchor(_ anchor: UnitPoint?) -> some View { self }
    public func windowResizeBehavior(_ behavior: WindowInteractionBehavior) -> some View { self }
}

extension WindowGroup {
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleKey: LocalizedStringKey, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: String(describing: titleKey), id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ title: Text, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: title.string, id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleResource: LocalizedStringResource, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: titleResource.key, id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<S: StringProtocol, T: Decodable & Encodable & Hashable, U: View>(
        _ title: S, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: String(title), id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        for type: T.Type = T.self, @ViewBuilder content: @escaping (Binding<T>) -> U,
        defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(content: {
            PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue())))
        })
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        id: String, for type: T.Type = T.self, @ViewBuilder content: @escaping (Binding<T>) -> U,
        defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: "", id: id,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleKey: LocalizedStringKey, id: String, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: String(describing: titleKey), id: id,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ title: Text, id: String, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: title.string, id: id,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleResource: LocalizedStringResource, id: String, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: titleResource.key, id: id,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<S: StringProtocol, T: Decodable & Encodable & Hashable, U: View>(
        _ title: S, id: String, for type: T.Type = T.self,
        @ViewBuilder content: @escaping (Binding<T>) -> U, defaultValue: @escaping () -> T
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: String(title), id: id,
            content: PresentedWindowContent<T, U>(content: content(Binding<T>.constant(defaultValue()))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleKey: LocalizedStringKey, for type: T.Type, @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: String(describing: titleKey), id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ title: Text, for type: T.Type, @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: title.string, id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleResource: LocalizedStringResource, for type: T.Type,
        @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: titleResource.key, id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))))
    }
    @_disfavoredOverload public init<S: StringProtocol, T: Decodable & Encodable & Hashable, U: View>(
        _ title: S, for type: T.Type, @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            storedTitle: String(title), id: nil,
            content: PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))))
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        for type: T.Type, @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(content: { PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))) })
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        id: String, for type: T.Type, @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init("", id: id, content: { PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))) })
    }
    public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleKey: LocalizedStringKey, id: String, for type: T.Type,
        @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            String(describing: titleKey), id: id,
            content: { PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))) })
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ titleResource: LocalizedStringResource, id: String, for type: T.Type,
        @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            titleResource.key, id: id,
            content: { PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))) })
    }
    @_disfavoredOverload public init<S: StringProtocol, T: Decodable & Encodable & Hashable, U: View>(
        _ title: S, id: String, for type: T.Type,
        @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            String(title), id: id,
            content: { PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))) })
    }
    @_disfavoredOverload public init<T: Decodable & Encodable & Hashable, U: View>(
        _ title: Text, id: String, for type: T.Type,
        @ViewBuilder content: @escaping (Binding<T?>) -> U
    ) where Content == PresentedWindowContent<T, U> {
        self.init(
            title.string, id: id,
            content: { PresentedWindowContent<T, U>(content: content(Binding<T?>.constant(nil))) })
    }
}

public struct DefaultWindowStyle: WindowStyle {
    public typealias _Body = Never
    public init() {}
}
public struct HiddenTitleBarWindowStyle: WindowStyle {
    public typealias _Body = Never
    public init() {}
}
public struct PlainWindowStyle: WindowStyle {
    public typealias _Body = Never
    public init() {}
}
public struct TitleBarWindowStyle: WindowStyle {
    public typealias _Body = Never
    public init() {}
}
extension WindowStyle where Self == DefaultWindowStyle {
    public static var automatic: DefaultWindowStyle { .init() }
}
extension WindowStyle where Self == HiddenTitleBarWindowStyle {
    public static var hiddenTitleBar: HiddenTitleBarWindowStyle { .init() }
}
extension WindowStyle where Self == PlainWindowStyle {
    public static var plain: PlainWindowStyle { .init() }
}
extension WindowStyle where Self == TitleBarWindowStyle {
    public static var titleBar: TitleBarWindowStyle { .init() }
}
public struct ImmersionChangeContext { public var amount: Double? }
public struct DefaultDocumentGroupLaunchActions: View {
    public init() {}
    public var body: some View { EmptyView() }
}
public protocol DocumentBaseBox {
    associatedtype Document
    var base: Document? { get set }
}
extension NSApplication {
    public func addSceneRepresentation<S: Scene>(_ representation: NSHostingSceneRepresentation<S>) {}
}
extension NSWindow.HostingSheetRepresentation {
    public var rootView: Content {
        get { storage! }
        set { storage = newValue }
    }
}
extension OpenWindowAction.SharingBehavior {
    public static var requested: OpenWindowAction.SharingBehavior { .init() }
    public static var required: OpenWindowAction.SharingBehavior { .init() }
}
extension OpenURLAction.Result {
    public static func systemAction(_ url: URL) -> OpenURLAction.Result { .systemAction }
    public static func systemAction(_ url: URL? = nil, prefersInApp: Bool) -> OpenURLAction.Result { .systemAction }
}
