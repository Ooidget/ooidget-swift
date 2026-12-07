public import Foundation
import OoidgetAppKit

// More of SwiftUI's initializers and modifiers that the app writes in other forms.

extension Menu where Label == Text {
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

extension Color {
    public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }
    public init(_ space: RGBColorSpace, red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.init(red: red, green: green, blue: blue, opacity: opacity)
    }
    public init(_ space: RGBColorSpace, white: Double, opacity: Double = 1) {
        self.init(red: white, green: white, blue: white, opacity: opacity)
    }
    public init(white: Double, opacity: Double = 1) {
        self.init(red: white, green: white, blue: white, opacity: opacity)
    }
}

extension _AppStorageValue where Self: RawRepresentable, RawValue: _AppStorageValue {
    public static func _read(_ store: UserDefaults, _ key: String) -> Self? {
        RawValue._read(store, key).flatMap { Self(rawValue: $0) }
    }
    public func _write(_ store: UserDefaults, _ key: String) { rawValue._write(store, key) }
}

// MARK: Sections that open and close

/// A section's header with the chevron that opens it.
public struct _DisclosureHeader<Header: View>: View {
    let header: Header
    let isExpanded: Binding<Bool>
    public var body: some View {
        Button {
            isExpanded.wrappedValue.toggle()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: isExpanded.wrappedValue ? "chevron.down" : "chevron.right").font(.caption.bold())
                header
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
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
extension Section {
    public init<H: View, C: View>(
        isExpanded: Binding<Bool>, @ViewBuilder content: () -> C, @ViewBuilder header: () -> H
    ) where Parent == _DisclosureHeader<H>, Content == _Expanding<C>, Footer == EmptyView {
        self.init(
            content: { _Expanding(isExpanded: isExpanded, inner: content()) },
            header: { _DisclosureHeader(header: header(), isExpanded: isExpanded) }, footer: { EmptyView() })
    }
}

// MARK: Backgrounds, positions, dialogs, lists

extension View {
    /// A view behind this one, as large as it.
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        background(alignment: alignment, content())
    }
    public func background<V: View>(alignment: Alignment = .center, _ content: V) -> some View {
        wrapped { node, context in
            LayeredNode(
                node, ZStackNode(context.child("background").resolve(content), alignment: alignment), above: false,
                alignment: alignment)
        }
    }
    public func position(_ position: CGPoint) -> some View { self.position(x: position.x, y: position.y) }

    public func alert<A: View>(_ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View
    {
        alert(title, isPresented: isPresented, actions: actions) { EmptyView() }
    }
    public func confirmationDialog<A: View>(
        _ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, actions: actions) { EmptyView() }
    }
    public func lineLimit(_ limit: Int?, reservesSpace: Bool) -> some View { lineLimit(limit) }
    public func lineLimit(_ limits: ClosedRange<Int>, reservesSpace: Bool) -> some View { lineLimit(limits.upperBound) }

    public func onScrollPhaseChange(_ action: @escaping (ScrollPhase, ScrollPhase, ScrollPhaseChangeContext) -> Void)
        -> some View
    { environment(changing: { _ in }) }
}
public struct ScrollPhaseChangeContext: Sendable {
    public var geometry: ScrollGeometry {
        ScrollGeometry(contentOffset: .zero, contentSize: .zero, containerSize: .zero)
    }
}

extension HierarchicalShapeStyle {
    public var secondary: HierarchicalShapeStyle { .init(_color: Color.secondary) }
    public var tertiary: HierarchicalShapeStyle { .init(_color: Color.tertiary) }
    public var quaternary: HierarchicalShapeStyle { .init(_color: Color.quaternary) }
}

extension List {
    /// A list that lets several be chosen: here the first of those chosen stands for the choice.
    public init(selection: Binding<Set<SelectionValue>>, @ViewBuilder content: () -> Content) {
        self.init(
            selection: Binding<SelectionValue?>(
                get: { selection.wrappedValue.first },
                set: { selection.wrappedValue = $0.map { [$0] } ?? [] }),
            content: content)
    }
}

extension Label where Title == Text, Icon == Image {
    public init(_ key: LocalizedStringKey, systemImage: String) { self.init(key.key, systemImage: systemImage) }
}

extension NSColor {
    /// A SwiftUI colour as an AppKit one: as it is in the appearance being drawn.
    @MainActor public convenience init(_ color: Color) {
        self.init(_rgba: color.resolve(.currentDrawing, tint: nil))
    }
}
