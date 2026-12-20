public import Foundation
import OoidgetAppKit

/// The host's virtual keys that the adapter acts on.
enum VirtualKey {
    static let (pageUp, pageDown) = (33, 34)
    static let backspace = 8, tab = 9, enter = 13, escape = 27, space = 32
    static let end = 35, home = 36, left = 37, up = 38, right = 39, down = 40, delete = 46
    static let a = 65, c = 67, v = 86, x = 88
}

public struct TextFieldStyleKind: Sendable { let rounded, plain: Bool }
public protocol TextFieldStyle { var _kind: TextFieldStyleKind { get } }
public struct PlainTextFieldStyle: TextFieldStyle {
    public init() {}
    public var _kind: TextFieldStyleKind { .init(rounded: false, plain: true) }
}
public struct RoundedBorderTextFieldStyle: TextFieldStyle {
    public init() {}
    public var _kind: TextFieldStyleKind { .init(rounded: true, plain: false) }
}
public struct BorderedTextFieldStyle: TextFieldStyle {
    public init() {}
    public var _kind: TextFieldStyleKind { .init(rounded: true, plain: false) }
}
public struct DefaultTextFieldStyle: TextFieldStyle {
    public init() {}
    public var _kind: TextFieldStyleKind { .init(rounded: false, plain: false) }
}
public struct SquareBorderTextFieldStyle: TextFieldStyle {
    public init() {}
    public var _kind: TextFieldStyleKind { .init(rounded: false, plain: true) }
}
extension TextFieldStyle where Self == PlainTextFieldStyle {
    public static var plain: PlainTextFieldStyle { .init() }
}
extension TextFieldStyle where Self == RoundedBorderTextFieldStyle {
    public static var roundedBorder: RoundedBorderTextFieldStyle { .init() }
}
extension TextFieldStyle where Self == BorderedTextFieldStyle {
    public static var bordered: BorderedTextFieldStyle { .init() }
}
extension TextFieldStyle where Self == DefaultTextFieldStyle {
    public static var automatic: DefaultTextFieldStyle { .init() }
}
extension TextFieldStyle where Self == SquareBorderTextFieldStyle {
    public static var squareBorder: SquareBorderTextFieldStyle { .init() }
}

/// Where a text is chosen, in characters of what the field holds.
public struct TextSelection: Equatable, Hashable, Sendable {
    public enum Indices: Equatable, Hashable, Sendable {
        case selection(Range<String.Index>)
        case multiSelection(RangeSet<String.Index>)
        public static func == (a: Indices, b: Indices) -> Bool {
            switch (a, b) {
            case (.selection(let x), .selection(let y)): return x == y
            case (.multiSelection(let x), .multiSelection(let y)): return x == y
            default: return false
            }
        }
        public func hash(into hasher: inout Hasher) {
            switch self {
            case .selection(let range):
                hasher.combine(0)
                hasher.combine(range.lowerBound)
                hasher.combine(range.upperBound)
            case .multiSelection(let ranges):
                hasher.combine(1)
                hasher.combine(ranges)
            }
        }
        public var hashValue: Int {
            var hasher = Hasher()
            hash(into: &hasher)
            return hasher.finalize()
        }
    }
    public var indices: Indices
    public var affinity: TextSelectionAffinity {
        if case .selection(let range) = indices, range.isEmpty { return .downstream }
        return .automatic
    }
    public init(range: Range<String.Index>) { self.indices = .selection(range) }
    public init(ranges: RangeSet<String.Index>) { self.indices = .multiSelection(ranges) }
    public init(insertionPoint: String.Index) { self.indices = .selection(insertionPoint..<insertionPoint) }
    public var isInsertion: Bool {
        if case .selection(let range) = indices { return range.isEmpty }
        return false
    }
    public static func == (a: TextSelection, b: TextSelection) -> Bool { a.indices == b.indices }
    public func hash(into hasher: inout Hasher) { hasher.combine(indices) }
    public var hashValue: Int {
        var hasher = Hasher()
        hash(into: &hasher)
        return hasher.finalize()
    }
}

public struct TextField<Label: View>: Primitive {
    let title: String
    let text: Binding<String>
    let prompt: Text?
    let labelBuilder: (() -> Label)?
    let onEditingChanged: (@MainActor (Bool) -> Void)?
    let onCommit: (@MainActor () -> Void)?

    init(
        title: String, text: Binding<String>, prompt: Text?, labelBuilder: (() -> Label)? = nil,
        onEditingChanged: (@MainActor (Bool) -> Void)? = nil, onCommit: (@MainActor () -> Void)? = nil
    ) {
        self.title = title
        self.text = text
        self.prompt = prompt
        self.labelBuilder = labelBuilder
        self.onEditingChanged = onEditingChanged
        self.onCommit = onCommit
    }

    private static func formatted<F: ParseableFormatStyle>(_ value: Binding<F.FormatInput>, _ format: F)
        -> Binding<String> where F.FormatOutput == String
    {
        Binding(
            get: { format.format(value.wrappedValue) },
            set: { new in
                if let parsed = try? format.parseStrategy.parse(new) { value.wrappedValue = parsed }
            })
    }
    private static func formatted<F: ParseableFormatStyle>(_ value: Binding<F.FormatInput?>, _ format: F)
        -> Binding<String> where F.FormatOutput == String
    {
        Binding(
            get: { value.wrappedValue.map { format.format($0) } ?? "" },
            set: { new in
                if new.isEmpty {
                    value.wrappedValue = nil
                } else if let parsed = try? format.parseStrategy.parse(new) {
                    value.wrappedValue = parsed
                }
            })
    }
    private static func formatted<V>(_ value: Binding<V>, _ formatter: Formatter) -> Binding<String> {
        Binding(
            get: { formatter.string(for: value.wrappedValue) ?? "" },
            set: { new in
                if let parsed = Self.parse(new, with: formatter) as? V { value.wrappedValue = parsed }
            })
    }

    private static func parse(_ text: String, with formatter: Formatter) -> Any? {
        if let date = formatter as? DateFormatter { return date.date(from: text) }
        if let number = formatter as? NumberFormatter { return number.number(from: text) }
        return text
    }

    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text?)
    where Label == Text {
        self.init(title: String(title), text: text, prompt: prompt)
    }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: prompt)
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, text: Binding<String>, prompt: Text?)
    where Label == Text {
        self.init(title: titleResource.key, text: text, prompt: prompt)
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>) where Label == Text {
        self.init(title: String(title), text: text, prompt: nil)
    }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: nil)
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, text: Binding<String>)
    where Label == Text {
        self.init(title: titleResource.key, text: text, prompt: nil)
    }
    /// A field that may take several lines (`axis: .vertical`): drawn as one line here, which scrolls along.
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text?, axis: Axis)
    where Label == Text {
        self.init(title: String(title), text: text, prompt: prompt)
    }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?, axis: Axis)
    where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: prompt)
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, text: Binding<String>, prompt: Text?, axis: Axis
    ) where Label == Text {
        self.init(title: titleResource.key, text: text, prompt: prompt)
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>, axis: Axis)
    where Label == Text {
        self.init(title: String(title), text: text, prompt: nil)
    }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, axis: Axis) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: nil)
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, text: Binding<String>, axis: Axis)
    where Label == Text {
        self.init(title: titleResource.key, text: text, prompt: nil)
    }
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, onCommit: @escaping @MainActor () -> Void)
    where Label == Text {
        self.init(title: String(title), text: text, prompt: nil, onCommit: onCommit)
    }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onCommit: @escaping @MainActor () -> Void)
    where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: nil, onCommit: onCommit)
    }
    public init<S: StringProtocol>(
        _ title: S, text: Binding<String>, onEditingChanged: @escaping @MainActor (Bool) -> Void
    ) where Label == Text {
        self.init(title: String(title), text: text, prompt: nil, onEditingChanged: onEditingChanged)
    }
    public init(
        _ titleKey: LocalizedStringKey, text: Binding<String>, onEditingChanged: @escaping @MainActor (Bool) -> Void
    ) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: nil, onEditingChanged: onEditingChanged)
    }
    public init<S: StringProtocol>(
        _ title: S, text: Binding<String>, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        onCommit: @escaping @MainActor () -> Void
    ) where Label == Text {
        self.init(
            title: String(title), text: text, prompt: nil, onEditingChanged: onEditingChanged, onCommit: onCommit)
    }
    public init(
        _ titleKey: LocalizedStringKey, text: Binding<String>, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        onCommit: @escaping @MainActor () -> Void
    ) where Label == Text {
        self.init(
            title: titleKey.key, text: text, prompt: nil, onEditingChanged: onEditingChanged, onCommit: onCommit)
    }
    public init(text: Binding<String>, prompt: Text? = nil, @ViewBuilder label: @escaping () -> Label) {
        self.init(title: "", text: text, prompt: prompt, labelBuilder: label)
    }
    public init(text: Binding<String>, prompt: Text? = nil, axis: Axis, @ViewBuilder label: @escaping () -> Label) {
        self.init(title: "", text: text, prompt: prompt, labelBuilder: label)
    }
    public init(
        text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil, axis: Axis? = nil,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.init(title: "", text: text, prompt: prompt, labelBuilder: label)
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil, axis: Axis? = nil
    ) where Label == Text {
        self.init(title: String(title), text: text, prompt: prompt)
    }
    public init(
        _ titleKey: LocalizedStringKey, text: Binding<String>, selection: Binding<TextSelection?>,
        prompt: Text? = nil, axis: Axis? = nil
    ) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: prompt)
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, text: Binding<String>, selection: Binding<TextSelection?>,
        prompt: Text? = nil, axis: Axis? = nil
    ) where Label == Text {
        self.init(title: titleResource.key, text: text, prompt: prompt)
    }

    // A field of a value of a format: what it shows is the value as the format writes it, and typing reads it back.
    @_disfavoredOverload public init<S: StringProtocol, F: ParseableFormatStyle>(
        _ title: S, value: Binding<F.FormatInput>, format: F, prompt: Text? = nil
    ) where Label == Text, F.FormatOutput == String {
        self.init(title: String(title), text: Self.formatted(value, format), prompt: prompt)
    }
    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey, value: Binding<F.FormatInput>, format: F, prompt: Text? = nil
    ) where Label == Text, F.FormatOutput == String {
        self.init(title: titleKey.key, text: Self.formatted(value, format), prompt: prompt)
    }
    @_disfavoredOverload public init<F: ParseableFormatStyle>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput>, format: F, prompt: Text? = nil
    ) where Label == Text, F.FormatOutput == String {
        self.init(title: titleResource.key, text: Self.formatted(value, format), prompt: prompt)
    }
    @_disfavoredOverload public init<S: StringProtocol, F: ParseableFormatStyle>(
        _ title: S, value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil
    ) where Label == Text, F.FormatOutput == String {
        self.init(title: String(title), text: Self.formatted(value, format), prompt: prompt)
    }
    public init<F: ParseableFormatStyle>(
        _ titleKey: LocalizedStringKey, value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil
    ) where Label == Text, F.FormatOutput == String {
        self.init(title: titleKey.key, text: Self.formatted(value, format), prompt: prompt)
    }
    @_disfavoredOverload public init<F: ParseableFormatStyle>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil
    ) where Label == Text, F.FormatOutput == String {
        self.init(title: titleResource.key, text: Self.formatted(value, format), prompt: prompt)
    }
    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput>, format: F, prompt: Text? = nil, @ViewBuilder label: @escaping () -> Label
    ) where F.FormatOutput == String {
        self.init(title: "", text: Self.formatted(value, format), prompt: prompt, labelBuilder: label)
    }
    public init<F: ParseableFormatStyle>(
        value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil, @ViewBuilder label: @escaping () -> Label
    ) where F.FormatOutput == String {
        self.init(title: "", text: Self.formatted(value, format), prompt: prompt, labelBuilder: label)
    }

    // A field of a value of a formatter's.
    @_disfavoredOverload public init<S: StringProtocol, V>(_ title: S, value: Binding<V>, formatter: Formatter)
    where Label == Text {
        self.init(title: String(title), text: Self.formatted(value, formatter), prompt: nil)
    }
    public init<V>(_ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter) where Label == Text {
        self.init(title: titleKey.key, text: Self.formatted(value, formatter), prompt: nil)
    }
    @_disfavoredOverload public init<V>(
        _ titleResource: LocalizedStringResource, value: Binding<V>, formatter: Formatter
    ) where Label == Text {
        self.init(title: titleResource.key, text: Self.formatted(value, formatter), prompt: nil)
    }
    @_disfavoredOverload public init<S: StringProtocol, V>(
        _ title: S, value: Binding<V>, formatter: Formatter, prompt: Text?
    ) where Label == Text {
        self.init(title: String(title), text: Self.formatted(value, formatter), prompt: prompt)
    }
    public init<V>(_ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter, prompt: Text?)
    where Label == Text {
        self.init(title: titleKey.key, text: Self.formatted(value, formatter), prompt: prompt)
    }
    @_disfavoredOverload public init<V>(
        _ titleResource: LocalizedStringResource, value: Binding<V>, formatter: Formatter, prompt: Text?
    ) where Label == Text {
        self.init(title: titleResource.key, text: Self.formatted(value, formatter), prompt: prompt)
    }
    public init<S: StringProtocol, V>(
        _ title: S, value: Binding<V>, formatter: Formatter, onCommit: @escaping @MainActor () -> Void
    ) where Label == Text {
        self.init(title: String(title), text: Self.formatted(value, formatter), prompt: nil, onCommit: onCommit)
    }
    public init<V>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter,
        onCommit: @escaping @MainActor () -> Void
    ) where Label == Text {
        self.init(title: titleKey.key, text: Self.formatted(value, formatter), prompt: nil, onCommit: onCommit)
    }
    public init<S: StringProtocol, V>(
        _ title: S, value: Binding<V>, formatter: Formatter, onEditingChanged: @escaping @MainActor (Bool) -> Void
    ) where Label == Text {
        self.init(
            title: String(title), text: Self.formatted(value, formatter), prompt: nil,
            onEditingChanged: onEditingChanged)
    }
    public init<V>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter,
        onEditingChanged: @escaping @MainActor (Bool) -> Void
    ) where Label == Text {
        self.init(
            title: titleKey.key, text: Self.formatted(value, formatter), prompt: nil,
            onEditingChanged: onEditingChanged)
    }
    public init<S: StringProtocol, V>(
        _ title: S, value: Binding<V>, formatter: Formatter, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        onCommit: @escaping @MainActor () -> Void
    ) where Label == Text {
        self.init(
            title: String(title), text: Self.formatted(value, formatter), prompt: nil,
            onEditingChanged: onEditingChanged, onCommit: onCommit)
    }
    public init<V>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter,
        onEditingChanged: @escaping @MainActor (Bool) -> Void, onCommit: @escaping @MainActor () -> Void
    ) where Label == Text {
        self.init(
            title: titleKey.key, text: Self.formatted(value, formatter), prompt: nil,
            onEditingChanged: onEditingChanged, onCommit: onCommit)
    }
    public init<V>(
        value: Binding<V>, formatter: Formatter, prompt: Text? = nil, @ViewBuilder label: @escaping () -> Label
    ) {
        self.init(title: "", text: Self.formatted(value, formatter), prompt: prompt, labelBuilder: label)
    }

    func nodes(_ context: Context) -> [Node] {
        if let labelBuilder {
            let field = fieldNode(
                title: "", text: text, prompt: prompt?.string, secure: false, context: context,
                onEditingChanged: onEditingChanged, onCommit: onCommit)
            return titled(MovedNode(field, context.placing), labelBuilder(), context)
        }
        return fieldNodes(
            title: title, text: text, prompt: prompt?.string, secure: false, context,
            onEditingChanged: onEditingChanged, onCommit: onCommit)
    }
}

public struct SecureField<Label: View>: Primitive {
    let title: String
    let text: Binding<String>
    let prompt: Text?
    let labelBuilder: (() -> Label)?
    let onCommit: (@MainActor () -> Void)?

    init(
        title: String, text: Binding<String>, prompt: Text?, labelBuilder: (() -> Label)? = nil,
        onCommit: (@MainActor () -> Void)? = nil
    ) {
        self.title = title
        self.text = text
        self.prompt = prompt
        self.labelBuilder = labelBuilder
        self.onCommit = onCommit
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>) where Label == Text {
        self.init(title: String(title), text: text, prompt: nil)
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text?)
    where Label == Text {
        self.init(title: String(title), text: text, prompt: prompt)
    }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: nil)
    }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: prompt)
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, text: Binding<String>)
    where Label == Text {
        self.init(title: titleResource.key, text: text, prompt: nil)
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, text: Binding<String>, prompt: Text?
    ) where Label == Text {
        self.init(title: titleResource.key, text: text, prompt: prompt)
    }
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, onCommit: @escaping @MainActor () -> Void)
    where Label == Text {
        self.init(title: String(title), text: text, prompt: nil, onCommit: onCommit)
    }
    public init(
        _ titleKey: LocalizedStringKey, text: Binding<String>, onCommit: @escaping @MainActor () -> Void
    ) where Label == Text {
        self.init(title: titleKey.key, text: text, prompt: nil, onCommit: onCommit)
    }
    public init(text: Binding<String>, prompt: Text? = nil, @ViewBuilder label: @escaping () -> Label) {
        self.init(title: "", text: text, prompt: prompt, labelBuilder: label)
    }
    func nodes(_ context: Context) -> [Node] {
        if let labelBuilder {
            let field = fieldNode(
                title: "", text: text, prompt: prompt?.string, secure: true, context: context, onCommit: onCommit)
            return titled(MovedNode(field, context.placing), labelBuilder(), context)
        }
        return fieldNodes(
            title: title, text: text, prompt: prompt?.string, secure: true, context, onCommit: onCommit)
    }
}

/// A field as it is where it stands: a box with words in it; in a list's row the words alone; in a form's row its title
/// and, grouped, the words alone at the row's end (tango tasks/linux/oracle, `h5_form_*`, `h5_row_controls`).
@MainActor private func fieldNode(
    title: String, text: Binding<String>, prompt: String?, secure: Bool, context: Context,
    onEditingChanged: (@MainActor (Bool) -> Void)? = nil, onCommit: (@MainActor () -> Void)? = nil
) -> FieldNode {
    let field = FieldNode(title: title, text: text, prompt: prompt ?? "", secure: secure, context: context)
    field.submit = onCommit
    field.editing = onEditingChanged
    return field
}

@MainActor private func fieldNodes(
    title: String, text: Binding<String>, prompt: String?, secure: Bool, _ context: Context,
    onEditingChanged: (@MainActor (Bool) -> Void)? = nil, onCommit: (@MainActor () -> Void)? = nil
) -> [Node] {
    let environment = context.environment
    let isAutomatic = !environment.roundedFields && !environment.plainFields
    let inGroup = environment.place == .form
    let hasTitle = (inGroup || environment.formColumns) && !environment.labelsHidden
    let inRow = inGroup || environment.place == .list || environment.place == .sidebar
    var own = context
    own.environment.formColumns = false
    if isAutomatic, inRow { own.environment.plainFields = true }
    // (a title beside the field is not its prompt too)
    let field = fieldNode(
        title: title, text: text, prompt: prompt ?? (hasTitle ? "" : title), secure: secure, context: own,
        onEditingChanged: onEditingChanged, onCommit: onCommit)
    field.trails = hasTitle && inGroup
    let moved = MovedNode(field, context.placing)
    guard hasTitle else { return [moved] }
    let name = TextNode(spans: [Span(text: title)], environment: environment.withoutFontOfControlSize)
    if environment.formColumns { return [ColumnRowNode(label: name, control: moved)] }
    return [LabeledNode(label: name, content: moved, inForm: true)]
}

/// A single line being edited: the caret and selection are the window's (`Interaction.edits`), the text the view's.
@MainActor struct LineEditor {
    let id: String
    let text: Binding<String>
    let secure: Bool
    let submit: (@MainActor () -> Void)?
    let interaction: Interaction

    var edit: TextEdit {
        let count = text.wrappedValue.count
        var edit = interaction.edits[id] ?? TextEdit(caret: count, anchor: count)
        edit.caret = min(max(edit.caret, 0), count)
        edit.anchor = min(max(edit.anchor, 0), count)
        return edit
    }

    private func set(_ caret: Int, selecting: Bool = false) {
        var next = edit
        next.caret = min(max(caret, 0), text.wrappedValue.count)
        if !selecting { next.anchor = next.caret }
        interaction.edits[id] = next
        interaction.changed()
    }

    /// `new` in place of the selection.
    func insert(_ new: String) {
        let clean = new.filter { !$0.isNewline && !($0.asciiValue.map { $0 < 32 || $0 == 127 } ?? false) }
        guard !clean.isEmpty else { return }
        replace(edit.range, with: clean)
    }

    private func replace(_ range: Range<Int>, with new: String) {
        var characters = Array(text.wrappedValue)
        characters.replaceSubrange(range, with: new)
        let caret = range.lowerBound + new.count
        interaction.edits[id] = TextEdit(caret: caret, anchor: caret)
        text.wrappedValue = String(characters)
        interaction.changed()
    }

    private var selected: String { String(Array(text.wrappedValue)[edit.range]) }

    func key(_ key: Int, shift: Bool, ctrl: Bool) -> Bool {
        switch key {
        case VirtualKey.backspace, VirtualKey.delete: erase(forward: key == VirtualKey.delete, toEnd: ctrl)
        case VirtualKey.left, VirtualKey.right, VirtualKey.home, VirtualKey.end, VirtualKey.up, VirtualKey.down:
            move(key, selecting: shift, toEnd: ctrl)
        case VirtualKey.enter:
            guard let submit else { return false }
            submit()
        case VirtualKey.a, VirtualKey.c, VirtualKey.x, VirtualKey.v:
            guard ctrl else { return false }
            command(key)
        default:
            return false
        }
        return true
    }

    /// The selection erased, else the character beside the caret (backwards with Ctrl: all before it).
    private func erase(forward: Bool, toEnd: Bool) {
        let edit = edit
        if !edit.range.isEmpty {
            replace(edit.range, with: "")
        } else if forward, edit.caret < text.wrappedValue.count {
            replace(edit.caret..<edit.caret + 1, with: "")
        } else if !forward, edit.caret > 0 {
            replace((toEnd ? 0 : edit.caret - 1)..<edit.caret, with: "")
        }
    }

    private func move(_ key: Int, selecting: Bool, toEnd: Bool) {
        let edit = edit
        let count = text.wrappedValue.count
        // (an arrow over a selection goes to that side of it)
        let collapses = !selecting && !edit.range.isEmpty
        let target =
            switch key {
            case VirtualKey.left: toEnd ? 0 : collapses ? edit.range.lowerBound : edit.caret - 1
            case VirtualKey.right: toEnd ? count : collapses ? edit.range.upperBound : edit.caret + 1
            case VirtualKey.home, VirtualKey.up: 0
            default: count
            }
        set(target, selecting: selecting)
    }

    /// Ctrl with A, C, X or V.
    private func command(_ key: Int) {
        if key == VirtualKey.a {
            interaction.edits[id] = TextEdit(caret: text.wrappedValue.count, anchor: 0)
            interaction.changed()
        } else if key == VirtualKey.v {
            // (only what this app copied: the host cannot read another program's clipboard)
            if let pasted = NSPasteboard.general.string(forType: .string) { insert(pasted) }
        } else if !secure, !edit.range.isEmpty {
            NSPasteboard.general.setString(selected, forType: .string)
            if key == VirtualKey.x { replace(edit.range, with: "") }
        }
    }
}

final class FieldNode: Node {
    let id: String
    let title: String
    let text: Binding<String>
    let prompt: String
    let secure: Bool
    let environment: EnvironmentValues
    let editor: LineEditor
    var submit: (@MainActor () -> Void)?
    /// Told when editing starts, and when it ends at a commit.
    var editing: (@MainActor (Bool) -> Void)?
    /// Whether words shorter than the field stand at its end.
    var trails = false
    /// Set by a search field: a magnifying glass before the text.
    var searches = false

    init(title: String, text: Binding<String>, prompt: String, secure: Bool, context: Context) {
        id = context.path
        self.title = title
        self.text = text
        self.prompt = prompt
        self.secure = secure
        environment = context.environment
        editor = LineEditor(id: context.path, text: text, secure: secure, submit: nil, interaction: context.interaction)
    }

    private var font: Font { environment.said(of: environment.font ?? .body) }
    private var inset: Double { environment.plainFields ? 0 : searches ? 26 : 7 }
    private var height: Double {
        if environment.plainFields { return font.line.height }
        if searches { return 28 }
        return environment.controlSize == .mini ? 19 : environment.controlSize == .small ? 21 : 24
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(width: proposal.width.map { $0.isFinite ? $0 : .infinity } ?? 120, height: height)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        (Double(size.height) - font.line.height) / 2 + font.line.baseline
    }
    override var hasBaseline: Bool { true }

    private func shown(_ value: String) -> String { secure ? String(repeating: "•", count: value.count) : value }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let focused = canvas.interaction.focus == id
        canvas.painter.beginItem()
        drawBox(rect, focused: focused, &canvas)
        let value = shown(text.wrappedValue)
        let room = Double(rect.width) - inset - (environment.plainFields ? 0 : 7)
        let measure = canvas.measure
        let face = font
        let offset: @MainActor (Int) -> Double = { measure.offset(after: $0, in: value, font: face) }
        let edit = editor.edit
        // (the line scrolls so that the caret stays in sight)
        let scroll = focused ? max(0, offset(edit.caret) - room) : 0
        let left = Double(rect.minX) + inset
        let long = trails ? measure.width(value.isEmpty ? prompt : value, font: face) : room
        let x = left - scroll + max(0, room - long)
        canvas.clipped(CGRect(x: left - 1, y: Double(rect.minY), width: room + 2, height: Double(rect.height))) {
            drawLine(
                value, at: CGPoint(x: x, y: Double(rect.midY) - face.line.height / 2), focused: focused, offset, &$0)
        }
        canvas.painter.endItem()
        canvas.texts.append(value.isEmpty ? prompt : value)
        let characters = value.count
        takeInput(rect, &canvas) { point in
            let target = Double(point.x) - x
            return (0...characters).min { abs(offset($0) - target) < abs(offset($1) - target) } ?? 0
        }
        canvas.element(secure ? "securefield" : "textfield", title, rect, value: value, enabled: environment.isEnabled)
    }

    private func drawBox(_ rect: CGRect, focused: Bool, _ canvas: inout PaintCanvas) {
        if !environment.plainFields {
            let radius = searches ? 14.0 : 6
            canvas.fill(
                rect,
                canvas.pick(
                    searches ? (0x000000, 0.05) : (0xffffff, 1), searches ? (0xffffff, 0.08) : (0xffffff, 0.06)),
                radius: radius, continuous: true)
            canvas.border(
                rect, canvas.pick((0x000000, 0.1), (0xffffff, 0.12)), radius: radius, continuous: true, width: 0.5)
            if focused {
                canvas.border(
                    rect.insetBy(dx: -2, dy: -2), canvas.rgba(Color.accentColor.opacity(0.55)), radius: radius + 2,
                    continuous: true, width: 3)
            }
        }
        if searches {
            canvas.symbol(
                "magnifyingglass", CGRect(x: rect.minX + 8, y: rect.midY - 7, width: 14, height: 14),
                canvas.rgba(.secondary))
        }
    }

    private func drawLine(
        _ value: String, at: CGPoint, focused: Bool, _ offset: @MainActor (Int) -> Double, _ canvas: inout PaintCanvas
    ) {
        let edit = editor.edit
        let x = Double(at.x)
        let top = Double(at.y)
        if focused, !edit.range.isEmpty {
            canvas.fill(
                CGRect(
                    x: x + offset(edit.range.lowerBound), y: top,
                    width: offset(edit.range.upperBound) - offset(edit.range.lowerBound), height: font.line.height),
                canvas.rgba(Color.accentColor.opacity(0.3)))
        }
        if value.isEmpty {
            canvas.text(
                prompt, x: x, top: top, font: font, italic: font.slanted, canvas.rgba(trails ? .secondary : .tertiary))
        } else {
            canvas.text(
                value, x: x, top: top, font: font, italic: font.slanted,
                canvas.ink(environment.foreground?._color ?? .primary, tint: environment.tint))
        }
        if focused, edit.range.isEmpty {
            canvas.fill(
                CGRect(x: x + offset(edit.caret), y: top, width: 1, height: font.line.height),
                canvas.rgba(.accentColor))
        }
    }

    /// Presses and drags place the caret and select; the keys are the editor's.
    private func takeInput(_ rect: CGRect, _ canvas: inout PaintCanvas, index: @escaping @MainActor (CGPoint) -> Int) {
        let interaction = canvas.interaction
        let editing = editing
        let commit = submit
        let onSubmit: (@MainActor () -> Void)? =
            if commit != nil || editing != nil {
                {
                    editing?(false)
                    commit?()
                }
            } else {
                nil
            }
        let editor = LineEditor(
            id: id, text: text, secure: secure, submit: onSubmit, interaction: interaction)
        let id = id
        let enabled = environment.isEnabled
        canvas.region(id, rect) {
            guard enabled else { return }
            $0.down = { point in
                interaction.edits[id] = TextEdit(caret: index(point), anchor: index(point))
                editing?(true)
                interaction.changed()
            }
            $0.drag = { point in
                interaction.edits[id] = TextEdit(caret: index(point), anchor: interaction.edits[id]?.anchor ?? 0)
                interaction.changed()
            }
            $0.keys = KeyTaker(
                key: { code, shift, ctrl in editor.key(code, shift: shift, ctrl: ctrl) }, type: editor.insert)
        }
    }
}
