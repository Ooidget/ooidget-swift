import Foundation

/// An alert's title, message and buttons.
public struct Alert {
    public struct Button {
        let kind: Int
        let label: Text
        let action: (() -> Void)?
        public static func `default`(_ label: Text, action: (() -> Void)? = nil) -> Button {
            Button(kind: 0, label: label, action: action)
        }
        public static func cancel(_ label: Text, action: (() -> Void)? = nil) -> Button {
            Button(kind: 1, label: label, action: action)
        }
        public static func cancel(_ action: (() -> Void)? = nil) -> Button {
            Button(kind: 1, label: Text("Cancel"), action: action)
        }
        public static func destructive(_ label: Text, action: (() -> Void)? = nil) -> Button {
            Button(kind: 2, label: label, action: action)
        }
    }
    let title: Text
    let message: Text?
    let primary: Button?
    let secondary: Button?
    public init(title: Text, message: Text? = nil, dismissButton: Button? = nil) {
        self.title = title
        self.message = message
        primary = dismissButton
        secondary = nil
    }
    public init(title: Text, message: Text? = nil, primaryButton: Button, secondaryButton: Button) {
        self.title = title
        self.message = message
        primary = primaryButton
        secondary = secondaryButton
    }
}

/// A scene that presents an alert.
public struct AlertScene<Actions: View, Message: View>: Scene {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions
    ) where Message == EmptyView {}
    public init(_ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions)
    where Message == EmptyView {}
    @_disfavoredOverload public init<T: StringProtocol>(
        _ title: T, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions
    ) where Message == EmptyView {}
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions
    ) where Message == EmptyView {}
    public init(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) {}
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) {}
    public init(
        _ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) {}
    @_disfavoredOverload public init<T: StringProtocol>(
        _ title: T, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) {}
    public init<T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {}
    @_disfavoredOverload public init<T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {}
    @_disfavoredOverload public init<S: StringProtocol, T>(
        _ title: S, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {}
    public init<T>(
        _ title: Text, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {}
    public init<T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> Actions, @ViewBuilder message: (T) -> Message
    ) {}
    @_disfavoredOverload public init<T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> Actions, @ViewBuilder message: (T) -> Message
    ) {}
    @_disfavoredOverload public init<S: StringProtocol, T>(
        _ title: S, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> Actions,
        @ViewBuilder message: (T) -> Message
    ) {}
    public init<T>(
        _ title: Text, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> Actions, @ViewBuilder message: (T) -> Message
    ) {}
    public init<T>(
        _ titleKey: LocalizedStringKey, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {}
    @_disfavoredOverload public init<T>(
        _ titleResource: LocalizedStringResource, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {}
    @_disfavoredOverload public init<S: StringProtocol, T>(
        _ title: S, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {}
    public init<T>(_ title: Text, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions)
    where Message == EmptyView {}
    public init<T>(
        _ titleKey: LocalizedStringKey, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions,
        @ViewBuilder message: (T) -> Message
    ) {}
    @_disfavoredOverload public init<T>(
        _ titleResource: LocalizedStringResource, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions,
        @ViewBuilder message: (T) -> Message
    ) {}
    @_disfavoredOverload public init<S: StringProtocol, T>(
        _ title: S, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions,
        @ViewBuilder message: (T) -> Message
    ) {}
    public init<T>(
        _ title: Text, item: Binding<T?>, @ViewBuilder actions: (T) -> Actions,
        @ViewBuilder message: (T) -> Message
    ) {}
}

extension Scene {
    public func dialogIcon(_ icon: Image?) -> some Scene { self }
    public func dialogSeverity(_ severity: DialogSeverity) -> some Scene { self }
    public func dialogSuppressionToggle(isSuppressed: Binding<Bool>) -> some Scene { self }
    public func dialogSuppressionToggle(_ titleKey: LocalizedStringKey, isSuppressed: Binding<Bool>) -> some Scene {
        self
    }
    @_disfavoredOverload public func dialogSuppressionToggle<T: StringProtocol>(
        _ title: T, isSuppressed: Binding<Bool>
    ) -> some Scene {
        self
    }
    @_disfavoredOverload public func dialogSuppressionToggle(
        _ titleResource: LocalizedStringResource, isSuppressed: Binding<Bool>
    ) -> some Scene {
        self
    }
    public func dialogSuppressionToggle(_ title: Text, isSuppressed: Binding<Bool>) -> some Scene { self }
    public func windowToolbarLabelStyle(fixed style: ToolbarLabelStyle) -> some Scene { self }
    public func windowToolbarLabelStyle(_ style: Binding<ToolbarLabelStyle>) -> some Scene { self }
    public func windowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> some Scene { self }
}

extension NavigationSplitView {
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        preferredCompactColumn: Binding<NavigationSplitViewColumn>, @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content, @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, content: content, detail: detail)
    }
    public init(
        preferredCompactColumn: Binding<NavigationSplitViewColumn>, @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content, @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, content: content, detail: detail)
    }
}
extension NavigationSplitView where Content == EmptyView {
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        preferredCompactColumn: Binding<NavigationSplitViewColumn>, @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, content: { EmptyView() }, detail: detail)
    }
    public init(
        preferredCompactColumn: Binding<NavigationSplitViewColumn>, @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, content: { EmptyView() }, detail: detail)
    }
}
