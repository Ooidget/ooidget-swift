import Foundation

// What the styles of a control are given, and the protocols that take them: the configuration a style is handed when the
// framework asks it to draw a control.

/// The pieces a style draws a control from: a label and content, each a view.
@MainActor public struct GroupBoxStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public struct Content: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("content").resolve(view) }
    }
    public let label: Label
    public let content: Content
}
@MainActor @preconcurrency public protocol GroupBoxStyle {
    associatedtype Body: View
    typealias Configuration = GroupBoxStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

@MainActor public struct LabeledContentStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public struct Content: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("content").resolve(view) }
    }
    public let label: Label
    public let content: Content
}
@MainActor @preconcurrency public protocol LabeledContentStyle {
    associatedtype Body: View
    typealias Configuration = LabeledContentStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

@MainActor public struct ControlGroupStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public struct Content: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("content").resolve(view) }
    }
    public let label: Label
    public let content: Content
}
@MainActor @preconcurrency public protocol ControlGroupStyle {
    associatedtype Body: View
    typealias Configuration = ControlGroupStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

@MainActor public struct DisclosureGroupStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public struct Content: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("content").resolve(view) }
    }
    @Binding public var isExpanded: Bool
    public let label: Label
    public let content: Content
}
@MainActor @preconcurrency public protocol DisclosureGroupStyle {
    associatedtype Body: View
    typealias Configuration = DisclosureGroupStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

@MainActor public struct ArrangementViewStyleConfiguration {
    public struct Primary: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("primary").resolve(view) }
    }
    public struct Secondary: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("secondary").resolve(view) }
    }
    public let primary: Primary
    public let secondary: Secondary
}
@MainActor @preconcurrency public protocol ArrangementViewStyle {
    associatedtype Body: View
    typealias Configuration = ArrangementViewStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

@MainActor public struct FormStyleConfiguration {
    public struct Content: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("content").resolve(view) }
    }
    public let content: Content
}

public struct TableStyleConfiguration {}
@MainActor @preconcurrency public protocol TableStyle {
    associatedtype Body: View
    typealias Configuration = TableStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct TextEditorStyleConfiguration {}
@MainActor @preconcurrency public protocol TextEditorStyle {
    associatedtype Body: View
    typealias Configuration = TextEditorStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct NavigationSplitViewStyleConfiguration {}
@MainActor @preconcurrency public protocol NavigationSplitViewStyle {
    associatedtype Body: View
    typealias Configuration = NavigationSplitViewStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct MenuStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public struct Content: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("content").resolve(view) }
    }
}

@MainActor public struct ToggleStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    @Binding public var isOn: Bool
    public var isMixed = false
    public let label: Label
}

@MainActor public struct PrimitiveButtonStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public let label: Label
    public let role: ButtonRole?
    let action: @MainActor () -> Void
    public func trigger() { action() }
}

// MARK: GroupBox's initializers and style

@MainActor private struct GroupBoxStyleKey { var style: (any GroupBoxStyle)? }

extension EnvironmentValues {
    /// The style a group box under this point is drawn in, if one of the app's.
    public var groupBoxStyle: (any GroupBoxStyle)?
    {
        get { custom[ObjectIdentifier(GroupBoxStyleKey.self)] as? (any GroupBoxStyle) }
        set { custom[ObjectIdentifier(GroupBoxStyleKey.self)] = newValue }
    }
}
extension View {
    public func groupBoxStyle<S: GroupBoxStyle>(_ style: S) -> some View {
        environment(changing: { $0.groupBoxStyle = style })
    }
}

extension GroupBox where Label == GroupBoxStyleConfiguration.Label, Content == GroupBoxStyleConfiguration.Content {
    /// The group box a style was given, for a style that adds to another.
    public init(_ configuration: GroupBoxStyleConfiguration) {
        self.init(label: configuration.label, content: { configuration.content })
    }
}
extension GroupBox {
    public init(label: Label, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }
}
