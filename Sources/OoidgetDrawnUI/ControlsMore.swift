import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

public struct AccessoryBarActionButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .bordered }
}
public struct AccessoryBarButtonStyle: PrimitiveButtonStyle {
    public init() {}
    public var _kind: ButtonKind { .bordered }
}
extension PrimitiveButtonStyle where Self == AccessoryBarActionButtonStyle {
    public static var accessoryBarAction: AccessoryBarActionButtonStyle { .init() }
}
extension PrimitiveButtonStyle where Self == AccessoryBarButtonStyle {
    public static var accessoryBar: AccessoryBarButtonStyle { .init() }
}

public struct DefaultToggleStyle: ToggleStyle {
    public init() {}
    public var _kind: ToggleKind { .automatic }
}
extension ToggleStyle where Self == DefaultToggleStyle {
    public static var automatic: DefaultToggleStyle { .init() }
}

public struct MenuActionDismissBehavior: Equatable, Sendable {
    let value: Int
    public static var automatic: MenuActionDismissBehavior { .init(value: 0) }
    public static var enabled: MenuActionDismissBehavior { .init(value: 1) }
}

public protocol MenuButtonStyle {}
public struct DefaultMenuButtonStyle: MenuButtonStyle { public init() {} }
public struct BorderlessButtonMenuButtonStyle: MenuButtonStyle { public init() {} }
public struct BorderlessPullDownMenuButtonStyle: MenuButtonStyle { public init() {} }
public struct PullDownMenuButtonStyle: MenuButtonStyle { public init() {} }

public struct BorderedButtonMenuStyle: MenuStyle {
    public init() {}
    public var _kind: MenuStyleKind { .button }
}
extension MenuStyle where Self == BorderedButtonMenuStyle {
    public static var borderedButton: BorderedButtonMenuStyle { .init() }
}

public struct LabeledControlGroupContent<Content: View, Label: View>: View {
    let content: Content
    let label: Label
    public init(content: Content, label: Label) {
        self.content = content
        self.label = label
    }
    public var body: some View { content }
}
public struct ControlGroup<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public init(_ configuration: ControlGroupStyleConfiguration)
    where Content == ControlGroupStyleConfiguration.Content {
        content = configuration.content
    }
    public var body: some View { content }
}
public struct AutomaticControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct CompactMenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct MenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct PaletteControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension ControlGroupStyle where Self == AutomaticControlGroupStyle {
    public static var automatic: AutomaticControlGroupStyle { .init() }
}
extension ControlGroupStyle where Self == CompactMenuControlGroupStyle {
    public static var compactMenu: CompactMenuControlGroupStyle { .init() }
}
extension ControlGroupStyle where Self == MenuControlGroupStyle {
    public static var menu: MenuControlGroupStyle { .init() }
}
extension ControlGroupStyle where Self == PaletteControlGroupStyle {
    public static var palette: PaletteControlGroupStyle { .init() }
}

public struct MenuButton<Label: View, Content: View>: View {
    let label: Label
    let content: Content
    public init(@ViewBuilder label: () -> Label, @ViewBuilder content: () -> Content) {
        self.label = label()
        self.content = content()
    }
    public var body: some View { label }
}
extension MenuButton where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(label: { Text(titleKey) }, content: content)
    }
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(label: { Text(title) }, content: content)
    }
}

public struct HelpLink: View {
    public init(action: @escaping () -> Void) {}
    public init(anchor: NSHelpManager.AnchorName) {}
    public init(anchor: NSHelpManager.AnchorName, book: NSHelpManager.BookName) {}
    public init(destination: URL) {}
    public var body: some View { EmptyView() }
}

public struct RenameButton<Label: View>: View {
    let label: Label
    public init() where Label == OoidgetDrawnUI.Label<Text, Image> {
        label = OoidgetDrawnUI.Label("Rename", systemImage: "pencil")
    }
    public var body: some View { label }
}

public struct PopUpButtonPickerStyle: PickerStyle { public init() {} }
extension PickerStyle where Self == PopUpButtonPickerStyle {
    public static var popUpButton: PopUpButtonPickerStyle { .init() }
}
extension PickerStyle where Self == TabsPickerStyle {
    public static var tabs: TabsPickerStyle { .init() }
}

public struct SwitchToggleStyleWithTint: View { public var body: some View { EmptyView() } }
