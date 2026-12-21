import DeveloperToolsSupport
import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics
import Spatial

/// What parts of a view respond to a pointer.
public struct ContentShapeKinds: OptionSet, Sendable {
    public var rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var interaction: ContentShapeKinds { .init(rawValue: 1 << 0) }
    public static var accessibility: ContentShapeKinds { .init(rawValue: 1 << 1) }
    public static var focusEffect: ContentShapeKinds { .init(rawValue: 1 << 2) }
    public static var dragPreview: ContentShapeKinds { .init(rawValue: 1 << 3) }
}

/// What kinds of submit a view takes.
public struct SubmitTriggers: OptionSet, Sendable {
    public typealias RawValue = Int
    public var rawValue: RawValue
    public init(rawValue: RawValue) { self.rawValue = rawValue }
    public static var text: SubmitTriggers { .init(rawValue: 1 << 0) }
    public static var search: SubmitTriggers { .init(rawValue: 1 << 1) }
}

/// How a drag's preview is arranged.
public struct DragDropPreviewsFormation: Equatable, Hashable, Sendable {
    let value: Int
    public static var `default`: DragDropPreviewsFormation { .init(value: 0) }
    public static var none: DragDropPreviewsFormation { .init(value: 1) }
    public static var list: DragDropPreviewsFormation { .init(value: 2) }
    public static var pile: DragDropPreviewsFormation { .init(value: 3) }
    public static var stack: DragDropPreviewsFormation { .init(value: 4) }
    public var description: String { "DragDropPreviewsFormation(\(value))" }
}

/// What a drop does with the items.
public enum DropOperation: Equatable, Hashable, Sendable {
    case cancel, forbidden, copy, move, delete, alias
    public struct Set: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static var cancel: Set { .init(rawValue: 1 << 0) }
        public static var forbidden: Set { .init(rawValue: 1 << 1) }
        public static var copy: Set { .init(rawValue: 1 << 2) }
        public static var move: Set { .init(rawValue: 1 << 3) }
        public static var delete: Set { .init(rawValue: 1 << 4) }
        public static var alias: Set { .init(rawValue: 1 << 5) }
        public var description: String { "DropOperation.Set(\(rawValue))" }
    }
}

/// A drag in progress.
public struct DragSession: Identifiable {
    public struct ID: Equatable, Hashable, Sendable {
        let value: Int
        public init(value: Int = 0) { self.value = value }
        public var debugDescription: String { "DragSession.ID(\(value))" }
        public func matches(_ dragSession: NSDraggingSession) -> Bool { false }
    }
    public enum Phase: Equatable, Hashable, Sendable {
        case initial, active, dataTransferCompleted
        case ending(DropOperation)
        case ended(DropOperation)
        public var description: String { String(describing: self) }
    }
    public var id: ID
    public var location: CGPoint = .zero
    public var phase: Phase = .initial
    public var draggedItemIndex: Int = 0
    public init(id: ID = ID(value: 0)) { self.id = id }
    public func draggedItemIDs<T: Hashable>(for type: T.Type) -> [T] { [] }
}

/// A drop in progress.
public struct DropSession: Identifiable {
    public struct ID: Equatable, Hashable, Sendable {
        let value: Int
        public init(value: Int = 0) { self.value = value }
        public var description: String { "DropSession.ID(\(value))" }
        public func matches(_ dragInfo: any NSDraggingInfo) -> Bool { false }
    }
    public struct LocalSession {
        public func draggedItemIDs<ItemID: Hashable>(for type: ItemID.Type) -> [ItemID] { [] }
    }
    public enum Phase: Equatable, Hashable, Sendable {
        case entering, active, exiting, dataTransferCompleted
        case ended(DropOperation)
        public var description: String { String(describing: self) }
    }
    public var id: ID
    public var itemsCount: Int = 0
    public var localSession: LocalSession?
    public var location: CGPoint = .zero
    public var phase: Phase = .entering
    public var size: CGSize = .zero
    public var suggestedOperations: DropOperation.Set = []
    public var debugDescription: String { "DropSession(\(id))" }
    public init(id: ID = ID(value: 0)) { self.id = id }
    public func reorderDestination<T: Identifiable, U>(
        for type: T.Type, in collectionID: U.Type = ReorderableSingleCollectionIdentifier.self
    ) -> ReorderDifference<T.ID, U>.Destination? { nil }
    public func reorderDestination<T, U, V>(
        for type: T.Type, itemID: KeyPath<T, U>, in collectionID: V.Type = ReorderableSingleCollectionIdentifier.self
    ) -> ReorderDifference<U, V>.Destination? { nil }
}

/// How a drop is configured.
public struct DropConfiguration {
    public var acceptedItemCount: Int?
    public var operation: DropOperation
    public init(operation: DropOperation) { self.operation = operation }
    public init<T: Hashable, U: Hashable>(operation: DropOperation, destination: ReorderDifference<T, U>.Destination) {
        self.operation = operation
    }
}

/// How a drag may act on and off the app.
public struct DragConfiguration {
    public struct OperationsWithinApp {
        public var allowMove = true
        public var allowDelete = false
        public var allowAlias = false
        public init() {}
        public init(allowCopy: Bool = true, allowMove: Bool = false, allowDelete: Bool = false) {
            self.allowMove = allowMove
            self.allowDelete = allowDelete
        }
        public init(allowMove: Bool = false) { self.allowMove = allowMove }
    }
    public struct OperationsOutsideApp {
        public var allowMove = true
        public var allowDelete = false
        public var allowAlias = false
        public init() {}
        public init(allowCopy: Bool = true, allowMove: Bool = false, allowDelete: Bool = false) {
            self.allowMove = allowMove
            self.allowDelete = allowDelete
        }
        public init(allowCopy: Bool = true) {}
    }
    public var operationsWithinApp = OperationsWithinApp()
    public var operationsOutsideApp = OperationsOutsideApp()
    public var debugDescription: String { "DragConfiguration" }
    public init() {}
    public init(allowMove: Bool) {
        operationsWithinApp.allowMove = allowMove
        operationsOutsideApp.allowMove = allowMove
    }
    public init(allowMove: Bool, allowDelete: Bool) {
        operationsWithinApp.allowMove = allowMove
        operationsWithinApp.allowDelete = allowDelete
        operationsOutsideApp.allowMove = allowMove
        operationsOutsideApp.allowDelete = allowDelete
    }
    public init(
        operationsWithinApp: OperationsWithinApp = OperationsWithinApp(),
        operationsOutsideApp: OperationsOutsideApp = OperationsOutsideApp()
    ) {
        self.operationsWithinApp = operationsWithinApp
        self.operationsOutsideApp = operationsOutsideApp
    }
}

/// The pointer a view asks the system to show.
public struct PointerStyle: Sendable {
    let kind: Int
    public static var `default`: PointerStyle { .init(kind: 0) }
    public static var horizontalText: PointerStyle { .init(kind: 1) }
    public static var verticalText: PointerStyle { .init(kind: 2) }
    public static var link: PointerStyle { .init(kind: 3) }
    public static var grabIdle: PointerStyle { .init(kind: 4) }
    public static var grabActive: PointerStyle { .init(kind: 5) }
    public static var zoomIn: PointerStyle { .init(kind: 6) }
    public static var zoomOut: PointerStyle { .init(kind: 7) }
    public static var columnResize: PointerStyle { .init(kind: 8) }
    public static var rowResize: PointerStyle { .init(kind: 9) }
    public static var rectSelection: PointerStyle { .init(kind: 10) }
    public static func columnResize(directions: HorizontalDirection.Set) -> PointerStyle { .columnResize }
    public static func rowResize(directions: VerticalDirection.Set) -> PointerStyle { .rowResize }
    public static func frameResize(
        position: FrameResizePosition, directions: FrameResizeDirection.Set = []
    ) -> PointerStyle { .init(kind: 11) }
    public static func image(_ image: Image, hotSpot: UnitPoint) -> PointerStyle { .init(kind: 12) }
    public static func image(_ resource: DeveloperToolsSupport.ImageResource, hotSpot: UnitPoint) -> PointerStyle {
        .init(kind: 12)
    }
}

/// Feedback the system gives for an action.
public struct SensoryFeedback: Equatable, Sendable {
    public struct Flexibility: Equatable, Sendable {
        let value: Int
        public static var soft: Flexibility { .init(value: 0) }
        public static var solid: Flexibility { .init(value: 1) }
        public static var rigid: Flexibility { .init(value: 2) }
    }
    public struct Weight: Equatable, Sendable {
        let value: Int
        public static var light: Weight { .init(value: 0) }
        public static var medium: Weight { .init(value: 1) }
        public static var heavy: Weight { .init(value: 2) }
    }
    public struct PressFeedback: Equatable, Hashable, Sendable {
        let value: Int
        public static var toggle: PressFeedback { .init(value: 0) }
        public static var button: PressFeedback { .init(value: 1) }
        public static var buttonIconOnly: PressFeedback { .init(value: 2) }
        public static var slider: PressFeedback { .init(value: 3) }
        public static var tab: PressFeedback { .init(value: 4) }
    }
    public struct ReleaseFeedback: Equatable, Hashable, Sendable {
        let value: Int
        public static var toggle: ReleaseFeedback { .init(value: 0) }
        public static var button: ReleaseFeedback { .init(value: 1) }
        public static var slider: ReleaseFeedback { .init(value: 2) }
    }
    public struct SelectionFeedback: Equatable, Hashable, Sendable {
        let value: Int
        public static var on: SelectionFeedback { .init(value: 0) }
        public static var off: SelectionFeedback { .init(value: 1) }
        public static var minimum: SelectionFeedback { .init(value: 2) }
        public static var maximum: SelectionFeedback { .init(value: 3) }
    }
    let value: Int
    public static var success: SensoryFeedback { .init(value: 0) }
    public static var warning: SensoryFeedback { .init(value: 1) }
    public static var error: SensoryFeedback { .init(value: 2) }
    public static var selection: SensoryFeedback { .init(value: 3) }
    public static var increase: SensoryFeedback { .init(value: 4) }
    public static var decrease: SensoryFeedback { .init(value: 5) }
    public static var start: SensoryFeedback { .init(value: 6) }
    public static var stop: SensoryFeedback { .init(value: 7) }
    public static var alignment: SensoryFeedback { .init(value: 8) }
    public static var levelChange: SensoryFeedback { .init(value: 9) }
    public static var impact: SensoryFeedback { .init(value: 10) }
    public static var pathComplete: SensoryFeedback { .init(value: 11) }
    public static func impact(flexibility: Flexibility, intensity: Double = 1) -> SensoryFeedback { .impact }
    public static func impact(weight: Weight = .medium, intensity: Double = 1) -> SensoryFeedback { .impact }
    public static func press(_ feedback: PressFeedback) -> SensoryFeedback { .init(value: 12) }
    public static func release(_ feedback: ReleaseFeedback) -> SensoryFeedback { .init(value: 13) }
    public static func selection(_ feedback: SelectionFeedback) -> SensoryFeedback { .init(value: 14) }
}

/// Where a pencil hovers over a view.
public struct PencilHoverPose: Equatable, Hashable, Sendable {
    public var location = CGPoint.zero
    public var altitude = Angle.zero
    public var azimuth = Angle.zero
    public var roll = Angle.zero
    public var zDistance: CGFloat = 0
    public var anchor = UnitPoint.center
    public init() {}
}

/// Events from spatial input.
public struct SpatialEventCollection: Collection, Equatable {
    public struct Event: Equatable, Hashable, Identifiable {
        public struct ID: Equatable, Hashable, Sendable {
            let value: Int
            public init(value: Int = 0) { self.value = value }
        }
        public struct InputDevicePose: Equatable, Hashable, Sendable {
            public var altitude: Angle = .zero
            public var azimuth: Angle = .zero
            public var pose3D = Pose3D()
            public init() {}
        }
        public enum Kind: Equatable, Hashable, Sendable { case touch, pencil, pointer, directPinch, indirectPinch }
        public enum Phase: Equatable, Hashable, Sendable { case active, ended, cancelled }
        public var id = ID(value: 0)
        public var kind = Kind.touch
        public var phase = Phase.active
        public var location = CGPoint.zero
        public var timestamp: TimeInterval = 0
        public var modifierKeys = EventModifiers()
        public var chirality: Chirality?
        public var inputDevicePose: InputDevicePose?
        public var selectionRay: Ray3D?
    }
    public struct Index: Comparable, Equatable {
        let value: Int
        public static func < (a: Index, b: Index) -> Bool { a.value < b.value }
    }
    public struct Iterator: IteratorProtocol {
        var events: [Event]
        var index = 0
        public mutating func next() -> Event? {
            guard index < events.count else { return nil }
            defer { index += 1 }
            return events[index]
        }
    }
    var events: [Event]
    public init(events: [Event] = []) { self.events = events }
    public var startIndex: Index { Index(value: 0) }
    public var endIndex: Index { Index(value: events.count) }
    public func index(after i: Index) -> Index { Index(value: i.value + 1) }
    public subscript(index: Index) -> Event { events[index.value] }
    public subscript(id: Event.ID) -> Event? { events.first { $0.id == id } }
    public func makeIterator() -> Iterator { Iterator(events: events) }
    public static func == (a: SpatialEventCollection, b: SpatialEventCollection) -> Bool { a.events == b.events }
}
