import Foundation

/// Where a return key sends its text.
public struct SubmitLabel: Equatable, Hashable, Sendable {
    let value: Int
    public static var `return`: SubmitLabel { .init(value: 0) }
    public static var done: SubmitLabel { .init(value: 1) }
    public static var go: SubmitLabel { .init(value: 2) }
    public static var send: SubmitLabel { .init(value: 3) }
    public static var join: SubmitLabel { .init(value: 4) }
    public static var route: SubmitLabel { .init(value: 5) }
    public static var search: SubmitLabel { .init(value: 6) }
    public static var `continue`: SubmitLabel { .init(value: 7) }
    public static var next: SubmitLabel { .init(value: 8) }
}

/// How a view mirrors itself in a right-to-left layout.
public enum LayoutDirectionBehavior: Equatable, Hashable, Sendable {
    case fixed
    case mirrors(LayoutDirection)
    public static var mirrors: LayoutDirectionBehavior { .mirrors(.rightToLeft) }
}

/// A kind of content a text input is for.
public struct NSTextContentType: Equatable, Hashable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
}

extension View {
    public func allowsTightening(_ allows: Bool) -> some View {
        environment(changing: { $0.allowsTightening = allows })
    }
    public func autocorrectionDisabled(_ disabled: Bool = true) -> some View {
        environment(changing: { $0.autocorrectionDisabled = disabled })
    }
    public func disableAutocorrection(_ disable: Bool?) -> some View {
        environment(changing: { $0.disableAutocorrection = disable })
    }
    public func fontDesign(_ design: Font.Design?) -> some View { environment(changing: { _ in }) }
    public func fontWidth(_ width: Font.Width?) -> some View { environment(changing: { _ in }) }
    public func monospaced(_ isActive: Bool = true) -> some View { environment(changing: { _ in }) }
    public func textScale(_ scale: Text.Scale, isEnabled: Bool = true) -> some View { environment(changing: { _ in }) }
    public func lineHeight(_ lineHeight: AttributedString.LineHeight?) -> some View {
        environment(changing: { $0.lineHeight = lineHeight })
    }
    public func labelsVisibility(_ visibility: Visibility) -> some View {
        environment(changing: { $0.labelsVisibility = visibility })
    }
    public func labelIconToTitleSpacing(_ spacing: CGFloat) -> some View { environment(changing: { _ in }) }
    public func labelReservedIconWidth(_ width: CGFloat) -> some View { environment(changing: { _ in }) }
    public func layoutDirectionBehavior(_ behavior: LayoutDirectionBehavior) -> some View {
        environment(changing: { _ in })
    }
    public func multilineTextAlignment(strategy: Text.AlignmentStrategy) -> some View {
        environment(changing: { _ in })
    }
    public func writingDirection(strategy: Text.WritingDirectionStrategy) -> some View {
        environment(changing: { _ in })
    }
    public func redacted(reason: RedactionReasons) -> some View {
        environment(changing: { $0.redactionReasons = reason })
    }
    public func unredacted() -> some View { environment(changing: { $0.redactionReasons = [] }) }
    public func privacySensitive(_ sensitive: Bool = true) -> some View {
        environment(changing: { if sensitive { $0.redactionReasons.insert(.privacy) } })
    }
    public func submitLabel(_ label: SubmitLabel) -> some View { environment(changing: { _ in }) }
    public func textContentType(_ type: NSTextContentType?) -> some View { environment(changing: { _ in }) }
    public func textInputBorderShape(_ shape: TextInputBorderShape) -> some View { environment(changing: { _ in }) }
    public func textInputCompletion(_ completion: String) -> some View { environment(changing: { _ in }) }
    public func textInputFormattingControlVisibility(
        _ visibility: Visibility, for placements: TextInputFormattingControlPlacement.Set
    ) -> some View {
        environment(changing: { _ in })
    }
    public func textEditorStyle<S: TextEditorStyle>(_ style: S) -> some View { environment(changing: { _ in }) }
    public func textRenderer<S: TextRenderer>(_ renderer: S) -> some View { environment(changing: { _ in }) }
    public func labeledContentStyle<S: LabeledContentStyle>(_ style: S) -> some View { environment(changing: { _ in }) }
    public func writingToolsBehavior(_ behavior: WritingToolsBehavior) -> some View { environment(changing: { _ in }) }
    public func writingToolsAffordanceVisibility(_ visibility: Visibility) -> some View {
        environment(changing: { _ in })
    }
    public func findNavigator(isPresented: Binding<Bool>) -> some View { environment(changing: { _ in }) }
    public func findDisabled(_ disabled: Bool = true) -> some View { environment(changing: { _ in }) }
    public func replaceDisabled(_ disabled: Bool = true) -> some View { environment(changing: { _ in }) }
    public func previewContext<S: PreviewContext>(_ context: S) -> some View { environment(changing: { _ in }) }
    public func typesettingLanguage(_ language: Locale.Language, isEnabled: Bool = true) -> some View {
        environment(changing: { _ in })
    }
    public func typesettingLanguage(_ language: TypesettingLanguage, isEnabled: Bool = true) -> some View {
        environment(changing: { _ in })
    }
    public func attributedTextFormattingDefinition<S: AttributedTextFormattingDefinition>(
        _ definition: S
    ) -> some View {
        environment(changing: { _ in })
    }
    public func attributedTextFormattingDefinition<S: AttributeScope>(_ scope: S.Type) -> some View {
        environment(changing: { _ in })
    }
    public func attributedTextFormattingDefinition<S: AttributeScope>(
        _ path: KeyPath<AttributeScopes, S.Type>
    ) -> some View {
        environment(changing: { _ in })
    }
    public func contextMenu<S: View>(_ menu: ContextMenu<S>?) -> some View { environment(changing: { _ in }) }
    public func contextMenu<S: View, P: View>(
        @ViewBuilder menuItems: () -> S, @ViewBuilder preview: () -> P
    ) -> some View {
        environment(changing: { _ in })
    }
    public func textInputSuggestions<S: RandomAccessCollection, C: View>(
        _ suggestions: S, @ViewBuilder content: @escaping (S.Element) -> C
    ) -> some View where S.Element: Identifiable {
        environment(changing: { _ in })
    }
    public func textInputSuggestions<S: RandomAccessCollection, I: Hashable, C: View>(
        _ suggestions: S, id: KeyPath<S.Element, I>, @ViewBuilder content: @escaping (S.Element) -> C
    ) -> some View {
        environment(changing: { _ in })
    }
    public func textInputSuggestions<C: View>(@ViewBuilder _ content: @escaping () -> C) -> some View {
        environment(changing: { _ in })
    }
}
