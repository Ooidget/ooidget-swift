import CoreTransferable
import Foundation
import OoidgetAppKit
import OoidgetUTType

extension InsettableShape {
    public func strokeBorder(lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View {
        PaintedShape(self, style: nil, stroke: StrokeStyle(lineWidth: lineWidth), inset: true)
    }
    public func strokeBorder(style strokeStyle: StrokeStyle, antialiased: Bool = true) -> some View {
        PaintedShape(self, style: nil, stroke: strokeStyle, inset: true)
    }
}

extension BorderedListStyle {
    public init(alternatesRowBackgrounds: Bool) { self.init() }
}
extension InsetListStyle {
    public init(alternatesRowBackgrounds: Bool) { self.init() }
}
extension ListStyle where Self == BorderedListStyle {
    public static func bordered(alternatesRowBackgrounds: Bool) -> BorderedListStyle {
        .init(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}
extension ListStyle where Self == InsetListStyle {
    public static func inset(alternatesRowBackgrounds: Bool) -> InsetListStyle {
        .init(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

extension ForEach where Data == ForEachSectionCollection<Content>, ID == SectionConfiguration.ID, Content: View {
    public init<T: View>(sections: T, content: @escaping (SectionConfiguration) -> Content) {
        self.init(ForEachSectionCollection<Content>(), id: \.id, content: content)
    }
}
extension Group {
    public init<T: View, U: View>(
        sections: T, transform: @escaping (SectionCollection) -> U
    ) where Content == GroupSectionsOfContent<T, U> {
        _ = transform(SectionCollection())
        self.init(content: { GroupSectionsOfContent<T, U>() })
    }
}
extension Section where Parent: View, Content: View, Footer: View {
    public func collapsible(_ isCollapsible: Bool) -> some View { self }
}
extension TableRowContent {
    public func draggable<T: Transferable>(_ payload: @escaping () -> T) -> some TableRowContent<TableRowValue> {
        self
    }
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping ([T]) -> Void
    ) -> some TableRowContent<TableRowValue> {
        self
    }
}
extension RangeReplaceableCollection where Self: MutableCollection {
    public mutating func remove(atOffsets offsets: IndexSet) {
        for offset in offsets.sorted(by: >) where offset < count {
            remove(at: index(startIndex, offsetBy: offset))
        }
    }
}

extension MutableCollection {
    public mutating func move(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        let positions = Array(indices)
        let count = positions.count
        let moving = offsets.filter { $0 >= 0 && $0 < count }.sorted()
        guard !moving.isEmpty else { return }
        let removedBefore = moving.filter { $0 < destination }.count
        let target = Swift.min(Swift.max(destination - removedBefore, 0), count - moving.count)
        let moved = Set(moving)
        var order = (0..<count).filter { !moved.contains($0) }
        order.insert(contentsOf: moving, at: target)
        // (each position says which original offset sits there, and where each original offset is)
        var current = Array(0..<count)
        var location = Array(0..<count)
        for position in 0..<count {
            let wanted = order[position]
            let from = location[wanted]
            if from != position {
                let other = current[position]
                current.swapAt(position, from)
                location[wanted] = position
                location[other] = from
                swapAt(positions[position], positions[from])
            }
        }
    }
}

extension View {
    public func deleteDisabled(_ isDisabled: Bool) -> some View { self }
    public func disclosureGroupStyle<S: DisclosureGroupStyle>(_ style: S) -> some View { self }
    public func equatable() -> EquatableView<Self> where Self: Equatable { EquatableView(content: self) }
    public func headerProminence(_ prominence: Prominence) -> some View { self }
    public func importableFromServices<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping ([T]) -> Bool
    ) -> some View {
        self
    }
    public func invalidatableContent(_ invalidatable: Bool = true) -> some View { self }
    public func listItemTint(_ tint: Color?) -> some View { self }
    @_disfavoredOverload public func listItemTint(_ tint: ListItemTint?) -> some View { self }
    public func listRowInsets(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { self }
    public func listSectionSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View { self }
    public func listSectionSeparatorTint(_ tint: Color?, edges: VerticalEdge.Set = .all) -> some View { self }
    public func moveDisabled(_ isDisabled: Bool) -> some View { self }
    public func paletteSelectionEffect(_ effect: PaletteSelectionEffect) -> some View { self }
    public func sectionActions<S: View>(@ViewBuilder content: () -> S) -> some View { self }
    public func sectionIndexLabel(_ label: Text?) -> some View { self }
    @_disfavoredOverload public func sectionIndexLabel<S: StringProtocol>(_ label: S?) -> some View { self }
    public func swipeActionsContainer() -> some View { self }
    public func swipeActions<S: View>(
        edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> S
    ) -> some View {
        self
    }
    public func swipeActions<S: View>(
        edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> S,
        onPresentationChanged: @escaping (Bool) -> Void
    ) -> some View {
        self
    }
    public func tableColumnHeaders(_ visibility: Visibility) -> some View { self }
    public func tableStyle<S: TableStyle>(_ style: S) -> some View { self }
    public func textSelectionAffinity(_ affinity: TextSelectionAffinity) -> some View { self }
}
