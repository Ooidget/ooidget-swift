public import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

// More of SwiftUI's initializers and modifiers that the app writes in other forms.

extension Menu where Label == Text {
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

extension Color {
    public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }
    public init(
        _ space: RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1
    ) {
        self.init(_RGBA(red, green, blue, opacity))
    }
    public init(_ space: RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) {
        self.init(_RGBA(white, white, white, opacity))
    }
}

extension _AppStorageValue where Self: RawRepresentable, RawValue: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Self? {
        RawValue._read(store, key).flatMap { Self(rawValue: $0) }
    }
    public func _write(_ store: UserDefaults, _ key: String) { rawValue._write(store, key) }
}

// MARK: Sections that open and close

/// A section's header with the mark that opens and closes it.
public struct _DisclosureHeader<Header: View>: Primitive {
    let header: Header
    let isExpanded: Binding<Bool>
    func nodes(_ context: Context) -> [Node] {
        [
            SectionHeaderNode(
                context.child("header").single(header), id: context.path, isOpen: isExpanded,
                inForm: context.environment.inForm, mover: context.placing)
        ]
    }
}
/// The words stay where a plain header's are: a form's mark is in the margin before them, and a list's at the end of the
/// row while the pointer is over it (tango tasks/linux/oracle, `h5_form_grouped_closed`, `h5_rows_*_closed`).
final class SectionHeaderNode: Wrapper {
    private let id: String
    private let isOpen: Binding<Bool>
    private let inForm: Bool
    private let mover: Mover
    init(_ words: Node, id: String, isOpen: Binding<Bool>, inForm: Bool, mover: Mover) {
        self.id = id
        self.isOpen = isOpen
        self.inForm = inForm
        self.mover = mover
        super.init(words)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let own = content.size(proposal, measure)
        return CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? Double(own.width), height: own.height)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let shown = mover.frame(rect)
        // (the mark opens the section as the words do)
        let lead = inForm ? 16.0 : 0
        let pressed = CGRect(x: shown.minX - lead, y: shown.minY, width: shown.width + lead, height: shown.height)
        canvas.region(id, pressed) { $0.press = { self.isOpen.wrappedValue.toggle() } }
        canvas.element("button", words, pressed, selected: false)
        if inForm || canvas.interaction.hovered.contains(id) {
            canvas.triangle(
                CGPoint(x: inForm ? shown.minX - 8 : shown.maxX - 6, y: shown.midY), isOpen: isOpen.wrappedValue,
                canvas.pick((0x000000, 0.25), (0xffffff, 0.25)))
        }
        content.placeAligned(in: rect, .leading, &canvas)
    }
}
/// What a section that is closed shows: nothing.
public struct _Expanding<Inner: View>: View {
    let isExpanded: Binding<Bool>
    let inner: Inner
    public var body: some View {
        if isExpanded.wrappedValue { inner }
    }
}
@MainActor extension Section where Parent: View, Content: View, Footer: View {
    @_disfavoredOverload public init<H: View, C: View>(
        isExpanded: Binding<Bool>, @ViewBuilder content: () -> C, @ViewBuilder header: () -> H
    ) where Parent == _DisclosureHeader<H>, Content == _Expanding<C>, Footer == EmptyView {
        self.init(
            content: { _Expanding(isExpanded: isExpanded, inner: content()) },
            header: { _DisclosureHeader(header: header(), isExpanded: isExpanded) }, footer: { EmptyView() })
        isExpandable = true
    }
}

// MARK: Backgrounds, positions, dialogs, lists

extension View {
    public func submitScope(_ isBlocking: Bool = true) -> some View { self }
    public func typeSelectEquivalent(_ text: Text?) -> some View { self }
    public func typeSelectEquivalent(_ stringKey: LocalizedStringKey) -> some View { self }
    @_disfavoredOverload public func typeSelectEquivalent(_ stringResource: LocalizedStringResource) -> some View {
        self
    }
    @_disfavoredOverload public func typeSelectEquivalent<S: StringProtocol>(_ string: S) -> some View { self }
    /// A view behind this one, as large as it.
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        background(content(), alignment: alignment)
    }
    public func position(_ position: CGPoint) -> some View { self.position(x: position.x, y: position.y) }

    func _alert<A: View>(_ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View {
        _alert(title, isPresented: isPresented, actions: actions) { EmptyView() }
    }
    public func alert<A: View>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A
    ) -> some View {
        _alert(titleKey.key, isPresented: isPresented, actions: actions)
    }
    @_disfavoredOverload public func alert<A: View>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A
    ) -> some View {
        _alert(titleResource.key, isPresented: isPresented, actions: actions)
    }
    public func alert<A: View>(
        _ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A
    ) -> some View {
        _alert(title.string, isPresented: isPresented, actions: actions)
    }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View>(
        _ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A
    ) -> some View {
        _alert(String(title), isPresented: isPresented, actions: actions)
    }
    public func confirmationDialog<A: View>(
        _ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, actions: actions) { EmptyView() }
    }
    public func lineLimit(_ limit: Int?, reservesSpace: Bool) -> some View { lineLimit(limit) }
    public func lineLimit(_ limits: ClosedRange<Int>, reservesSpace: Bool) -> some View { lineLimit(limits.upperBound) }
}

extension HierarchicalShapeStyle {
    public var secondary: HierarchicalShapeStyle { .init(_color: Color.secondary, _share: 0.5) }
    public var tertiary: HierarchicalShapeStyle { .init(_color: Color.tertiary, _share: 0.25) }
    public var quaternary: HierarchicalShapeStyle { .init(_color: Color.quaternary, _share: 0.2) }
}

extension NSColor {
    /// A SwiftUI colour as an AppKit one: as it is in the appearance being drawn.
    @MainActor public convenience init(_ color: Color) {
        self.init(_rgba: color.resolve(.currentDrawing, tint: nil))
    }
}
