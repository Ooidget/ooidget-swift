import Combine
import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

/// A direction along the horizontal axis.
public enum HorizontalDirection: Int8, CaseIterable, Codable, Equatable, Hashable, RawRepresentable, Sendable {
    case leading = 0
    case trailing = 1
    public struct Set: OptionSet, Hashable, Sendable {
        public typealias Element = HorizontalDirection.Set
        public typealias ArrayLiteralElement = HorizontalDirection.Set.Element
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static var leading: Set { .init(rawValue: 1 << 0) }
        public static var trailing: Set { .init(rawValue: 1 << 1) }
        public static var all: Set { [.leading, .trailing] }
    }
}

/// A direction along the vertical axis.
public enum VerticalDirection: Int8, CaseIterable, Codable, Equatable, Hashable, RawRepresentable, Sendable {
    case down = 0
    case up = 1
    public struct Set: OptionSet, Hashable, Sendable {
        public typealias Element = VerticalDirection.Set
        public typealias ArrayLiteralElement = VerticalDirection.Set.Element
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static var down: Set { .init(rawValue: 1 << 0) }
        public static var up: Set { .init(rawValue: 1 << 1) }
        public static var all: Set { [.down, .up] }
    }
}

/// Which way a window frame resizes.
public enum FrameResizeDirection: Int8, CaseIterable, Equatable, Hashable, RawRepresentable, Sendable {
    case inward = 0
    case outward = 1
    public struct Set: OptionSet, Hashable, Sendable {
        public typealias Element = FrameResizeDirection.Set
        public typealias ArrayLiteralElement = FrameResizeDirection.Set.Element
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static var inward: Set { .init(rawValue: 1 << 0) }
        public static var outward: Set { .init(rawValue: 1 << 1) }
        public static var all: Set { [.inward, .outward] }
    }
}

/// Where a window frame can be resized from.
public enum FrameResizePosition: Int8, CaseIterable, Equatable, Hashable, RawRepresentable, Sendable {
    case top = 0
    case leading, bottom, trailing, topLeading, topTrailing, bottomLeading, bottomTrailing
    public struct Set: OptionSet, Hashable, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static var top: Set { .init(rawValue: 1 << 0) }
        public static var leading: Set { .init(rawValue: 1 << 1) }
        public static var bottom: Set { .init(rawValue: 1 << 2) }
        public static var trailing: Set { .init(rawValue: 1 << 3) }
        public static var all: Set { [.top, .leading, .bottom, .trailing] }
    }
}

/// The handedness of a device.
public enum Chirality: Equatable, Hashable, Sendable { case left, right }

/// A device's interface orientation.
public struct InterfaceOrientation: CaseIterable, Equatable, Identifiable, Sendable {
    public let id: String
    private init(_ id: String) { self.id = id }
    public static var portrait: InterfaceOrientation { .init("portrait") }
    public static var portraitUpsideDown: InterfaceOrientation { .init("portraitUpsideDown") }
    public static var landscapeLeft: InterfaceOrientation { .init("landscapeLeft") }
    public static var landscapeRight: InterfaceOrientation { .init("landscapeRight") }
    public static var allCases: [InterfaceOrientation] {
        [.portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight]
    }
}

/// The bounds and visibility of a display.
public struct DisplayProxy: Equatable, Sendable {
    public var bounds: CGRect
    public var safeAreaInsets: EdgeInsets
    public var visibleRect: CGRect
    public init(bounds: CGRect = .zero, safeAreaInsets: EdgeInsets = EdgeInsets(), visibleRect: CGRect = .zero) {
        self.bounds = bounds
        self.safeAreaInsets = safeAreaInsets
        self.visibleRect = visibleRect
    }
}

/// A key identifying an alignment.
public struct AlignmentKey: Comparable, Equatable, Hashable, Sendable {
    let value: Int
    let guide: GuideKey?
    public init(_ value: Int = 0) {
        self.value = value
        guide = nil
    }
    init(guide: GuideKey) {
        value = 0
        self.guide = guide
    }
    public static func < (a: AlignmentKey, b: AlignmentKey) -> Bool { a.value < b.value }
    public static func == (a: AlignmentKey, b: AlignmentKey) -> Bool {
        if let g = a.guide, let h = b.guide { return g == h }
        return a.value == b.value
    }
    public func hash(into hasher: inout Hasher) {
        if let guide { hasher.combine(guide) } else { hasher.combine(value) }
    }
}

/// A device a preview is shown on.
public struct PreviewDevice: ExpressibleByExtendedGraphemeClusterLiteral, ExpressibleByStringLiteral,
    ExpressibleByUnicodeScalarLiteral, RawRepresentable, Equatable, Hashable, Sendable
{
    public typealias ExtendedGraphemeClusterLiteralType = String
    public typealias StringLiteralType = String
    public typealias UnicodeScalarLiteralType = String
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { rawValue = value }
    public init(unicodeScalarLiteral value: String) { rawValue = value }
    public init(extendedGraphemeClusterLiteral value: String) { rawValue = value }
}

/// A platform a preview can run on.
public enum PreviewPlatform: Equatable, Hashable, Sendable { case iOS, macOS, tvOS, watchOS }

/// A state that is created the first time it is read.
@propertyWrapper @MainActor public struct LazyState<Value>: _LinkedDynamicProperty {
    public enum Storage {
        case thunk(() -> Value)
        case value(Value)
    }
    final class Box {
        var thunk: () -> Value
        var cached: Value?
        init(_ thunk: @escaping () -> Value) { self.thunk = thunk }
        func value() -> Value {
            if let cached { return cached }
            let made = thunk()
            cached = made
            return made
        }
    }
    private let box: Box
    public init(initialValue: @autoclosure @escaping () -> Value) { box = Box(initialValue) }
    public init() where Value: ExpressibleByNilLiteral { box = Box { nil } }
    public var wrappedValue: Value {
        get { box.value() }
        set { box.cached = newValue }
    }
    public var projectedValue: Binding<Value> {
        Binding(get: { self.wrappedValue }, set: { self.box.cached = $0 })
    }
    func link(_ context: Context, name: String) {}
}

/// An object supplied by an ancestor view.
@propertyWrapper @MainActor public struct EnvironmentObject<ObjectType: ObservableObject>: _LinkedDynamicProperty {
    public struct Wrapper {}
    public init() {}
    public var wrappedValue: ObjectType { fatalError("EnvironmentObject has no object in this environment") }
    public var projectedValue: Wrapper { Wrapper() }
    func link(_ context: Context, name: String) {}
}

/// A modifier that changes nothing.
public struct EmptyModifier: ViewModifier, Sendable {
    public typealias Body = Never
    public static var identity: EmptyModifier { .init() }
    public init() {}
    @ViewBuilder public func body(content: Content) -> EmptyModifier.Body { fatalError("EmptyModifier draws no body") }
}

/// A coordinate space with a name of an app's own.
extension NamedCoordinateSpace {
    public init<T: Hashable>(named name: T) { self.init(name: String(describing: name)) }
    public var coordinateSpace: CoordinateSpace { _coordinateSpace }
    public var _coordinateSpace: CoordinateSpace { .named(AnyHashable(name ?? "scrollView")) }
    public static func scrollView(axis: Axis) -> NamedCoordinateSpace { .scrollView }
}
public struct GlobalCoordinateSpace: CoordinateSpaceProtocol, Sendable {
    public init() {}
    public var coordinateSpace: CoordinateSpace { .global }
    public var _coordinateSpace: CoordinateSpace { .global }
}
public struct LocalCoordinateSpace: CoordinateSpaceProtocol, Sendable {
    public init() {}
    public var coordinateSpace: CoordinateSpace { .local }
    public var _coordinateSpace: CoordinateSpace { .local }
}
extension CoordinateSpaceProtocol {
    public var coordinateSpace: CoordinateSpace { _coordinateSpace }
}
extension CoordinateSpaceProtocol where Self == GlobalCoordinateSpace {
    public static var global: GlobalCoordinateSpace { GlobalCoordinateSpace() }
}
extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace {
    public static var local: LocalCoordinateSpace { LocalCoordinateSpace() }
}
extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    public static var scrollView: NamedCoordinateSpace { .scrollView }
    public static func named<T: Hashable>(_ name: T) -> NamedCoordinateSpace { NamedCoordinateSpace() }
}

/// A key an app declares for a value of a view's container.
public protocol ContainerValueKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

/// The values a container passes to its subviews.
public struct ContainerValues {
    var values: [ObjectIdentifier: Any] = [:]
    var tagValue: AnyHashable?
    public subscript<T: ContainerValueKey>(key: T.Type) -> T.Value {
        get { values[ObjectIdentifier(key)] as? T.Value ?? T.defaultValue }
        set { values[ObjectIdentifier(key)] = newValue }
    }
    public func hasTag<T: Hashable>(_ tag: T) -> Bool {
        tagValue == AnyHashable(tag)
    }
    public func tag<T: Hashable>(for type: T.Type) -> T? {
        tagValue?.base as? T
    }
}

/// A region a window reserves around its content.
public struct ReservedRegion: Equatable, Hashable, Identifiable, Sendable, CustomStringConvertible,
    CustomDebugStringConvertible, CustomReflectable
{
    public struct ID: Equatable, Hashable, Sendable, CustomStringConvertible, CustomDebugStringConvertible,
        CustomReflectable
    {
        let value: Int
        public init(value: Int = 0) { self.value = value }
        public var description: String { "ReservedRegion.ID(\(value))" }
        public var debugDescription: String { description }
        public var customMirror: Mirror { Mirror(self, children: [:]) }
    }
    public struct Kind: Equatable, Hashable, Sendable, CustomStringConvertible, CustomDebugStringConvertible,
        CustomReflectable
    {
        public let value: String
        public init(_ value: String) { self.value = value }
        static var allCases: [Kind] { [] }
        public static var occlusion: Kind { Kind("occlusion") }
        public static var division: Kind { Kind("division") }
        public var description: String { value }
        public var debugDescription: String { value }
        public var customMirror: Mirror { Mirror(self, children: [:]) }
    }
    public struct QueryOptions: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static var all: QueryOptions { .init(rawValue: 1 << 0) }
    }
    public var id = ID()
    public var kind = Kind("region")
    public var frame: CGRect = .zero
    public var margins = EdgeInsets()
    public var isActive = true
    public var description: String { "ReservedRegion" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
    public init() {}
    public static func == (a: ReservedRegion, b: ReservedRegion) -> Bool {
        a.id == b.id && a.kind == b.kind && a.frame == b.frame && a.margins == b.margins && a.isActive == b.isActive
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(kind)
        hasher.combine(frame.origin.x)
        hasher.combine(frame.origin.y)
        hasher.combine(frame.width)
        hasher.combine(frame.height)
        hasher.combine(isActive)
    }
}

/// A guide for content margins inside a container.
public struct ContentMarginGuide: Sendable { public init() {} }

extension GeometryProxy {
    public var safeAreaInsets: EdgeInsets { EdgeInsets() }
    public var containerCornerInsets: RectangleCornerInsets { RectangleCornerInsets() }
    public var concentricCornerRadii: RectangleCornerRadii? { nil }
    public func bounds(of space: NamedCoordinateSpace) -> CGRect? { nil }
    public func concentricCornerRadii(in rect: CGRect) -> RectangleCornerRadii? { nil }
    public func contentMargins(for guide: ContentMarginGuide, edges: Edge.Set = .all) -> EdgeInsets { EdgeInsets() }
    public func reservedRegions(
        kind: ReservedRegion.Kind, options: ReservedRegion.QueryOptions = .init(),
        layoutDirectionBehavior: LayoutDirectionBehavior = .fixed
    ) -> [ReservedRegion] {
        []
    }
    public subscript<T>(_ anchor: Anchor<T>) -> T { fatalError("GeometryProxy has no anchor value") }
}
