import CoreTransferable
import Foundation
import OoidgetCoreGraphics

/// A collection holding one element.
public struct CollectionOfOne<Element>: RandomAccessCollection {
    public var element: Element
    public init(_ element: Element) { self.element = element }
    public var startIndex: Int { 0 }
    public var endIndex: Int { 1 }
    public subscript(index: Int) -> Element { element }
}

/// A preview for a share link.
public struct SharePreview<Image: Transferable, Icon: Transferable>: Sendable {
    let title: String
    public init(_ titleKey: LocalizedStringKey, image: Image, icon: Icon) { self.title = titleKey.key }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, image: Image, icon: Icon) {
        self.title = titleResource.key
    }
    public init(_ title: Text, image: Image, icon: Icon) { self.title = title.string }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image: Image, icon: Icon) {
        self.title = String(title)
    }
}
extension SharePreview where Image == Never {
    public init(_ titleKey: LocalizedStringKey, icon: Icon) { self.title = titleKey.key }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, icon: Icon) {
        self.title = titleResource.key
    }
    public init(_ title: Text, icon: Icon) { self.title = title.string }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, icon: Icon) { self.title = String(title) }
}
extension SharePreview where Icon == Never {
    public init(_ titleKey: LocalizedStringKey, image: Image) { self.title = titleKey.key }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, image: Image) {
        self.title = titleResource.key
    }
    public init(_ title: Text, image: Image) { self.title = title.string }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image: Image) { self.title = String(title) }
}
extension SharePreview where Image == Never, Icon == Never {
    public init(_ titleKey: LocalizedStringKey) { self.title = titleKey.key }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource) { self.title = titleResource.key }
    public init(_ title: Text) { self.title = title.string }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S) { self.title = String(title) }
}

/// A view that shares items with the system.
public struct ShareLink<
    Data: RandomAccessCollection, PreviewImage: Transferable, PreviewIcon: Transferable, Label: View
>:
    View
where Data.Element: Transferable {
    let label: Label
    public init(
        items: Data, subject: Text? = nil, message: Text? = nil,
        preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>, @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
    public var body: some View { label }
}
extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Data.Element == String {
    public init(
        items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
    public init(
        _ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil,
        @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
    public init(
        _ title: Text, items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
    public init<S: StringProtocol>(
        _ title: S, items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
}
extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Data.Element == URL {
    public init(
        items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
    public init(
        _ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil,
        @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
    public init(
        _ title: Text, items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
    public init<S: StringProtocol>(
        _ title: S, items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) {
        self.label = label()
    }
}
extension ShareLink
where
    PreviewImage == Never, PreviewIcon == Never, Data.Element == String,
    Label == DefaultShareLinkLabel
{
    public init(items: Data, subject: Text? = nil, message: Text? = nil) { label = DefaultShareLinkLabel() }
    public init(_ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, items: Data, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
    public init(_ title: Text, items: Data, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, items: Data, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
}
extension ShareLink
where
    PreviewImage == Never, PreviewIcon == Never, Data.Element == URL,
    Label == DefaultShareLinkLabel
{
    public init(items: Data, subject: Text? = nil, message: Text? = nil) { label = DefaultShareLinkLabel() }
    public init(_ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, items: Data, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
    public init(_ title: Text, items: Data, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, items: Data, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
}
extension ShareLink
where
    Data == CollectionOfOne<String>, PreviewImage == Never, PreviewIcon == Never,
    Label == DefaultShareLinkLabel
{
    public init(item: String, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    public init(_ titleKey: LocalizedStringKey, item: String, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, item: String, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
    public init(_ title: Text, item: String, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, item: String, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
}
extension ShareLink
where
    Data == CollectionOfOne<URL>, PreviewImage == Never, PreviewIcon == Never,
    Label == DefaultShareLinkLabel
{
    public init(item: URL, subject: Text? = nil, message: Text? = nil) { label = DefaultShareLinkLabel() }
    public init(_ titleKey: LocalizedStringKey, item: URL, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, item: URL, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
    public init(_ title: Text, item: URL, subject: Text? = nil, message: Text? = nil) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, item: URL, subject: Text? = nil, message: Text? = nil
    ) {
        label = DefaultShareLinkLabel()
    }
}
