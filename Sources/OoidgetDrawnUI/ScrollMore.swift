import Foundation
import OoidgetCoreGraphics

/// Where a view is as it passes through the scroll view's visible region.
public enum ScrollTransitionPhase: Equatable, Hashable, Sendable {
    case identity, topLeading, bottomTrailing
    public var value: Double {
        switch self {
        case .identity: 0
        case .topLeading: -1
        case .bottomTrailing: 1
        }
    }
    public var isIdentity: Bool { self == .identity }
}

/// How a scroll transition runs.
public struct ScrollTransitionConfiguration: Sendable {
    public struct Threshold: Sendable {
        let value: Double
        public static var centered: Threshold { .init(value: 0) }
        public static var hidden: Threshold { .init(value: 1) }
        public static var visible: Threshold { .init(value: 0.5) }
        public static func visible(_ value: Double) -> Threshold { .init(value: value) }
        public func inset(by amount: Double) -> Threshold { .init(value: value + amount) }
        public func interpolated(towards other: Threshold, amount: Double) -> Threshold {
            .init(value: value + (other.value - value) * amount)
        }
    }
    public static var animated: ScrollTransitionConfiguration { .init() }
    public static var identity: ScrollTransitionConfiguration { .init() }
    public static var interactive: ScrollTransitionConfiguration { .init() }
    public static func animated(_ animation: Animation = .default) -> ScrollTransitionConfiguration { .init() }
    public static func interactive(timingCurve: UnitCurve = .easeInOut) -> ScrollTransitionConfiguration { .init() }
    public func animation(_ animation: Animation) -> ScrollTransitionConfiguration { self }
    public func threshold(_ threshold: Threshold) -> ScrollTransitionConfiguration { self }
}

/// The parts of a safe area a view may cross.
public struct SafeAreaRegions: OptionSet, Sendable {
    public typealias RawValue = UInt
    public var rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static var container: SafeAreaRegions { .init(rawValue: 1 << 0) }
    public static var keyboard: SafeAreaRegions { .init(rawValue: 1 << 1) }
    public static var all: SafeAreaRegions { [.container, .keyboard] }
}

/// How scroll input is handled.
public struct ScrollInputBehavior: Equatable, Sendable {
    let value: Int
    public static var automatic: ScrollInputBehavior { .init(value: 0) }
    public static var enabled: ScrollInputBehavior { .init(value: 1) }
    public static var disabled: ScrollInputBehavior { .init(value: 2) }
}
public struct ScrollContentOffsetAdjustmentBehavior: Sendable {
    let value: Int
    public static var automatic: ScrollContentOffsetAdjustmentBehavior { .init(value: 0) }
    public static var disabled: ScrollContentOffsetAdjustmentBehavior { .init(value: 1) }
}
public struct ScrollTargetBehaviorProperties: Equatable, Sendable {
    public init() {}
}
public struct ScrollTargetBehaviorPropertiesContext {
    public var axes: Axis.Set = [.horizontal, .vertical]
    public var environment = EnvironmentValues()
    public init() {}
}

/// What a scroll target behaviour sees of its scroll view.
@dynamicMemberLookup public struct ScrollTargetBehaviorContext {
    public var axes: Axis.Set = [.horizontal, .vertical]
    public var containerSize: CGSize = .zero
    public var contentSize: CGSize = .zero
    public var originalTarget = ScrollTarget()
    public var velocity: CGVector = .zero
    let environment = EnvironmentValues()
    public init() {}
    public subscript<T>(dynamicMember keyPath: KeyPath<EnvironmentValues, T>) -> T {
        environment[keyPath: keyPath]
    }
}
/// A curve of animation progress over a unit interval.
public struct UnitCurve: Equatable, Hashable, Sendable {
    let value: Int
    public static var linear: UnitCurve { .init(value: 0) }
    public static var easeIn: UnitCurve { .init(value: 1) }
    public static var easeOut: UnitCurve { .init(value: 2) }
    public static var easeInOut: UnitCurve { .init(value: 3) }
    public func value(at progress: Double) -> Double { progress }
    public func velocity(at progress: Double) -> Double { 1 }
}

public struct ScrollTargetBehaviorPropertiesContext2: Sendable {}

/// A scroll position: an edge, a point, or a view's id.
public struct ScrollPosition: Equatable {
    public var edge: Edge?
    public var point: CGPoint?
    public var x: CGFloat?
    public var y: CGFloat?
    public var isPositionedByUser = true
    var viewIDValue: AnyHashable?
    public init() {}
    public init(id: some Hashable & Sendable, anchor: UnitPoint? = nil) {
        viewIDValue = AnyHashable(id)
    }
    public init(idType: (some Hashable & Sendable).Type = Never.self) {}
    public init(idType: (some Hashable & Sendable).Type = Never.self, edge: Edge) { self.edge = edge }
    public init(idType: (some Hashable & Sendable).Type = Never.self, point: CGPoint) { self.point = point }
    public init(idType: (some Hashable & Sendable).Type = Never.self, x: CGFloat) { self.x = x }
    public init(idType: (some Hashable & Sendable).Type = Never.self, x: CGFloat, y: CGFloat) {
        self.x = x
        self.y = y
    }
    public init(idType: (some Hashable & Sendable).Type = Never.self, y: CGFloat) { self.y = y }
    public mutating func scrollTo(edge: Edge) { self.edge = edge }
    public mutating func scrollTo(id: some Hashable & Sendable, anchor: UnitPoint? = nil) {
        viewIDValue = AnyHashable(id)
    }
    public mutating func scrollTo(point: CGPoint) { self.point = point }
    public mutating func scrollTo(x: CGFloat) { self.x = x }
    public mutating func scrollTo(x: CGFloat, y: CGFloat) {
        self.x = x
        self.y = y
    }
    public mutating func scrollTo(y: CGFloat) { self.y = y }
    public func viewID<T: Hashable>(type: T.Type) -> T? { viewIDValue?.base as? T }
    public static func == (a: ScrollPosition, b: ScrollPosition) -> Bool {
        a.edge == b.edge && a.point == b.point && a.x == b.x && a.y == b.y
            && a.viewIDValue == b.viewIDValue && a.isPositionedByUser == b.isPositionedByUser
    }
}
