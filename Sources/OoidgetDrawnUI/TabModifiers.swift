import Foundation

// Where a tab sits, how it may be customized and shown, and the modifiers a tab or a group of tabs takes, each keeping
// the value of the tab view it is in.

/// Where a tab is placed in its tab view.
public struct TabPlacement: Hashable, Sendable {
    let value: Int
    public static let automatic = TabPlacement(value: 0)
    public static let pinned = TabPlacement(value: 1)
    public static let sidebarOnly = TabPlacement(value: 2)
}

/// A placement a tab bar may take on a device it adapts to.
public struct AdaptableTabBarPlacement: Hashable, Sendable {
    let value: Int
    public static let automatic = AdaptableTabBarPlacement(value: 0)
    public static let tabBar = AdaptableTabBarPlacement(value: 1)
    public static let sidebar = AdaptableTabBarPlacement(value: 2)
}

/// What a person may do to a tab: nothing, or reorder it.
public struct TabCustomizationBehavior: Hashable, Sendable {
    let value: Int
    public static let automatic = TabCustomizationBehavior(value: 0)
    public static let reorderable = TabCustomizationBehavior(value: 1)
    public static let disabled = TabCustomizationBehavior(value: 2)
}

/// Whether a tab section begins open or closed, where sections are shown.
public struct TabSectionExpansion: Hashable, Sendable {
    let value: Int
    public static let automatic = TabSectionExpansion(value: 0)
    public static let expanded = TabSectionExpansion(value: 1)
    public static let collapsed = TabSectionExpansion(value: 2)
}

/// What a long press on a view that can be dragged does.
public struct SpringLoadingBehavior: Hashable, Sendable {
    let value: Int
    public static let automatic = SpringLoadingBehavior(value: 0)
    public static let enabled = SpringLoadingBehavior(value: 1)
    public static let disabled = SpringLoadingBehavior(value: 2)
}

extension View {
    public func defaultTabBarPlacement(_ defaultPlacement: AdaptableTabBarPlacement) -> some View { self }
}

extension TabContent {
    /// Any tab content, as a modifier keeps it while it stands for the same tab.
    private func erase<V: View>(_ view: V) -> AnyTabContent<TabValue> { AnyTabContent(erasing: AnyView(view)) }

    public func badge(_ count: Int) -> some TabContent<TabValue> { erase(AnyView(self).badge(count)) }
    public func badge(_ label: Text?) -> some TabContent<TabValue> { erase(AnyView(self).badge(label)) }
    @_disfavoredOverload public func badge(_ resource: LocalizedStringResource) -> some TabContent<TabValue> {
        erase(AnyView(self).badge(Text(resource)))
    }
    public func badge(_ label: LocalizedStringKey) -> some TabContent<TabValue> {
        erase(AnyView(self).badge(Text(label)))
    }
    public func badge<S: StringProtocol>(_ label: S) -> some TabContent<TabValue> {
        erase(AnyView(self).badge(Text(label)))
    }

    public func accessibilityLabel(_ label: Text, isEnabled: Bool = true) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityLabel(label.string)) }
        return erase(self)
    }
    public func accessibilityLabel(_ label: LocalizedStringKey, isEnabled: Bool = true) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityLabel(label.key)) }
        return erase(self)
    }
    @_disfavoredOverload public func accessibilityLabel(
        _ label: LocalizedStringResource, isEnabled: Bool = true
    ) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityLabel(label.key)) }
        return erase(self)
    }
    public func accessibilityLabel<S: StringProtocol>(_ label: S, isEnabled: Bool = true) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityLabel(label)) }
        return erase(self)
    }
    public func accessibilityHint(_ hint: Text, isEnabled: Bool = true) -> some TabContent<TabValue> { erase(self) }
    public func accessibilityHint(_ hint: LocalizedStringKey, isEnabled: Bool = true) -> some TabContent<TabValue> {
        erase(self)
    }
    @_disfavoredOverload public func accessibilityHint(
        _ hint: LocalizedStringResource, isEnabled: Bool = true
    ) -> some TabContent<TabValue> {
        erase(self)
    }
    public func accessibilityHint<S: StringProtocol>(_ hint: S, isEnabled: Bool = true) -> some TabContent<TabValue> {
        erase(self)
    }
    public func accessibilityValue(_ value: Text, isEnabled: Bool = true) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityValue(value.string)) }
        return erase(self)
    }
    public func accessibilityValue(_ value: LocalizedStringKey, isEnabled: Bool = true) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityValue(value.key)) }
        return erase(self)
    }
    @_disfavoredOverload public func accessibilityValue(
        _ value: LocalizedStringResource, isEnabled: Bool = true
    ) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityValue(value.key)) }
        return erase(self)
    }
    public func accessibilityValue<S: StringProtocol>(_ value: S, isEnabled: Bool = true) -> some TabContent<TabValue> {
        if isEnabled { return erase(AnyView(self).accessibilityValue(value)) }
        return erase(self)
    }
    public func accessibilityIdentifier(_ identifier: String, isEnabled: Bool = true) -> some TabContent<TabValue> {
        erase(self)
    }
    public func accessibilityInputLabels(_ labels: [Text], isEnabled: Bool = true) -> some TabContent<TabValue> {
        erase(self)
    }
    public func accessibilityInputLabels(_ labels: [LocalizedStringKey], isEnabled: Bool = true)
        -> some TabContent<TabValue>
    {
        erase(self)
    }
    public func accessibilityInputLabels<S: StringProtocol>(_ labels: [S], isEnabled: Bool = true)
        -> some TabContent<TabValue>
    {
        erase(self)
    }

    public func hidden(_ isHidden: Bool = true) -> some TabContent<TabValue> {
        erase(AnyView(self).opacity(isHidden ? 0 : 1))
    }
    public func disabled(_ isDisabled: Bool = true) -> some TabContent<TabValue> {
        erase(AnyView(self).disabled(isDisabled))
    }
    public func help(_ text: Text) -> some TabContent<TabValue> { erase(AnyView(self).help(text.string)) }
    public func help(_ text: LocalizedStringKey) -> some TabContent<TabValue> { erase(AnyView(self).help(text.key)) }
    @_disfavoredOverload public func help(_ textResource: LocalizedStringResource) -> some TabContent<TabValue> {
        erase(AnyView(self).help(textResource.key))
    }
    public func help<S: StringProtocol>(_ text: S) -> some TabContent<TabValue> { erase(AnyView(self).help(text)) }
    public func popover<T: View>(
        isPresented: Binding<Bool>, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds), arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping () -> T
    ) -> some TabContent<TabValue> {
        erase(
            AnyView(self).popover(
                isPresented: isPresented, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge, content: content))
    }
    public func popover<T: Identifiable, U: View>(
        item: Binding<T?>, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds), arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping (T) -> U
    ) -> some TabContent<TabValue> {
        erase(
            AnyView(self).popover(
                item: item, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge, content: content))
    }

    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> some TabContent<TabValue> {
        erase(AnyView(self).contextMenu(menuItems: menuItems))
    }
    public func customizationBehavior(_ behavior: TabCustomizationBehavior, for placements: AdaptableTabBarPlacement...)
        -> some TabContent<TabValue>
    {
        erase(self)
    }
    public func customizationID(_ id: String) -> some TabContent<TabValue> { erase(self) }
    public func defaultSectionExpansion(_ expansion: TabSectionExpansion) -> some TabContent<TabValue> { erase(self) }
    public func defaultVisibility(_ visibility: Visibility, for placements: AdaptableTabBarPlacement...)
        -> some TabContent<TabValue>
    {
        erase(self)
    }
    public func sectionActions<S: View>(@ViewBuilder content: () -> S) -> some TabContent<TabValue> { erase(self) }
    public func springLoadingBehavior(_ behavior: SpringLoadingBehavior) -> some TabContent<TabValue> { erase(self) }
    public func swipeActions<S: View>(
        edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> S
    ) -> some TabContent<TabValue> {
        erase(self)
    }
    public func tabPlacement(_ placement: TabPlacement) -> some TabContent<TabValue> { erase(self) }
}
