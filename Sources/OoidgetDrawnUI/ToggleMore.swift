import DeveloperToolsSupport
import Foundation
import OoidgetAppKit

extension Toggle {
    private static func binding<T: RandomAccessCollection>(
        _ sources: T, _ path: KeyPath<T.Element, Binding<Bool>>
    ) -> Binding<Bool> {
        if let first = sources.first { return first[keyPath: path] }
        return Binding(get: { false }, set: { _ in })
    }
    public init<T: RandomAccessCollection>(
        sources: T, isOn: KeyPath<T.Element, Binding<Bool>>, @ViewBuilder label: () -> Label
    ) {
        self.init(isOn: Self.binding(sources, isOn), label: label)
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, sources: T, isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == Text {
        self.init(isOn: Self.binding(sources, isOn)) { Text(titleKey) }
    }
    @_disfavoredOverload public init<T: RandomAccessCollection>(
        _ titleResource: LocalizedStringResource, sources: T, isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == Text {
        self.init(isOn: Self.binding(sources, isOn)) { Text(titleResource) }
    }
    @_disfavoredOverload public init<T: RandomAccessCollection, S: StringProtocol>(
        _ title: S, sources: T, isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == Text {
        self.init(isOn: Self.binding(sources, isOn)) { Text(title) }
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: T,
        isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == OoidgetDrawnUI.Label<Text, Image> {
        self.init(isOn: Self.binding(sources, isOn)) { OoidgetDrawnUI.Label(titleKey, systemImage: systemImage) }
    }
    @_disfavoredOverload public init<T: RandomAccessCollection>(
        _ titleResource: LocalizedStringResource, systemImage: String, sources: T,
        isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == OoidgetDrawnUI.Label<Text, Image> {
        self.init(isOn: Self.binding(sources, isOn)) {
            OoidgetDrawnUI.Label(titleResource, systemImage: systemImage)
        }
    }
    @_disfavoredOverload public init<T: RandomAccessCollection, S: StringProtocol>(
        _ title: S, systemImage: String, sources: T, isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == OoidgetDrawnUI.Label<Text, Image> {
        self.init(isOn: Self.binding(sources, isOn)) { OoidgetDrawnUI.Label(title, systemImage: systemImage) }
    }
    public init<T: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, image: ImageResource, sources: T,
        isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == OoidgetDrawnUI.Label<Text, Image> {
        self.init(isOn: Self.binding(sources, isOn)) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init<T: RandomAccessCollection>(
        _ titleResource: LocalizedStringResource, image: ImageResource, sources: T,
        isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == OoidgetDrawnUI.Label<Text, Image> {
        self.init(isOn: Self.binding(sources, isOn)) {
            OoidgetDrawnUI.Label(titleResource, image: image.name)
        }
    }
    @_disfavoredOverload public init<T: RandomAccessCollection, S: StringProtocol>(
        _ title: S, image: ImageResource, sources: T, isOn: KeyPath<T.Element, Binding<Bool>>
    ) where Label == OoidgetDrawnUI.Label<Text, Image> {
        self.init(isOn: Self.binding(sources, isOn)) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
}
extension Toggle where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, image: ImageResource, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: ImageResource, isOn: Binding<Bool>
    ) {
        self.init(isOn: isOn) { OoidgetDrawnUI.Label(titleResource, image: image.name) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image: ImageResource, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
}
