import Foundation

public struct PresentationBackgroundInteraction: Sendable {
    let value: Int
    public static var automatic: PresentationBackgroundInteraction { .init(value: 0) }
    public static var disabled: PresentationBackgroundInteraction { .init(value: 1) }
    public static var enabled: PresentationBackgroundInteraction { .init(value: 2) }
    public static func enabled(upThrough detent: PresentationDetent) -> PresentationBackgroundInteraction {
        .init(value: 3)
    }
}

public struct ToolbarCommands: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init() {}
    public func _menus(_ into: inout [_CommandMenu]) {}
}
public struct SidebarCommands: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init() {}
    public func _menus(_ into: inout [_CommandMenu]) {}
}
public struct InspectorCommands: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init() {}
    public func _menus(_ into: inout [_CommandMenu]) {}
}

public struct SearchUnavailableContent: View {
    public struct Actions: View {
        public init() {}
        public var body: some View { EmptyView() }
    }
    public struct Description: View {
        public init() {}
        public var body: some View { EmptyView() }
    }
    public struct Label: View {
        public init() {}
        public var body: some View { EmptyView() }
    }
    public init() {}
    public var body: some View { EmptyView() }
}

public struct AutomaticNavigationSplitViewStyle: NavigationSplitViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct BalancedNavigationSplitViewStyle: NavigationSplitViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct ProminentDetailNavigationSplitViewStyle: NavigationSplitViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension NavigationSplitViewStyle where Self == AutomaticNavigationSplitViewStyle {
    public static var automatic: AutomaticNavigationSplitViewStyle { .init() }
}
extension NavigationSplitViewStyle where Self == BalancedNavigationSplitViewStyle {
    public static var balanced: BalancedNavigationSplitViewStyle { .init() }
}
extension NavigationSplitViewStyle where Self == ProminentDetailNavigationSplitViewStyle {
    public static var prominentDetail: ProminentDetailNavigationSplitViewStyle { .init() }
}

public struct NavigationControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension ControlGroupStyle where Self == NavigationControlGroupStyle {
    public static var navigation: NavigationControlGroupStyle { .init() }
}

public struct TabsPickerStyle: PickerStyle {
    public init() {}
}

public struct LabeledToolbarItemGroupContent<Label: View, Content: View>: View {
    public var body: some View { EmptyView() }
}

extension NavigationPath {
    public struct CodableRepresentation: Codable, Equatable {
        let values: [AnyHashable]
        init(values: [AnyHashable]) { self.values = values }
        public init(from decoder: Decoder) throws {
            values = []
        }
        public func encode(to encoder: Encoder) throws {}
        public static func == (a: CodableRepresentation, b: CodableRepresentation) -> Bool {
            a.values == b.values
        }
    }
    public var codable: CodableRepresentation? { CodableRepresentation(values: values) }
}

extension NavigationSplitViewVisibility: Encodable {
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(name)
    }
}

extension ToolbarPlacement {
    public init<T: Hashable>(id: T) { self = .automatic }
    public static func accessoryBar<T: Hashable>(id: T) -> ToolbarPlacement { .automatic }
}
extension ToolbarCustomizationBehavior {
    public static var `default`: ToolbarCustomizationBehavior { .automatic }
    public static var reorderable: ToolbarCustomizationBehavior { .init(value: 2) }
}
public final class NSHostingSceneRepresentation<SceneType: Scene> {
    public var environment = EnvironmentValues()
    public init(rootScene: @escaping () -> SceneType) {}
}
