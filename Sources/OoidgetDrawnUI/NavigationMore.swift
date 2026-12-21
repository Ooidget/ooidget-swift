import Foundation
import OoidgetCoreGraphics

/// A column of a navigation split view.
public struct NavigationSplitViewColumn: Equatable, Hashable, Sendable {
    let value: Int
    public static var sidebar: NavigationSplitViewColumn { .init(value: 0) }
    public static var content: NavigationSplitViewColumn { .init(value: 1) }
    public static var detail: NavigationSplitViewColumn { .init(value: 2) }
}

/// What a file dialog browses.
public struct FileDialogBrowserOptions: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var displayFileExtensions: FileDialogBrowserOptions { .init(rawValue: 1 << 0) }
    public static var enumeratePackages: FileDialogBrowserOptions { .init(rawValue: 1 << 1) }
    public static var includeHiddenFiles: FileDialogBrowserOptions { .init(rawValue: 1 << 2) }
}

/// The priority of a toolbar item.
public struct ToolbarItemVisibilityPriority: Comparable, Equatable, Hashable, Sendable {
    let value: Int
    public static var low: ToolbarItemVisibilityPriority { .init(value: -1) }
    public static var automatic: ToolbarItemVisibilityPriority { .init(value: 0) }
    public static var high: ToolbarItemVisibilityPriority { .init(value: 1) }
    public init(higherThan priority: ToolbarItemVisibilityPriority) { value = priority.value + 1 }
    public init(lowerThan priority: ToolbarItemVisibilityPriority) { value = priority.value - 1 }
    init(value: Int) { self.value = value }
    public static func < (a: ToolbarItemVisibilityPriority, b: ToolbarItemVisibilityPriority) -> Bool {
        a.value < b.value
    }
}

/// Options for a customizable toolbar.
public struct ToolbarCustomizationOptions: OptionSet, Sendable {
    public var rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var alwaysAvailable: ToolbarCustomizationOptions { .init(rawValue: 1 << 0) }
}

/// How a toolbar's items are arranged by the system.
public struct ToolbarRole: Sendable {
    let value: Int
    public static var automatic: ToolbarRole { .init(value: 0) }
    public static var editor: ToolbarRole { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarTitleDisplayMode: Sendable {
    let value: Int
    public static var automatic: ToolbarTitleDisplayMode { .init(value: 0) }
    public static var inline: ToolbarTitleDisplayMode { .init(value: 1) }
    public static var inlineLarge: ToolbarTitleDisplayMode { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarVerticalBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ToolbarVerticalBehavior { .init(value: 0) }
    public static var disabled: ToolbarVerticalBehavior { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarVerticalCompressionBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ToolbarVerticalCompressionBehavior { .init(value: 0) }
    public static var disabled: ToolbarVerticalCompressionBehavior { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarMinimizationBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ToolbarMinimizationBehavior { .init(value: 0) }
    public static var onScroll: ToolbarMinimizationBehavior { .init(value: 1) }
    public static var never: ToolbarMinimizationBehavior { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarMinimizationRestoration: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ToolbarMinimizationRestoration { .init(value: 0) }
    public static var onScrollUp: ToolbarMinimizationRestoration { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarMinimizationSafeAreaAdjustment: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ToolbarMinimizationSafeAreaAdjustment { .init(value: 0) }
    public static var none: ToolbarMinimizationSafeAreaAdjustment { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarItemAxisBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ToolbarItemAxisBehavior { .init(value: 0) }
    public static var horizontal: ToolbarItemAxisBehavior { .init(value: 1) }
    public static var vertical: ToolbarItemAxisBehavior { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct TabBarMinimizeBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: TabBarMinimizeBehavior { .init(value: 0) }
    public static var onScrollDown: TabBarMinimizeBehavior { .init(value: 1) }
    public static var never: TabBarMinimizeBehavior { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct TabSearchActivation: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: TabSearchActivation { .init(value: 0) }
    public static var searchTabSelection: TabSearchActivation { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct SearchToolbarBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: SearchToolbarBehavior { .init(value: 0) }
    public static var minimize: SearchToolbarBehavior { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct SearchPresentationToolbarBehavior: Sendable {
    let value: Int
    public static var automatic: SearchPresentationToolbarBehavior { .init(value: 0) }
    public static var avoidHidingContent: SearchPresentationToolbarBehavior { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct SearchScopeActivation: Sendable {
    let value: Int
    public static var automatic: SearchScopeActivation { .init(value: 0) }
    public static var onTextEntry: SearchScopeActivation { .init(value: 1) }
    public static var onSearchPresentation: SearchScopeActivation { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct WindowToolbarFullScreenVisibility: Sendable {
    let value: Int
    public static var automatic: WindowToolbarFullScreenVisibility { .init(value: 0) }
    public static var onHover: WindowToolbarFullScreenVisibility { .init(value: 1) }
    public static var visible: WindowToolbarFullScreenVisibility { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct DialogSeverity: Equatable, Sendable {
    let value: Int
    public static var automatic: DialogSeverity { .init(value: 0) }
    public static var standard: DialogSeverity { .init(value: 1) }
    public static var critical: DialogSeverity { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct PresentationAdaptation: Sendable {
    let value: Int
    public static var automatic: PresentationAdaptation { .init(value: 0) }
    public static var none: PresentationAdaptation { .init(value: 1) }
    public static var sheet: PresentationAdaptation { .init(value: 2) }
    public static var popover: PresentationAdaptation { .init(value: 3) }
    public static var fullScreenCover: PresentationAdaptation { .init(value: 4) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct PresentationContentInteraction: Equatable, Sendable {
    let value: Int
    public static var automatic: PresentationContentInteraction { .init(value: 0) }
    public static var scrolls: PresentationContentInteraction { .init(value: 1) }
    public static var resizes: PresentationContentInteraction { .init(value: 2) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct PresentationPlacement: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: PresentationPlacement { .init(value: 0) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ContentToolbarPlacement: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ContentToolbarPlacement { .init(value: 0) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct DismissBehavior: Sendable {
    let value: Int
    public static var destructive: DismissBehavior { .init(value: 0) }
    public static var interactive: DismissBehavior { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}
public struct ToolbarCustomizationBehavior: Sendable {
    let value: Int
    public static var automatic: ToolbarCustomizationBehavior { .init(value: 0) }
    public static var disabled: ToolbarCustomizationBehavior { .init(value: 1) }
    public init() { value = 0 }
    init(value: Int) { self.value = value }
}

/// How a presentation is sized.
public protocol PresentationSizing {
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize
}
extension PresentationSizing {
    public func fitted(horizontal: Bool, vertical: Bool) -> some PresentationSizing { FittedPresentationSizing() }
    public func sticky(horizontal: Bool = true, vertical: Bool = true) -> some PresentationSizing { self }
}
public struct PresentationSizingContext: Sendable { public init() {} }
public struct PresentationSizingRoot {
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
}
public struct AutomaticPresentationSizing: PresentationSizing {
    public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        .unspecified
    }
}
public struct FittedPresentationSizing: PresentationSizing {
    public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        .unspecified
    }
}
public struct FormPresentationSizing: PresentationSizing {
    public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        .unspecified
    }
}
public struct PagePresentationSizing: PresentationSizing {
    public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        .unspecified
    }
}
extension PresentationSizing where Self == AutomaticPresentationSizing {
    public static var automatic: AutomaticPresentationSizing { .init() }
}
extension PresentationSizing where Self == FittedPresentationSizing {
    public static var fitted: FittedPresentationSizing { .init() }
}
extension PresentationSizing where Self == FormPresentationSizing {
    public static var form: FormPresentationSizing { .init() }
}
extension PresentationSizing where Self == PagePresentationSizing {
    public static var page: PagePresentationSizing { .init() }
}

@MainActor @preconcurrency public protocol TabViewStyle {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Self.Configuration) -> Body
    typealias Configuration = TabViewStyleConfiguration
}
public struct TabViewStyleConfiguration { public init() {} }
public struct DefaultTabViewStyle: TabViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct GroupedTabViewStyle: TabViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct SidebarAdaptableTabViewStyle: TabViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct TabBarOnlyTabViewStyle: TabViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension TabViewStyle where Self == DefaultTabViewStyle {
    public static var automatic: DefaultTabViewStyle { .init() }
}
extension TabViewStyle where Self == GroupedTabViewStyle {
    public static var grouped: GroupedTabViewStyle { .init() }
}
extension TabViewStyle where Self == SidebarAdaptableTabViewStyle {
    public static var sidebarAdaptable: SidebarAdaptableTabViewStyle { .init() }
}
extension TabViewStyle where Self == TabBarOnlyTabViewStyle {
    public static var tabBarOnly: TabBarOnlyTabViewStyle { .init() }
}

@MainActor @preconcurrency public protocol NavigationViewStyle {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Self.Configuration) -> Body
    typealias Configuration = NavigationViewStyleConfiguration
}
public struct NavigationViewStyleConfiguration { public init() {} }
public struct DefaultNavigationViewStyle: NavigationViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct ColumnNavigationViewStyle: NavigationViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct DoubleColumnNavigationViewStyle: NavigationViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension NavigationViewStyle where Self == DefaultNavigationViewStyle {
    public static var automatic: DefaultNavigationViewStyle { .init() }
}
extension NavigationViewStyle where Self == ColumnNavigationViewStyle {
    public static var columns: ColumnNavigationViewStyle { .init() }
}
extension NavigationViewStyle where Self == DoubleColumnNavigationViewStyle {
    public static var doubleColumn: DoubleColumnNavigationViewStyle { .init() }
}

@MainActor @preconcurrency public protocol WindowToolbarStyle {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Self.Configuration) -> Body
    typealias Configuration = WindowToolbarStyleConfiguration
}
public struct WindowToolbarStyleConfiguration { public init() {} }
public struct DefaultWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct ExpandedWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct UnifiedWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
public struct UnifiedCompactWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension WindowToolbarStyle where Self == DefaultWindowToolbarStyle {
    public static var automatic: DefaultWindowToolbarStyle { .init() }
}
extension WindowToolbarStyle where Self == ExpandedWindowToolbarStyle {
    public static var expanded: ExpandedWindowToolbarStyle { .init() }
}
extension WindowToolbarStyle where Self == UnifiedWindowToolbarStyle {
    public static var unified: UnifiedWindowToolbarStyle { .init() }
    public static func unified(showsTitle: Bool) -> UnifiedWindowToolbarStyle { .init() }
}
extension WindowToolbarStyle where Self == UnifiedCompactWindowToolbarStyle {
    public static var unifiedCompact: UnifiedCompactWindowToolbarStyle { .init() }
    public static func unifiedCompact(showsTitle: Bool) -> UnifiedCompactWindowToolbarStyle { .init() }
}

public protocol NavigationTransition {}
public struct AutomaticNavigationTransition: NavigationTransition {
    public init() {}
}
public struct AnyNavigationTransition: NavigationTransition {
    public init<T: NavigationTransition>(_ transition: T) {}
    public init() {}
}
extension NavigationTransition where Self == AutomaticNavigationTransition {
    public static var automatic: AutomaticNavigationTransition { .init() }
}

public struct NavigationView<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { content }
}

/// A tab view's user customization.
public struct TabViewCustomization: Codable, Equatable {
    public struct SectionCustomization: Equatable {
        public var order: [String]? = nil
        public var visibility: Visibility = .automatic
        public init() {}
    }
    public struct TabCustomization: Equatable {
        public var visibility: Visibility = .automatic
        public init() {}
    }
    var tabs: [String: TabCustomization] = [:]
    var sections: [String: SectionCustomization] = [:]
    var sidebarVisibility: [String: Visibility] = [:]
    public init() {}
    public subscript(tab id: String) -> TabCustomization {
        get { tabs[id] ?? TabCustomization() }
        set { tabs[id] = newValue }
    }
    public subscript(sidebarVisibility id: String) -> Visibility {
        get { sidebarVisibility[id] ?? .automatic }
        set { sidebarVisibility[id] = newValue }
    }
    public subscript(section id: String) -> SectionCustomization {
        get { sections[id] ?? SectionCustomization() }
        set { sections[id] = newValue }
    }
    public subscript(sectionID id: String) -> [String]? { sections[id]?.order }
    public mutating func resetSectionOrder(for id: String) { sections[id]?.order = nil }
    public mutating func resetSectionOrder() { for key in sections.keys { sections[key]?.order = nil } }
    public mutating func resetVisibility() {
        tabs.removeAll()
        sidebarVisibility.removeAll()
        for key in sections.keys {
            sections[key]?.visibility = .automatic
            if sections[key]?.order == nil { sections.removeValue(forKey: key) }
        }
    }
    public static func == (a: TabViewCustomization, b: TabViewCustomization) -> Bool {
        a.tabs == b.tabs && a.sections == b.sections && a.sidebarVisibility == b.sidebarVisibility
    }
    private enum CodingKeys: String, CodingKey { case tabs, sections, sidebarVisibility }
    private struct StoredSection: Codable {
        var order: [String]?
        var visibility: String
    }
    private static func stored(_ visibility: Visibility) -> String {
        switch visibility {
        case .visible: "visible"
        case .hidden: "hidden"
        case .automatic: "automatic"
        }
    }
    private static func restored(_ name: String) -> Visibility {
        switch name {
        case "visible": .visible
        case "hidden": .hidden
        default: .automatic
        }
    }
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let storedTabs = try container.decodeIfPresent([String: String].self, forKey: .tabs) ?? [:]
        tabs = storedTabs.mapValues { value in
            var tab = TabCustomization()
            tab.visibility = Self.restored(value)
            return tab
        }
        let storedSections = try container.decodeIfPresent([String: StoredSection].self, forKey: .sections) ?? [:]
        sections = storedSections.mapValues { value in
            var section = SectionCustomization()
            section.order = value.order
            section.visibility = Self.restored(value.visibility)
            return section
        }
        let storedSidebar = try container.decodeIfPresent([String: String].self, forKey: .sidebarVisibility) ?? [:]
        sidebarVisibility = storedSidebar.mapValues { Self.restored($0) }
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tabs.mapValues { Self.stored($0.visibility) }, forKey: .tabs)
        try container.encode(
            sections.mapValues { StoredSection(order: $0.order, visibility: Self.stored($0.visibility)) },
            forKey: .sections)
        try container.encode(sidebarVisibility.mapValues { Self.stored($0) }, forKey: .sidebarVisibility)
    }
}

public protocol CustomizableToolbarContent: ToolbarContent {}
extension ToolbarContent {
    public func axisBehavior(_ behavior: ToolbarItemAxisBehavior) -> some ToolbarContent { self }
    public func contentMarginsRemoved(_ removed: Bool = true) -> some ToolbarContent { self }
    public func hidden(_ hidden: Bool = true) -> some ToolbarContent { self }
    public func sharedBackgroundVisibility(_ visibility: Visibility) -> some ToolbarContent { self }
    public func visibilityPriority(_ priority: ToolbarItemVisibilityPriority) -> some ToolbarContent { self }
}
extension CustomizableToolbarContent {
    public func axisBehavior(_ behavior: ToolbarItemAxisBehavior) -> some CustomizableToolbarContent { self }
    public func contentMarginsRemoved(_ removed: Bool = true) -> some CustomizableToolbarContent { self }
    public func customizationBehavior(_ behavior: ToolbarCustomizationBehavior) -> some CustomizableToolbarContent {
        self
    }
    public func defaultCustomization() -> some CustomizableToolbarContent { self }
    public func defaultCustomization(
        _ visibility: Visibility = .automatic, options: ToolbarCustomizationOptions = []
    ) -> some CustomizableToolbarContent { self }
    public func hidden(_ hidden: Bool = true) -> some CustomizableToolbarContent { self }
    public func sharedBackgroundVisibility(_ visibility: Visibility) -> some CustomizableToolbarContent { self }
    public func visibilityPriority(_ priority: ToolbarItemVisibilityPriority) -> some CustomizableToolbarContent {
        self
    }
}
public struct ToolbarTitleMenu<Content: View>: CustomizableToolbarContent {
    public init(@ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError("ToolbarTitleMenu is drawn by the adapter") }
}
public struct DefaultToolbarItem: ToolbarContent {
    public init() {}
    public init<T: View>(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> T) {}
    public var body: Never { fatalError("DefaultToolbarItem is drawn by the adapter") }
}
