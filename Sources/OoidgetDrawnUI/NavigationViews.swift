import Foundation

extension View {
    public func badgeProminence(_ prominence: BadgeProminence) -> some View {
        environment(changing: { $0.badgeProminence = prominence })
    }
    public func dialogIcon(_ icon: Image?) -> some View { self }
    public func dialogPreventsAppTermination(_ prevents: Bool?) -> some View { self }
    public func dialogSeverity(_ severity: DialogSeverity) -> some View { self }
    public func dialogSuppressionToggle(isSuppressed: Binding<Bool>) -> some View { self }
    public func dialogSuppressionToggle(_ titleKey: LocalizedStringKey, isSuppressed: Binding<Bool>) -> some View {
        self
    }
    @_disfavoredOverload public func dialogSuppressionToggle<T: StringProtocol>(
        _ title: T, isSuppressed: Binding<Bool>
    ) -> some View {
        self
    }
    @_disfavoredOverload public func dialogSuppressionToggle(
        _ titleResource: LocalizedStringResource, isSuppressed: Binding<Bool>
    ) -> some View {
        self
    }
    public func dialogSuppressionToggle(_ title: Text, isSuppressed: Binding<Bool>) -> some View { self }
    public func dismissalConfirmationDialog<A: View>(
        _ titleKey: LocalizedStringKey, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View { self }
    public func dismissalConfirmationDialog<A: View>(
        _ title: Text, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View { self }
    public func dismissalConfirmationDialog<A: View, M: View>(
        _ titleKey: LocalizedStringKey, shouldPresent: Bool, @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View { self }
    public func dismissalConfirmationDialog<A: View, M: View>(
        _ title: Text, shouldPresent: Bool, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View { self }
    @_disfavoredOverload public func dismissalConfirmationDialog<A: View>(
        _ titleResource: LocalizedStringResource, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View { self }
    @_disfavoredOverload public func dismissalConfirmationDialog<A: View, M: View>(
        _ titleResource: LocalizedStringResource, shouldPresent: Bool, @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View { self }
    public func dismissalConfirmationDialog<T: StringProtocol, A: View>(
        _ title: T, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View { self }
    public func dismissalConfirmationDialog<T: StringProtocol, A: View, M: View>(
        _ title: T, shouldPresent: Bool, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View { self }
    public func fileDialogBrowserOptions(_ options: FileDialogBrowserOptions) -> some View { self }
    public func fileDialogConfirmationLabel(_ labelKey: LocalizedStringKey) -> some View { self }
    public func fileDialogConfirmationLabel(_ label: Text?) -> some View { self }
    @_disfavoredOverload public func fileDialogConfirmationLabel<S: StringProtocol>(_ label: S) -> some View { self }
    @_disfavoredOverload public func fileDialogConfirmationLabel(_ label: LocalizedStringResource) -> some View { self }
    public func fileDialogCustomizationID(_ id: String) -> some View { self }
    public func fileDialogDefaultDirectory(_ url: URL?) -> some View { self }
    public func fileDialogImportsUnresolvedAliases(_ imports: Bool) -> some View { self }
    public func fileDialogMessage(_ messageKey: LocalizedStringKey) -> some View { self }
    public func fileDialogMessage(_ message: Text?) -> some View { self }
    @_disfavoredOverload public func fileDialogMessage<S: StringProtocol>(_ message: S) -> some View { self }
    @_disfavoredOverload public func fileDialogMessage(_ message: LocalizedStringResource) -> some View { self }
    public func inspectorColumnWidth(_ width: CGFloat) -> some View { self }
    public func inspectorColumnWidth(min: CGFloat? = nil, ideal: CGFloat, max: CGFloat? = nil) -> some View { self }
    public func inspector<V: View>(isPresented: Binding<Bool>, @ViewBuilder content: () -> V) -> some View { self }
    public func navigationBarBackButtonHidden(_ hidden: Bool = true) -> some View { self }
    public func navigationDestination<T: Hashable, D: View>(
        item: Binding<T?>, @ViewBuilder destination: (T) -> D
    ) -> some View { self }
    public func navigationLinkIndicatorVisibility(_ visibility: Visibility) -> some View {
        environment(changing: { _ in })
    }
    public func navigationSplitViewStyle<S: NavigationSplitViewStyle>(_ style: S) -> some View { self }
    public func navigationTransition<S: NavigationTransition>(_ transition: S) -> some View { self }
    public func navigationViewStyle<S: NavigationViewStyle>(_ style: S) -> some View { self }
    public func presentationBackground<S: ShapeStyle>(_ style: S) -> some View { self }
    public func presentationBackground<V: View>(
        alignment: Alignment = .center, @ViewBuilder content: () -> V
    ) -> some View { self }
    public func presentationBackgroundInteraction(_ interaction: PresentationBackgroundInteraction) -> some View {
        self
    }
    public func presentationCompactAdaptation(_ adaptation: PresentationAdaptation) -> some View { self }
    public func presentationCompactAdaptation(
        horizontal: PresentationAdaptation, vertical: PresentationAdaptation
    ) -> some View { self }
    public func presentationContentInteraction(_ interaction: PresentationContentInteraction) -> some View { self }
    public func presentationCornerRadius(_ radius: CGFloat?) -> some View { self }
    public func presentationDragIndicator(_ visibility: Visibility) -> some View { self }
    public func presentationPlacement(_ placement: PresentationPlacement) -> some View { self }
    public func presentationPreventsAppTermination(_ prevents: Bool?) -> some View { self }
    public func presentationSizing<S: PresentationSizing>(_ sizing: S) -> some View { self }
    public func presentedWindowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> some View { self }
    public func searchCompletion(_ completion: String) -> some View { self }
    public func searchCompletion<T: Identifiable>(_ completion: T) -> some View { self }
    public func searchFocused(_ binding: FocusState<Bool>.Binding) -> some View {
        focusSynced(wants: { binding.wrappedValue }, take: { binding.wrappedValue = $0 })
    }
    public func searchFocused<T: Hashable>(_ binding: FocusState<T>.Binding, equals value: T) -> some View {
        focusSynced(
            wants: { binding.wrappedValue == value }, take: { if $0 { binding.wrappedValue = value } })
    }
    public func searchPresentationToolbarBehavior(_ behavior: SearchPresentationToolbarBehavior) -> some View { self }
    public func searchScopes<T: Hashable, S: View>(
        _ scope: Binding<T>, activation: SearchScopeActivation, @ViewBuilder _ scopes: () -> S
    ) -> some View { self }
    public func searchScopes<T: Hashable, S: View>(
        _ scope: Binding<T>, @ViewBuilder scopes: () -> S
    ) -> some View { self }
    public func searchSelection(_ selection: Binding<TextSelection?>) -> some View { self }
    public func searchSuggestions(_ visibility: Visibility, for placements: SearchSuggestionsPlacement.Set)
        -> some View
    {
        self
    }
    public func searchSuggestions<S: View>(@ViewBuilder _ suggestions: () -> S) -> some View { self }
    public func searchToolbarBehavior(_ behavior: SearchToolbarBehavior) -> some View { self }
    public func tabBarMinimizeBehavior(_ behavior: TabBarMinimizeBehavior) -> some View { self }
    public func tabViewCustomization(_ customization: Binding<TabViewCustomization>?) -> some View { self }
    public func tabViewSearchActivation(_ activation: TabSearchActivation) -> some View { self }
    public func tabViewSidebarBottomBar<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func tabViewSidebarFooter<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func tabViewSidebarHeader<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func tabViewStyle<S: TabViewStyle>(_ style: S) -> some View { self }
    public func toolbarBackground<S: ShapeStyle>(_ style: S, for placements: ToolbarPlacement...) -> some View { self }
    public func toolbarBackground(_ visibility: Visibility, for placements: ToolbarPlacement...) -> some View { self }
    public func toolbarColorScheme(_ colorScheme: ColorScheme?, for placements: ToolbarPlacement...) -> some View {
        self
    }
    public func toolbar(_ visibility: Visibility, for placements: ToolbarPlacement...) -> some View { self }
    public func toolbar<C: CustomizableToolbarContent>(id: String, @ToolbarContentBuilder content: () -> C) -> some View
    {
        self
    }
    public func toolbarItemHidden(_ hidden: Bool = true) -> some View { self }
    public func toolbarMinimizationBehavior(
        _ behavior: ToolbarMinimizationBehavior, for placements: ToolbarPlacement...
    ) -> some View { self }
    public func toolbarMinimizationRestoration(
        _ restoration: ToolbarMinimizationRestoration, for placements: ToolbarPlacement...
    ) -> some View { self }
    public func toolbarMinimizationSafeAreaAdjustment(
        _ adjustment: ToolbarMinimizationSafeAreaAdjustment, for placements: ToolbarPlacement...
    ) -> some View { self }
    public func toolbarRole(_ role: ToolbarRole) -> some View { self }
    public func toolbarTitleDisplayMode(_ mode: ToolbarTitleDisplayMode) -> some View { self }
    public func toolbarTitleMenu<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func toolbarVerticalBehavior(_ behavior: ToolbarVerticalBehavior) -> some View { self }
    public func toolbarVerticalCompressionBehavior(_ behavior: ToolbarVerticalCompressionBehavior) -> some View { self }
    public func toolbarVisibility(_ visibility: Visibility, for placements: ToolbarPlacement...) -> some View { self }
    public func windowToolbarFullScreenVisibility(_ visibility: WindowToolbarFullScreenVisibility) -> some View { self }
}
