import Foundation
import OoidgetCoreGraphics
import OoidgetUTType

/// A window's level above or below others.
public struct WindowLevel: Equatable, Hashable, Sendable {
    let value: Int
    public static var normal: WindowLevel { .init(value: 0) }
    public static var floating: WindowLevel { .init(value: 1) }
    public static var desktop: WindowLevel { .init(value: 2) }
    public static var automatic: WindowLevel { .init(value: 3) }
}
public enum MoveCommandDirection: Equatable, Hashable, Sendable { case up, down, left, right }

public struct ScenePadding: Equatable, Sendable {
    let value: Int
    public static var minimum: ScenePadding { .init(value: 0) }
}
extension View {
    public func scenePadding(_ edges: Edge.Set = .all) -> some View { self }
    public func scenePadding(_ padding: ScenePadding, edges: Edge.Set = .all) -> some View { self }
}
public struct WindowIdealSize: Sendable {
    let value: Int
    public static var automatic: WindowIdealSize { .init(value: 0) }
    public static var maximum: WindowIdealSize { .init(value: 1) }
    public static var fitToContent: WindowIdealSize { .init(value: 2) }
}
public struct WindowManagerRole: Sendable {
    let value: Int
    public static var automatic: WindowManagerRole { .init(value: 0) }
    public static var principal: WindowManagerRole { .init(value: 1) }
    public static var associated: WindowManagerRole { .init(value: 2) }
}
public struct NSHostingSceneBridgingOptions: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var title: NSHostingSceneBridgingOptions { .init(rawValue: 1 << 0) }
    public static var toolbars: NSHostingSceneBridgingOptions { .init(rawValue: 1 << 1) }
    public static var all: NSHostingSceneBridgingOptions { [.title, .toolbars] }
}

/// Where a new window is put.
public struct WindowPlacement: Equatable, Sendable {
    public var x: CGFloat?
    public var y: CGFloat?
    public var width: CGFloat?
    public var height: CGFloat?
    public init(x: CGFloat? = nil, y: CGFloat? = nil, width: CGFloat? = nil, height: CGFloat? = nil) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
    public init(_ position: CGPoint? = nil, size: CGSize? = nil) {
        self.init(x: position?.x, y: position?.y, width: size?.width, height: size?.height)
    }
    public init(_ position: UnitPoint, size: CGSize? = nil) {
        self.init(x: CGFloat(position.x), y: CGFloat(position.y), width: size?.width, height: size?.height)
    }
    public init(_ position: UnitPoint, width: CGFloat? = nil, height: CGFloat? = nil) {
        self.init(x: CGFloat(position.x), y: CGFloat(position.y), width: width, height: height)
    }
}
public struct WindowPlacementContext: Sendable {
    public var defaultDisplay = DisplayProxy()
    public init() {}
}
public struct WindowLayoutRoot {
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
}

/// How an immersive space fills the surroundings.
public protocol ImmersionStyle {}
public struct AutomaticImmersionStyle: ImmersionStyle { public init() {} }
public struct FullImmersionStyle: ImmersionStyle { public init() {} }
public struct ProgressiveImmersionAspectRatio: Equatable, Sendable {
    let value: Int
    public static var automatic: ProgressiveImmersionAspectRatio { .init(value: 0) }
    public static var landscape: ProgressiveImmersionAspectRatio { .init(value: 1) }
    public static var portrait: ProgressiveImmersionAspectRatio { .init(value: 2) }
}
public struct ProgressiveImmersionStyle: ImmersionStyle {
    public var minimumImmersionAmount: Double?
    public var maximumImmersionAmount: Double?
    public var initialImmersionAmount: Double?
    public var aspectRatio = ProgressiveImmersionAspectRatio.automatic
    public init() {}
    public init(immersion: ClosedRange<Double>, initialAmount: Double? = nil) {
        minimumImmersionAmount = immersion.lowerBound
        maximumImmersionAmount = immersion.upperBound
        initialImmersionAmount = initialAmount
    }
    public init(immersion: PartialRangeFrom<Double>, initialAmount: Double? = nil) {
        minimumImmersionAmount = immersion.lowerBound
        initialImmersionAmount = initialAmount
    }
    public init(immersion: PartialRangeThrough<Double>, initialAmount: Double? = nil) {
        maximumImmersionAmount = immersion.upperBound
        initialImmersionAmount = initialAmount
    }
}
extension ImmersionStyle where Self == AutomaticImmersionStyle {
    public static var automatic: AutomaticImmersionStyle { .init() }
}
extension ImmersionStyle where Self == FullImmersionStyle {
    public static var full: FullImmersionStyle { .init() }
}
extension ImmersionStyle where Self == ProgressiveImmersionStyle {
    public static var progressive: ProgressiveImmersionStyle { .init() }
    public static func progressive(aspectRatio: ProgressiveImmersionAspectRatio) -> ProgressiveImmersionStyle {
        ProgressiveImmersionStyle()
    }
    public static func progressive(
        _ range: ClosedRange<Double>, initialAmount: Double? = nil, aspectRatio: ProgressiveImmersionAspectRatio? = nil
    ) -> ProgressiveImmersionStyle {
        ProgressiveImmersionStyle(immersion: range, initialAmount: initialAmount)
    }
    public static func progressive(
        _ range: ClosedRange<Double>, initialAmount: Double? = nil
    ) -> ProgressiveImmersionStyle {
        ProgressiveImmersionStyle(immersion: range, initialAmount: initialAmount)
    }
    public static func progressive(
        _ range: PartialRangeFrom<Double>, initialAmount: Double? = nil,
        aspectRatio: ProgressiveImmersionAspectRatio? = nil
    ) -> ProgressiveImmersionStyle {
        ProgressiveImmersionStyle(immersion: range, initialAmount: initialAmount)
    }
    public static func progressive(
        _ range: PartialRangeFrom<Double>, initialAmount: Double? = nil
    ) -> ProgressiveImmersionStyle {
        ProgressiveImmersionStyle(immersion: range, initialAmount: initialAmount)
    }
    public static func progressive(
        _ range: PartialRangeThrough<Double>, initialAmount: Double? = nil,
        aspectRatio: ProgressiveImmersionAspectRatio? = nil
    ) -> ProgressiveImmersionStyle {
        ProgressiveImmersionStyle(immersion: range, initialAmount: initialAmount)
    }
    public static func progressive(
        _ range: PartialRangeThrough<Double>, initialAmount: Double? = nil
    ) -> ProgressiveImmersionStyle {
        ProgressiveImmersionStyle(immersion: range, initialAmount: initialAmount)
    }
}

/// A scene that shows a window in the menu bar.
public struct MenuBarExtra<Content: View, Label: View>: Scene {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {}
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) where Label == Text {}
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content)
    where Label == Text {}
    public init(_ title: Text, @ViewBuilder content: () -> Content) where Label == Text {}
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) where Label == Text {}
    public init(_ titleKey: LocalizedStringKey, image: String, @ViewBuilder content: () -> Content)
    where Label == OoidgetDrawnUI.Label<Text, Image> {}
    public init<S: StringProtocol>(_ title: S, image: String, @ViewBuilder content: () -> Content)
    where Label == OoidgetDrawnUI.Label<Text, Image> {}
    public init(_ titleKey: LocalizedStringKey, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content)
    where Label == Text {}
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) where Label == Text {}
    public init<S: StringProtocol>(_ title: S, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content)
    where Label == Text {}
}

/// A utility window.
public struct UtilityWindow<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init(_ titleKey: LocalizedStringKey, id: String, @ViewBuilder content: () -> Content) {}
    public init(_ title: Text, id: String, @ViewBuilder content: () -> Content) {}
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, id: String, @ViewBuilder content: () -> Content
    ) {}
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, id: String, @ViewBuilder content: () -> Content
    ) {}
}

extension WindowGroup {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(String(describing: titleKey), content: content)
    }
    public init(_ title: Text, @ViewBuilder content: () -> Content) {
        self.init(title.string, content: content)
    }
    public init(_ titleKey: LocalizedStringKey, id: String, @ViewBuilder content: () -> Content) {
        self.init(String(describing: titleKey), id: id, content: content)
    }
    public init(_ title: Text, id: String, @ViewBuilder content: () -> Content) {
        self.init(title.string, id: id, content: content)
    }
    public init(id: String, @ViewBuilder content: () -> Content) {
        self.init("", id: id, content: content)
    }
}

public struct DefaultNewDocumentButtonLabel: View {
    public init() {}
    public var body: some View { EmptyView() }
}
public struct DefaultSettingsLinkLabel: View {
    public init() {}
    public var body: some View { EmptyView() }
}
public struct DefaultWindowVisibilityToggleLabel: View {
    public init() {}
    public var body: some View { EmptyView() }
}
public struct SettingsLink<Label: View>: View {
    let label: Label
    public init() where Label == DefaultSettingsLinkLabel { label = DefaultSettingsLinkLabel() }
    public init(@ViewBuilder label: () -> Label) { self.label = label() }
    public var body: some View { label }
}
public struct WindowVisibilityToggle<Label: View>: View {
    let label: Label
    public init(windowID: String) where Label == DefaultWindowVisibilityToggleLabel {
        label = DefaultWindowVisibilityToggleLabel()
    }
    public var body: some View { label }
}
public struct NewDocumentButton<Label: View>: View {
    let label: Label
    public init(_ titleKey: LocalizedStringKey, contentType: UTType? = nil) where Label == Text {
        label = Text(titleKey)
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, contentType: UTType? = nil
    ) where Label == Text {
        label = Text(titleResource)
    }
    public init(_ title: Text? = nil, contentType: UTType? = nil) where Label == Text {
        label = title ?? Text("New Document")
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, contentType: UTType? = nil) where Label == Text {
        label = Text(title)
    }
    public init(
        _ titleKey: LocalizedStringKey, contentType: UTType,
        prepareDocumentURL: @escaping () async throws -> URL? = { nil }
    ) where Label == Text {
        label = Text(titleKey)
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, contentType: UTType,
        prepareDocumentURL: @escaping () async throws -> URL? = { nil }
    ) where Label == Text {
        label = Text(titleResource)
    }
    public init(
        _ title: Text? = nil, contentType: UTType,
        prepareDocumentURL: @escaping () async throws -> URL? = { nil }
    ) where Label == Text {
        label = title ?? Text("New Document")
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, contentType: UTType, prepareDocumentURL: @escaping () async throws -> URL? = { nil }
    ) where Label == Text {
        label = Text(title)
    }
    public var body: some View { label }
}

public struct EmptyCommands: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init() {}
    public func _menus(_ into: inout [_CommandMenu]) {}
}
public struct TextEditingCommands: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init() {}
    public func _menus(_ into: inout [_CommandMenu]) {}
}
public struct TextFormattingCommands: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init() {}
    public func _menus(_ into: inout [_CommandMenu]) {}
}
public struct ImportFromDevicesCommands: Commands {
    public typealias Body = Never
    public var body: Never { return _noBody() }
    public init() {}
    public func _menus(_ into: inout [_CommandMenu]) {}
}
