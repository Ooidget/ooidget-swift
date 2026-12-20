import CoreTransferable
import DeveloperToolsSupport
import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

extension ButtonRole {
    public static var close: ButtonRole { .cancel }
    public static var confirm: ButtonRole { .destructive }
}

extension ControlSize: CaseIterable, Comparable {
    public typealias AllCases = [ControlSize]
    public static var allCases: [ControlSize] { [.mini, .small, .regular, .large, .extraLarge] }
    public init(_ size: ControlSize) {
        switch size {
        case .mini: self = .mini
        case .small: self = .small
        case .regular: self = .regular
        case .large: self = .large
        case .extraLarge: self = .extraLarge
        }
    }
    public init(_ size: NSControl.ControlSize) {
        switch size {
        case .mini: self = .mini
        case .small: self = .small
        case .regular: self = .regular
        case .large: self = .large
        @unknown default: self = .regular
        }
    }
    private var order: Int {
        switch self {
        case .mini: 0
        case .small: 1
        case .regular: 2
        case .large: 3
        case .extraLarge: 4
        }
    }
    public static func < (a: ControlSize, b: ControlSize) -> Bool { a.order < b.order }
}

extension AccessoryBarActionButtonStyle {
    public typealias Body = EmptyView
    public func makeBody(configuration: Configuration) -> EmptyView { EmptyView() }
}
extension AccessoryBarButtonStyle {
    public typealias Body = EmptyView
    public func makeBody(configuration: Configuration) -> EmptyView { EmptyView() }
}
extension BorderedButtonMenuStyle { public typealias Body = EmptyView }
extension BorderlessButtonMenuStyle { public typealias Body = EmptyView }
extension ButtonMenuStyle { public typealias Body = EmptyView }
extension DefaultMenuStyle { public typealias Body = EmptyView }
extension BorderedButtonStyle { public typealias Body = EmptyView }
extension BorderedProminentButtonStyle { public typealias Body = EmptyView }
extension BorderlessButtonStyle { public typealias Body = EmptyView }
extension DefaultButtonStyle { public typealias Body = EmptyView }
extension LinkButtonStyle { public typealias Body = EmptyView }
extension PlainButtonStyle { public typealias Body = EmptyView }
extension ButtonToggleStyle { public typealias Body = EmptyView }
extension CheckboxToggleStyle { public typealias Body = EmptyView }
extension DefaultToggleStyle { public typealias Body = EmptyView }
extension SwitchToggleStyle { public typealias Body = EmptyView }

public struct AutomaticLabeledContentStyle: LabeledContentStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        LabeledContentStyleBody(configuration: configuration)
    }
}
public struct DefaultGroupBoxStyle: GroupBoxStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension GroupBoxStyle where Self == DefaultGroupBoxStyle {
    public static var automatic: DefaultGroupBoxStyle { .init() }
}
extension LabeledContentStyle where Self == AutomaticLabeledContentStyle {
    public static var automatic: AutomaticLabeledContentStyle { .init() }
}
struct LabeledContentStyleBody: View {
    let configuration: LabeledContentStyleConfiguration
    var body: some View {
        HStack {
            configuration.label
            configuration.content
        }
    }
}

extension TintShapeStyle {
    public typealias Resolved = Never
}
extension CircularProgressViewStyle {
    public init(tint: Color) { self.init() }
}

extension LabeledContent
where Label == LabeledContentStyleConfiguration.Label, Content == LabeledContentStyleConfiguration.Content {
    public init(_ configuration: LabeledContentStyleConfiguration) {
        self.init(content: { configuration.content }, label: { configuration.label })
    }
}
extension LabeledContent where Label == Text, Content == Text {
    public init<T: FormatStyle>(
        _ titleKey: LocalizedStringKey, value: T.FormatInput, format: T
    ) where T.FormatInput: Equatable, T.FormatOutput == String {
        self.init(content: { Text(format.format(value)) }, label: { Text(titleKey) })
    }
    @_disfavoredOverload public init<T: FormatStyle>(
        _ titleResource: LocalizedStringResource, value: T.FormatInput, format: T
    ) where T.FormatInput: Equatable, T.FormatOutput == String {
        self.init(content: { Text(format.format(value)) }, label: { Text(titleResource) })
    }
    @_disfavoredOverload public init<S: StringProtocol, T: FormatStyle>(
        _ title: S, value: T.FormatInput, format: T
    ) where T.FormatInput: Equatable, T.FormatOutput == String {
        self.init(content: { Text(format.format(value)) }, label: { Text(title) })
    }
}

extension Button where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, image: ImageResource, action: @escaping @MainActor () -> Void) {
        self.init(role: nil, action: action) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: ImageResource, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: nil, action: action) {
            OoidgetDrawnUI.Label(String(titleResource.key), image: image.name)
        }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, image: ImageResource, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: nil, action: action) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
    public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, role: ButtonRole?,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: ImageResource, role: ButtonRole?,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) {
            OoidgetDrawnUI.Label(String(titleResource.key), image: image.name)
        }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, image: ImageResource, role: ButtonRole?, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
}
extension Menu where Label == OoidgetDrawnUI.Label<Text, Image> {
    public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(String(titleResource.key), image: image.name) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, image: ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(title, image: image.name) }
    }
    public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(titleKey, image: image.name) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, image: ImageResource, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content) { OoidgetDrawnUI.Label(String(titleResource.key), image: image.name) }
    }
}
extension MenuStyleConfiguration {
    public var label: Label { Label(view: AnyView(EmptyView())) }
    public var content: Content { Content(view: AnyView(EmptyView())) }
}
extension Menu
where Label == MenuStyleConfiguration.Label, Content == MenuStyleConfiguration.Content {
    public init(_ configuration: MenuStyleConfiguration) {
        self.init(content: { configuration.content }, label: { configuration.label })
    }
}

extension SliderTickBuilder {
    public static func buildBlock<C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent>(
        _ c0: C0, _ c1: C1, _ c2: C2
    ) -> some SliderTickContent<V> where C0.Value == V, C1.Value == V, C2.Value == V {
        CombinedSliderTickContent<V>()
    }
    public static func buildBlock<
        C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3) -> some SliderTickContent<V>
    where C0.Value == V, C1.Value == V, C2.Value == V, C3.Value == V {
        CombinedSliderTickContent<V>()
    }
    public static func buildBlock<
        C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent,
        C4: SliderTickContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4) -> some SliderTickContent<V>
    where C0.Value == V, C1.Value == V, C2.Value == V, C3.Value == V, C4.Value == V {
        CombinedSliderTickContent<V>()
    }
    public static func buildBlock<
        C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent,
        C4: SliderTickContent, C5: SliderTickContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5) -> some SliderTickContent<V>
    where C0.Value == V, C1.Value == V, C2.Value == V, C3.Value == V, C4.Value == V, C5.Value == V {
        CombinedSliderTickContent<V>()
    }
    public static func buildBlock<
        C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent,
        C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6) -> some SliderTickContent<V>
    where C0.Value == V, C1.Value == V, C2.Value == V, C3.Value == V, C4.Value == V, C5.Value == V, C6.Value == V {
        CombinedSliderTickContent<V>()
    }
    public static func buildBlock<
        C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent,
        C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent, C7: SliderTickContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7)
        -> some SliderTickContent<V>
    where
        C0.Value == V, C1.Value == V, C2.Value == V, C3.Value == V, C4.Value == V, C5.Value == V,
        C6.Value == V, C7.Value == V
    {
        CombinedSliderTickContent<V>()
    }
    public static func buildBlock<
        C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent,
        C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent, C7: SliderTickContent,
        C8: SliderTickContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8)
        -> some SliderTickContent<V>
    where
        C0.Value == V, C1.Value == V, C2.Value == V, C3.Value == V, C4.Value == V, C5.Value == V,
        C6.Value == V, C7.Value == V, C8.Value == V
    {
        CombinedSliderTickContent<V>()
    }
    public static func buildBlock<
        C0: SliderTickContent, C1: SliderTickContent, C2: SliderTickContent, C3: SliderTickContent,
        C4: SliderTickContent, C5: SliderTickContent, C6: SliderTickContent, C7: SliderTickContent,
        C8: SliderTickContent, C9: SliderTickContent
    >(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9)
        -> some SliderTickContent<V>
    where
        C0.Value == V, C1.Value == V, C2.Value == V, C3.Value == V, C4.Value == V, C5.Value == V,
        C6.Value == V, C7.Value == V, C8.Value == V, C9.Value == V
    {
        CombinedSliderTickContent<V>()
    }
    public static func buildIf<T: SliderTickContent>(_ content: T?) -> some SliderTickContent<T.Value>
    where T.Value == V {
        CombinedSliderTickContent<V>()
    }
}
struct CombinedSliderTickContent<V: BinaryFloatingPoint>: SliderTickContent {
    typealias Value = V
    typealias Body = [SliderTick<V>]
    var body: [SliderTick<V>] { [] }
}
extension TupleSliderTickContent {
    public typealias TicksCollection = [SliderTick<V>]
    public var value: V {
        get { ticks.first?.value ?? 0 }
        set {}
    }
}

extension ShareLink where Label == DefaultShareLinkLabel {
    public init(
        items: Data, subject: Text? = nil, message: Text? = nil,
        preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) {
        label = DefaultShareLinkLabel()
    }
    public init(
        _ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil,
        preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, items: Data, subject: Text? = nil, message: Text? = nil,
        preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) {
        label = DefaultShareLinkLabel()
    }
    public init(
        _ title: Text, items: Data, subject: Text? = nil, message: Text? = nil,
        preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, items: Data, subject: Text? = nil, message: Text? = nil,
        preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) {
        label = DefaultShareLinkLabel()
    }
    public init<T: Transferable>(
        item: T, subject: Text? = nil, message: Text? = nil,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where Data == CollectionOfOne<T> {
        label = DefaultShareLinkLabel()
    }
    public init<T: Transferable>(
        _ titleKey: LocalizedStringKey, item: T, subject: Text? = nil, message: Text? = nil,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where Data == CollectionOfOne<T> {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init<T: Transferable>(
        _ titleResource: LocalizedStringResource, item: T, subject: Text? = nil, message: Text? = nil,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where Data == CollectionOfOne<T> {
        label = DefaultShareLinkLabel()
    }
    public init<T: Transferable>(
        _ title: Text, item: T, subject: Text? = nil, message: Text? = nil,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where Data == CollectionOfOne<T> {
        label = DefaultShareLinkLabel()
    }
    @_disfavoredOverload public init<T: Transferable, S: StringProtocol>(
        _ title: S, item: T, subject: Text? = nil, message: Text? = nil,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where Data == CollectionOfOne<T> {
        label = DefaultShareLinkLabel()
    }
}
extension ShareLink where Data == CollectionOfOne<String>, PreviewImage == Never, PreviewIcon == Never {
    public init(item: String, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        self.label = label()
    }
}
extension ShareLink where Data == CollectionOfOne<URL>, PreviewImage == Never, PreviewIcon == Never {
    public init(item: URL, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        self.label = label()
    }
}
extension ShareLink {
    public init<T: Transferable>(
        item: T, subject: Text? = nil, message: Text? = nil,
        preview: SharePreview<PreviewImage, PreviewIcon>, @ViewBuilder label: () -> Label
    ) where Data == CollectionOfOne<T> {
        self.label = label()
    }
}

extension View {
    public func accentColor(_ color: Color?) -> some View { self }
    public func buttonRepeatBehavior(_ behavior: ButtonRepeatBehavior) -> some View { self }
    public func buttonSizing(_ sizing: ButtonSizing) -> some View { self }
    public func controlGroupStyle<S: ControlGroupStyle>(_ style: S) -> some View { self }
    public func horizontalRadioGroupLayout() -> some View { self }
    public func interactiveDismissDisabled(_ isDisabled: Bool = true) -> some View { self }
    public func menuActionDismissBehavior(_ behavior: MenuActionDismissBehavior) -> some View { self }
    public func menuButtonStyle<S: MenuButtonStyle>(_ style: S) -> some View { self }
    public func menuOrder(_ order: MenuOrder) -> some View { self }
    public func onHingeChange(
        isEnabled: Bool = true, _ change: @escaping (DeviceHingeContext, DeviceHingeContext) -> Void
    ) -> some View {
        self
    }
    public func sliderThumbVisibility(_ visibility: Visibility) -> some View { self }
    public func springLoadingBehavior(_ behavior: SpringLoadingBehavior) -> some View { self }
}
