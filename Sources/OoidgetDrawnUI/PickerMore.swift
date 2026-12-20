import DeveloperToolsSupport
import Foundation
import OoidgetAppKit

extension Picker {
    private static func sourceBinding<T: RandomAccessCollection>(
        _ sources: T, _ path: KeyPath<T.Element, Binding<SelectionValue>>
    ) -> Binding<SelectionValue> where T.Element == Binding<SelectionValue> {
        if let first = sources.first { return first[keyPath: path] }
        return Binding(get: { fatalError("empty picker sources") }, set: { _ in })
    }
    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content
    ) {
        self.init(titleKey.key, selection: selection, content: content)
    }
    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(titleKey.key, selection: selection, content: content)
    }
    public init<S: StringProtocol>(
        _ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(String(title), selection: selection, content: content)
    }
    public init<L: View, C: View>(
        selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> L,
        @ViewBuilder currentValueLabel: () -> C
    ) {
        self.init(selection: selection, content: content, label: label)
    }
    public init<L: View>(
        selection: Binding<SelectionValue>, label: L, @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content, label: { label })
    }
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(titleKey, systemImage: systemImage, selection: selection, content: content)
    }
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(title, systemImage: systemImage, selection: selection, content: content)
    }
    public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    public init<S: StringProtocol>(
        _ title: S, image: ImageResource, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
    public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(titleKey, image: image, selection: selection, content: content)
    }
    public init<S: StringProtocol>(
        _ title: S, image: ImageResource, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(title, image: image, selection: selection, content: content)
    }
    public init<T: RandomAccessCollection>(
        sources: T, selection: KeyPath<T.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> some View
    ) where T.Element == Binding<SelectionValue> {
        self.init(selection: Self.sourceBinding(sources, selection), content: content, label: label)
    }
    public init<T: RandomAccessCollection, L: View>(
        sources: T, selection: KeyPath<T.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> L, @ViewBuilder currentValueLabel: () -> some View
    ) where T.Element == Binding<SelectionValue> {
        self.init(selection: Self.sourceBinding(sources, selection), content: content, label: label)
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, sources: T, selection: KeyPath<T.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    ) where T.Element == Binding<SelectionValue> {
        self.init(titleKey.key, selection: Self.sourceBinding(sources, selection), content: content)
    }
    public init<T: RandomAccessCollection, C: View>(
        _ titleKey: LocalizedStringKey, sources: T, selection: KeyPath<T.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> C
    ) where T.Element == Binding<SelectionValue> {
        self.init(titleKey.key, selection: Self.sourceBinding(sources, selection), content: content)
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: T,
        selection: KeyPath<T.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content
    ) where T.Element == Binding<SelectionValue> {
        let binding = Self.sourceBinding(sources, selection)
        self.init(selection: binding, content: content) {
            OoidgetDrawnUI.Label(titleKey, systemImage: systemImage)
        }
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: T,
        selection: KeyPath<T.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where T.Element == Binding<SelectionValue> {
        self.init(
            titleKey, systemImage: systemImage, sources: sources, selection: selection, content: content)
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, image: ImageResource, sources: T,
        selection: KeyPath<T.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content
    ) where T.Element == Binding<SelectionValue> {
        let binding = Self.sourceBinding(sources, selection)
        self.init(selection: binding, content: content) {
            OoidgetDrawnUI.Label(titleKey, image: image.name)
        }
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, image: ImageResource, sources: T,
        selection: KeyPath<T.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where T.Element == Binding<SelectionValue> {
        self.init(titleKey, image: image, sources: sources, selection: selection, content: content)
    }
}
