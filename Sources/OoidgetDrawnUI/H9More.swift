import Combine
import CoreTransferable
import Foundation
import Observation
import OoidgetAppKit
import OoidgetCoreGraphics
import OoidgetUTType

public protocol DropDelegate {
    func validateDrop(info: DropInfo) -> Bool
    func dropEntered(info: DropInfo)
    func dropUpdated(info: DropInfo) -> DropProposal?
    func dropExited(info: DropInfo)
    func performDrop(info: DropInfo) -> Bool
}
extension DropDelegate {
    public func validateDrop(info: DropInfo) -> Bool { true }
    public func dropEntered(info: DropInfo) {}
    public func dropUpdated(info: DropInfo) -> DropProposal? { nil }
    public func dropExited(info: DropInfo) {}
    public func performDrop(info: DropInfo) -> Bool { false }
}
public struct DropInfo {
    public var location = CGPoint.zero
    public func hasItemsConforming(to types: [String]) -> Bool { false }
    public func hasItemsConforming(to types: [UTType]) -> Bool { false }
    public func itemProviders(for types: [String]) -> [NSItemProvider] { [] }
    public func itemProviders(for types: [UTType]) -> [NSItemProvider] { [] }
}
public struct DropProposal {
    public var operation: DropOperation
    public var operationOutsideApplication: DropOperation?
    public var debugDescription: String { "DropProposal" }
    public init(operation: DropOperation) { self.operation = operation }
    public init(withinApplication: DropOperation, outsideApplication: DropOperation) {
        operation = withinApplication
        operationOutsideApplication = outsideApplication
    }
}

public struct DefaultFocusEvaluationPriority: Sendable {
    let value: Int
    public static var automatic: DefaultFocusEvaluationPriority { .init(value: 0) }
    public static var userInitiated: DefaultFocusEvaluationPriority { .init(value: 1) }
}
public struct HandGestureShortcut: Equatable, Sendable {
    let value: Int
    public static var primaryAction: HandGestureShortcut { .init(value: 0) }
}
public struct PencilDoubleTapGestureValue: Equatable, Hashable, Sendable {
    public let hoverPose: PencilHoverPose?
    public init(hoverPose: PencilHoverPose? = PencilHoverPose()) { self.hoverPose = hoverPose }
}
public struct PencilSqueezeGestureValue: Equatable, Hashable, Sendable {
    public let hoverPose: PencilHoverPose?
    public init(hoverPose: PencilHoverPose? = PencilHoverPose()) { self.hoverPose = hoverPose }
}
public enum PencilSqueezeGesturePhase: Equatable, Sendable {
    case active(PencilSqueezeGestureValue)
    case ended(PencilSqueezeGestureValue)
    case cancelled
    case failed
}
public enum TouchBarItemPresence: Sendable {
    case `default`(String)
    case optional(String)
    case required(String)
}
public struct TouchBar<Content: View> {
    public init(@ViewBuilder content: () -> Content) {}
    public init(id: String, @ViewBuilder content: () -> Content) {}
}

extension View {
    public func copyable<T: Transferable>(_ payload: @autoclosure @escaping () -> [T]) -> some View { self }
    public func cuttable<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping () -> [T])
        -> some View
    {
        self
    }
    public func dragContainer<Item: Transferable & Identifiable, Data: Collection>(
        for itemType: Item.Type = Item.self, in namespace: Namespace.ID? = nil,
        _ payload: @escaping (_ draggedItemIDs: [Item.ID]) -> Data
    ) -> some View where Item == Data.Element, Item.ID: Sendable {
        self
    }
    @_disfavoredOverload public func dragContainer<Item: Transferable & Identifiable, Data: Collection>(
        for itemType: Item.Type = Item.self, in namespace: Namespace.ID? = nil,
        _ payload: @escaping (_ draggedItemID: Item.ID) -> Data
    ) -> some View where Item == Data.Element, Item.ID: Sendable {
        self
    }
    public func dragContainer<ItemID: Hashable & Sendable, Item: Transferable, Data: Collection>(
        for itemType: Item.Type = Item.self, itemID: KeyPath<Item, ItemID>, in namespace: Namespace.ID? = nil,
        _ payload: @escaping (_ draggedItemIDs: [ItemID]) -> Data
    ) -> some View where Item == Data.Element {
        self
    }
    @_disfavoredOverload public func dragContainer<ItemID: Hashable & Sendable, Item: Transferable, Data: Collection>(
        for itemType: Item.Type = Item.self, itemID: KeyPath<Item, ItemID>, in namespace: Namespace.ID? = nil,
        _ payload: @escaping (_ draggedItemID: ItemID) -> Data
    ) -> some View where Item == Data.Element {
        self
    }
    public func dragContainerSelection<ItemID: Hashable & Sendable>(
        _ selection: @autoclosure @escaping () -> [ItemID], containerNamespace: Namespace.ID? = nil
    ) -> some View {
        self
    }
    public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some View { self }
    public func draggable<V: View, T: Transferable>(
        _ payload: @autoclosure @escaping () -> T, @ViewBuilder preview: () -> V
    ) -> some View {
        self
    }
    public func draggable<Item: Transferable & Identifiable>(
        _ itemType: Item.Type = Item.self, containerNamespace: Namespace.ID? = nil,
        _ item: @escaping () -> Item?
    ) -> some View where Item.ID: Sendable {
        self
    }
    public func draggable<Item: Transferable & Identifiable>(
        _ itemType: Item.Type = Item.self, item: @autoclosure @escaping () -> Item?,
        containerNamespace: Namespace.ID? = nil
    ) -> some View where Item.ID: Sendable {
        self
    }
    public func draggable<Item: Transferable, ItemID: Hashable & Sendable>(
        _ itemType: Item.Type = Item.self, id: KeyPath<Item, ItemID>,
        containerNamespace: Namespace.ID? = nil, _ payload: @escaping () -> Item?
    ) -> some View {
        self
    }
    public func draggable<Item: Transferable, ItemID: Hashable & Sendable>(
        _ itemType: Item.Type = Item.self, id: KeyPath<Item, ItemID>,
        item: @autoclosure @escaping () -> Item?, containerNamespace: Namespace.ID? = nil
    ) -> some View {
        self
    }
    public func draggable<ItemID: Hashable & Sendable>(
        containerItemID: ItemID, containerNamespace: Namespace.ID? = nil
    ) -> some View {
        self
    }
    public func contentShape<S: Shape>(_ kinds: ContentShapeKinds, _ shape: S, eoFill: Bool = false) -> some View {
        self
    }
    public func defaultFocus<T: Hashable>(
        _ binding: FocusState<T>.Binding, _ value: T, priority: DefaultFocusEvaluationPriority = .automatic
    ) -> some View { self }
    public func dragConfiguration(_ configuration: DragConfiguration) -> some View { self }
    public func dragPreviewsFormation(_ formation: DragDropPreviewsFormation) -> some View { self }
    public func dropConfiguration(_ configuration: @escaping (DropSession) -> DropConfiguration) -> some View { self }
    public func dropPreviewsFormation(_ formation: DragDropPreviewsFormation) -> some View { self }
    public func onDragSessionUpdated(_ action: @escaping (DragSession) -> Void) -> some View { self }
    public func onSubmit(of triggers: SubmitTriggers = .text, _ action: @escaping @MainActor () -> Void) -> some View {
        onSubmit(action)
    }
    public func onDropSessionUpdated(_ action: @escaping (DropSession) -> Void) -> some View { self }
    public func exportsItemProviders(
        _ types: [UTType], onExport: @escaping () -> [NSItemProvider],
        onEdit: @escaping ([NSItemProvider]) -> Bool
    ) -> some View { self }
    public func exportsItemProviders(_ types: [UTType], onExport: @escaping () -> [NSItemProvider]) -> some View {
        self
    }
    public func importsItemProviders(
        _ types: [UTType], onImport: @escaping ([NSItemProvider]) -> Bool
    ) -> some View { self }
    public func focusedObject<T: ObservableObject>(_ object: T) -> some View { self }
    public func focusedObject<T: ObservableObject>(_ object: T?) -> some View { self }
    public func focusedValue<T: AnyObject & Observable>(_ value: T?) -> some View { self }
    public func focusScope(_ namespace: Namespace.ID) -> some View { self }
    public func focusSection() -> some View { self }
    public func handGestureShortcut(_ shortcut: HandGestureShortcut, isEnabled: Bool = true) -> some View { self }
    public func interactionActivityTrackingTag(_ tag: String) -> some View { self }
    public func itemProvider(_ provider: (() -> NSItemProvider?)?) -> some View { self }
    public func keyboardShortcut(
        _ key: KeyEquivalent, modifiers: EventModifiers = .command,
        localization: KeyboardShortcut.Localization
    ) -> some View {
        keyboardShortcut(key, modifiers: modifiers)
    }
    public func modifierKeyAlternate<T: View>(
        _ modifiers: EventModifiers, _ content: @escaping () -> T
    ) -> some View { self }
    public func onDrag(_ data: @escaping () -> NSItemProvider) -> some View { self }
    public func onDrag<P: View>(
        _ data: @escaping () -> NSItemProvider, @ViewBuilder preview: () -> P
    ) -> some View { self }
    public func onDrop(of types: [String], delegate: DropDelegate) -> some View { self }
    public func onDrop(of types: [UTType], delegate: DropDelegate) -> some View { self }
    public func onDrop(
        of types: [String], isTargeted: Binding<Bool>?, perform action: @escaping ([NSItemProvider]) -> Bool
    ) -> some View { self }
    public func onDrop(
        of types: [String], isTargeted: Binding<Bool>?,
        perform action: @escaping ([NSItemProvider], CGPoint) -> Bool
    ) -> some View { self }
    public func onDrop(
        of types: [UTType], isTargeted: Binding<Bool>?, perform action: @escaping ([NSItemProvider]) -> Bool
    ) -> some View { self }
    public func onDrop(
        of types: [UTType], isTargeted: Binding<Bool>?,
        perform action: @escaping ([NSItemProvider], CGPoint) -> Bool
    ) -> some View { self }
    @_disfavoredOverload public func onLongPressGesture(
        minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10,
        inputKinds: GestureInputKinds = .all, perform action: @escaping () -> Void,
        onPressingChanged: ((Bool) -> Void)? = nil
    ) -> some View { self }
    public func onLongPressGesture(
        minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10, perform action: @escaping () -> Void,
        onPressingChanged: ((Bool) -> Void)? = nil
    ) -> some View { self }
    @_disfavoredOverload public func onLongPressGesture(
        minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10, pressing: ((Bool) -> Void)? = nil,
        perform action: @escaping () -> Void
    ) -> some View { self }
    public func onModifierKeysChanged(
        mask: EventModifiers = [], initial: Bool = false,
        _ action: @escaping (EventModifiers, EventModifiers) -> Void
    ) -> some View { self }
    public func onPencilDoubleTap(perform action: @escaping (PencilDoubleTapGestureValue) -> Void) -> some View {
        self
    }
    public func onPencilSqueeze(perform action: @escaping (PencilSqueezeGesturePhase) -> Void) -> some View { self }
    @_disfavoredOverload public func onTapGesture(
        count: Int = 1, coordinateSpace: CoordinateSpace = .local, perform action: @escaping (CGPoint) -> Void
    ) -> some View {
        gesture(SpatialTapGesture(count: count, coordinateSpace: coordinateSpace).onEnded { action($0.location) })
    }
    public func onTapGesture(
        count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local,
        perform action: @escaping (CGPoint) -> Void
    ) -> some View {
        gesture(SpatialTapGesture(count: count, coordinateSpace: coordinateSpace).onEnded { action($0.location) })
    }
    public func onTapGesture(
        count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local,
        inputKinds: GestureInputKinds = .all, perform action: @escaping (CGPoint) -> Void
    ) -> some View {
        gesture(
            SpatialTapGesture(count: count, coordinateSpace: coordinateSpace, inputKinds: inputKinds).onEnded {
                action($0.location)
            })
    }
    public func pointerStyle(_ style: PointerStyle?) -> some View { self }
    public func pointerVisibility(_ visibility: Visibility) -> some View { self }
    public func prefersDefaultFocus(_ isPreferred: Bool = true, in namespace: Namespace.ID) -> some View { self }
    public func sensoryFeedback<T: Equatable>(
        _ feedback: SensoryFeedback, trigger value: T, condition: @escaping (T, T) -> Bool
    ) -> some View { self }
    public func sensoryFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger value: T) -> some View { self }
    public func sensoryFeedback<T: Equatable>(
        trigger value: T, _ feedback: @escaping () -> SensoryFeedback?
    ) -> some View { self }
    public func sensoryFeedback<T: Equatable>(
        trigger value: T, _ feedback: @escaping (T, T) -> SensoryFeedback?
    ) -> some View { self }
    public func simultaneousGesture<G: Gesture>(_ gesture: G, isEnabled: Bool) -> some View {
        isEnabled ? AnyView(simultaneousGesture(gesture)) : AnyView(self)
    }
    public func simultaneousGesture<G: Gesture>(_ gesture: G, name: String, isEnabled: Bool = true) -> some View {
        isEnabled ? AnyView(simultaneousGesture(gesture)) : AnyView(self)
    }
    public func highPriorityGesture<G: Gesture>(_ gesture: G, isEnabled: Bool) -> some View {
        isEnabled ? AnyView(highPriorityGesture(gesture)) : AnyView(self)
    }
    public func highPriorityGesture<G: Gesture>(_ gesture: G, name: String, isEnabled: Bool = true) -> some View {
        isEnabled ? AnyView(highPriorityGesture(gesture)) : AnyView(self)
    }
    public func touchBar<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func touchBar<C: View>(_ touchBar: TouchBar<C>) -> some View { self }
    public func touchBarCustomizationLabel(_ label: Text) -> some View { self }
    public func touchBarItemPresence(_ presence: TouchBarItemPresence) -> some View { self }
    public func touchBarItemPrincipal(_ principal: Bool = true) -> some View { self }
}
