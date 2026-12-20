// swift-format-ignore-file: AmbiguousTrailingClosureOverload

import Foundation
import OoidgetUTType

/// Things hidden in a redacted view: placeholders, or what privacy hides.
public struct RedactionReasons: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var placeholder: RedactionReasons { RedactionReasons(rawValue: 1 << 0) }
    public static var privacy: RedactionReasons { RedactionReasons(rawValue: 1 << 1) }
    public static var invalidated: RedactionReasons { RedactionReasons(rawValue: 1 << 2) }
}

/// How writing tools may act on text.
public struct WritingToolsBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: WritingToolsBehavior { .init(value: 0) }
    public static var complete: WritingToolsBehavior { .init(value: 1) }
    public static var limited: WritingToolsBehavior { .init(value: 2) }
    public static var disabled: WritingToolsBehavior { .init(value: 3) }
}

/// Where Find is, and what it can do.
public struct FindContext {
    public var isPresented: Binding<Bool>?
    public var supportsReplace = false
}

/// Where a view finds the control that places its window.
public struct TextInputFormattingControlPlacement {
    public struct Set: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static var accessoryBar: Set { .init(rawValue: 1 << 0) }
        public static var contextMenu: Set { .init(rawValue: 1 << 1) }
        public static var fontPanel: Set { .init(rawValue: 1 << 2) }
        public static var all: Set { [.accessoryBar, .contextMenu, .fontPanel] }
        public static var `default`: Set { [.accessoryBar, .contextMenu] }
    }
}

/// How prominent a background beside content is.
public struct BackgroundProminence: Equatable, Hashable, Sendable {
    let value: Int
    public static var standard: BackgroundProminence { .init(value: 0) }
    public static var increased: BackgroundProminence { .init(value: 1) }
}

/// How prominent a badge beside content is.
public struct BadgeProminence: Equatable, Hashable, Sendable {
    let value: Int
    public static var standard: BadgeProminence { .init(value: 0) }
    public static var increased: BadgeProminence { .init(value: 1) }
    public static var decreased: BadgeProminence { .init(value: 2) }
}

/// Whether a held button repeats its action.
public struct ButtonRepeatBehavior: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ButtonRepeatBehavior { .init(value: 0) }
    public static var enabled: ButtonRepeatBehavior { .init(value: 1) }
    public static var disabled: ButtonRepeatBehavior { .init(value: 2) }
}

/// How a button takes the room it is given.
public struct ButtonSizing: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ButtonSizing { .init(value: 0) }
    public static var fitted: ButtonSizing { .init(value: 1) }
    public static var flexible: ButtonSizing { .init(value: 2) }
}

/// The contrast of the colour scheme.
public enum ColorSchemeContrast: CaseIterable, Equatable, Hashable, Sendable {
    case standard, increased
}

/// Which of a window's states a control is drawn in.
public enum ControlActiveState: CaseIterable, Equatable, Hashable, Sendable {
    case key, active, inactive
}

/// How large text and controls are for accessibility.
public enum DynamicTypeSize: Int, CaseIterable, Comparable, Equatable, Hashable, Sendable {
    case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge
    case accessibility1, accessibility2, accessibility3, accessibility4, accessibility5
    public static func < (a: DynamicTypeSize, b: DynamicTypeSize) -> Bool { a.rawValue < b.rawValue }
    public var isAccessibilitySize: Bool { rawValue >= DynamicTypeSize.accessibility1.rawValue }
}

/// How strongly a header or footer stands out.
public enum Prominence: Equatable, Hashable, Sendable { case standard, increased }

/// Whether a scroll view bounces at its ends.
public struct ScrollBounceBehavior {
    let value: Int
    public static var automatic: ScrollBounceBehavior { .init(value: 0) }
    public static var always: ScrollBounceBehavior { .init(value: 1) }
    public static var basedOnSize: ScrollBounceBehavior { .init(value: 2) }
}

/// The width of a view's container.
public enum UserInterfaceSizeClass: Equatable, Hashable, Sendable { case compact, regular }

/// The weight of the system's text, as accessibility asks.
public enum LegibilityWeight: Equatable, Hashable, Sendable { case regular, bold }

/// How a material reacts to the window's active state.
public struct MaterialActiveAppearance: Equatable, Sendable {
    let value: Int
    public static var automatic: MaterialActiveAppearance { .init(value: 0) }
    public static var active: MaterialActiveAppearance { .init(value: 1) }
    public static var inactive: MaterialActiveAppearance { .init(value: 2) }
    public static var matchWindow: MaterialActiveAppearance { .init(value: 3) }
}

/// Whether menus reorder their items as the system sees fit.
public struct MenuOrder: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: MenuOrder { .init(value: 0) }
    public static var fixed: MenuOrder { .init(value: 1) }
}

/// What a double-tap or squeeze of a pencil does.
public struct PencilPreferredAction: Equatable, Hashable, Sendable {
    let value: Int
    public static var ignore: PencilPreferredAction { .init(value: 0) }
    public static var switchEraser: PencilPreferredAction { .init(value: 1) }
    public static var switchPrevious: PencilPreferredAction { .init(value: 2) }
    public static var showColorPalette: PencilPreferredAction { .init(value: 3) }
    public static var showInkAttributes: PencilPreferredAction { .init(value: 4) }
    public static var showContextualPalette: PencilPreferredAction { .init(value: 5) }
    public static var runSystemShortcut: PencilPreferredAction { .init(value: 6) }
}

/// A remote device a scene is shown on.
public struct RemoteDeviceIdentifier: Equatable, Hashable, Sendable {
    let value: String
}

/// How a scroll view dismisses the keyboard.
public struct ScrollDismissesKeyboardMode: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ScrollDismissesKeyboardMode { .init(value: 0) }
    public static var immediately: ScrollDismissesKeyboardMode { .init(value: 1) }
    public static var interactively: ScrollDismissesKeyboardMode { .init(value: 2) }
    public static var never: ScrollDismissesKeyboardMode { .init(value: 3) }
}

/// Where search suggestions show.
public struct SearchSuggestionsPlacement: Equatable, Sendable {
    let value: Int
    public struct Set: OptionSet, Sendable {
        public typealias Element = SearchSuggestionsPlacement.Set
        public typealias ArrayLiteralElement = SearchSuggestionsPlacement.Set.Element
        public var rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static var content: Set { .init(rawValue: 1 << 0) }
        public static var menu: Set { .init(rawValue: 1 << 1) }
    }
    public static var automatic: SearchSuggestionsPlacement { .init(value: 0) }
    public static var content: SearchSuggestionsPlacement { .init(value: 1) }
    public static var menu: SearchSuggestionsPlacement { .init(value: 2) }
}

/// The size of a sidebar row.
public enum SidebarRowSize: Equatable, Hashable, Sendable { case small, medium, large }

/// A text size category, from the smallest to the largest accessibility size.
public enum ContentSizeCategory: Int, CaseIterable, Comparable, Equatable, Hashable, Sendable {
    case extraSmall, small, medium, large, extraLarge, extraExtraLarge, extraExtraExtraLarge
    case accessibilityMedium, accessibilityLarge, accessibilityExtraLarge, accessibilityExtraExtraLarge
    case accessibilityExtraExtraExtraLarge
    public static func < (a: ContentSizeCategory, b: ContentSizeCategory) -> Bool { a.rawValue < b.rawValue }
    public var isAccessibilityCategory: Bool { rawValue >= ContentSizeCategory.accessibilityMedium.rawValue }
}

/// How a symbol is coloured.
public struct SymbolColorRenderingMode: Equatable, Sendable {
    let value: Int
    public static var flat: SymbolColorRenderingMode { .init(value: 0) }
    public static var gradient: SymbolColorRenderingMode { .init(value: 1) }
}

/// What drives a variable-value symbol.
public struct SymbolVariableValueMode: Equatable, Sendable {
    let value: Int
    public static var color: SymbolVariableValueMode { .init(value: 0) }
    public static var draw: SymbolVariableValueMode { .init(value: 1) }
}

/// Variants a symbol may take.
public struct SymbolVariants: Equatable, Hashable, Sendable {
    let rawValue: Int
    public static var none: SymbolVariants { .init(rawValue: 0) }
    public static var fill: SymbolVariants { .init(rawValue: 1 << 0) }
    public static var circle: SymbolVariants { .init(rawValue: 1 << 1) }
    public static var square: SymbolVariants { .init(rawValue: 1 << 2) }
    public static var rectangle: SymbolVariants { .init(rawValue: 1 << 3) }
    public static var slash: SymbolVariants { .init(rawValue: 1 << 4) }
    public func contains(_ variant: SymbolVariants) -> Bool { (rawValue & variant.rawValue) == variant.rawValue }
}

/// Where a tab bar sits.
public struct TabBarPlacement: Equatable, Hashable, Sendable {
    let value: Int
    public static var topBar: TabBarPlacement { .init(value: 0) }
    public static var bottomBar: TabBarPlacement { .init(value: 1) }
    public static var sidebar: TabBarPlacement { .init(value: 2) }
    public static var pageIndicator: TabBarPlacement { .init(value: 3) }
    public static var ornament: TabBarPlacement { .init(value: 4) }
}

/// How a tab view's bottom accessory shows.
public enum TabViewBottomAccessoryPlacement: Equatable, Hashable, Sendable { case inline, expanded }

/// Which way a text selection grows.
public enum TextSelectionAffinity: Equatable, Hashable, Sendable { case automatic, upstream, downstream }

/// How a toolbar labels its items.
public struct ToolbarLabelStyle: Equatable, Sendable {
    let value: Int
    public static var automatic: ToolbarLabelStyle { .init(value: 0) }
    public static var titleOnly: ToolbarLabelStyle { .init(value: 1) }
    public static var iconOnly: ToolbarLabelStyle { .init(value: 2) }
    public static var titleAndIcon: ToolbarLabelStyle { .init(value: 3) }
}

/// Where a toolbar's title is aligned.
public struct ToolbarTitleAlignment: Equatable, Hashable, Sendable {
    let value: Int
    public static var automatic: ToolbarTitleAlignment { .init(value: 0) }
    public static var leading: ToolbarTitleAlignment { .init(value: 1) }
    public static var center: ToolbarTitleAlignment { .init(value: 2) }
}

/// What a world-tracking session is limited in.
public struct WorldTrackingLimitation: Equatable, Hashable, Sendable {
    let rawValue: Int
    public static var translation: WorldTrackingLimitation { .init(rawValue: 1 << 0) }
    public static var orientation: WorldTrackingLimitation { .init(rawValue: 1 << 1) }
}

extension Image {
    /// The range of brightness an image may show.
    public struct DynamicRange: Equatable, Hashable, Sendable {
        let value: Int
        public static var standard: DynamicRange { .init(value: 0) }
        public static var constrainedHigh: DynamicRange { .init(value: 1) }
        public static var high: DynamicRange { .init(value: 2) }
    }
    /// The scale an image is drawn at.
    public enum Scale: Equatable, Hashable, Sendable { case small, medium, large }
    public func allowedDynamicRange(_ range: Image.DynamicRange?) -> Image { self }
}

extension AttributedString {
    /// How lines of attributed text are spaced.
    public struct LineHeight: Equatable, Hashable, Sendable {
        public init() {}
    }
}

/// Opens a new document.
public struct NewDocumentAction {
    public func callAsFunction(contentType: UTType) {}
    public func callAsFunction<T: FileDocument>(_ create: () -> T) {}
    public func callAsFunction<T: ReadableDocument>(_ create: () -> T) {}
    public func callAsFunction<T: ReferenceFileDocument>(_ create: () -> T) {}
}

/// Opens the document at a URL.
public struct OpenDocumentAction {
    public func callAsFunction(at url: URL) throws {}
}

/// Closes an immersive space.
public struct DismissImmersiveSpaceAction {
    public func callAsFunction() {}
}

/// Opens an immersive space.
public struct OpenImmersiveSpaceAction {
    public enum Result: Equatable, Hashable, Sendable { case opened, userCancelled, error }
    public func callAsFunction(id: String) -> Result { .opened }
    public func callAsFunction<T: Decodable & Encodable & Hashable>(id: String, value: T) -> Result { .opened }
    public func callAsFunction<T: Decodable & Encodable & Hashable>(value: T) -> Result { .opened }
}

/// Dismisses search.
public struct DismissSearchAction {
    public func callAsFunction() {}
}

/// Refreshes a refreshable view.
public struct RefreshAction {
    public func callAsFunction() {}
}

/// Renames a document.
public struct RenameAction {
    public func callAsFunction() {}
}

/// Resets focus to a namespace.
public struct ResetFocusAction {
    public func callAsFunction(in namespace: Namespace.ID) {}
}

/// Whether a presentation is shown, and how to dismiss it.
public struct PresentationMode {
    public private(set) var isPresented = false
    public mutating func dismiss() { isPresented = false }
}

/// A document's file and whether it may be edited.
public struct DocumentConfiguration {
    public var fileURL: URL? { nil }
    public var isEditable: Bool { true }
}

extension ContentSizeCategory {
    public static func <= (a: ContentSizeCategory, b: ContentSizeCategory) -> Bool { a.rawValue <= b.rawValue }
    public static func >= (a: ContentSizeCategory, b: ContentSizeCategory) -> Bool { a.rawValue >= b.rawValue }
    public static func > (a: ContentSizeCategory, b: ContentSizeCategory) -> Bool { a.rawValue > b.rawValue }
}
