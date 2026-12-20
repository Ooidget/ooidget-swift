import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

extension ContentMarginGuide {
    public static var container: ContentMarginGuide { ContentMarginGuide() }
}
extension ScrollGeometry {
    public var debugDescription: String { "ScrollGeometry" }
}
extension ScrollPhase {
    public var debugDescription: String { String(describing: self) }
}
public struct ScrollInputKind: Equatable, Sendable {
    let value: Int
    public init() { value = 0 }
    public static let direct = ScrollInputKind()
    public static func == (a: ScrollInputKind, b: ScrollInputKind) -> Bool { a.value == b.value }
}
extension ScrollPhaseChangeContext {
    public var velocity: CGVector? { nil }
}
extension ScrollPosition {
    public var viewID: (any Hashable & Sendable)? {
        get { nil }
        set { viewIDValue = newValue.map { AnyHashable($0) } }
    }
}

public protocol ScrollTargetBehavior {
    typealias TargetContext = ScrollTargetBehaviorContext
    typealias Properties = ScrollTargetBehaviorProperties
    typealias PropertiesContext = ScrollTargetBehaviorPropertiesContext
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext)
    func properties(context: PropertiesContext) -> Properties
}
extension ScrollTargetBehavior {
    public func properties(context: PropertiesContext) -> Properties { Properties() }
}
public struct AnyScrollTargetBehavior: ScrollTargetBehavior {
    public typealias TargetContext = ScrollTargetBehaviorContext
    public typealias Properties = ScrollTargetBehaviorProperties
    public typealias PropertiesContext = ScrollTargetBehaviorPropertiesContext
    public var base: any ScrollTargetBehavior
    public init<T: ScrollTargetBehavior>(_ behavior: T) { base = behavior }
    public func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        base.updateTarget(&target, context: context)
    }
    public func properties(context: PropertiesContext) -> Properties { base.properties(context: context) }
}
extension ScrollTargetBehavior where Self == AnyScrollTargetBehavior {
    public static func any<T: ScrollTargetBehavior>(_ behavior: T) -> AnyScrollTargetBehavior {
        AnyScrollTargetBehavior(behavior)
    }
}
public struct PagingScrollTargetBehavior: ScrollTargetBehavior {
    public typealias TargetContext = ScrollTargetBehaviorContext
    public typealias Properties = ScrollTargetBehaviorProperties
    public typealias PropertiesContext = ScrollTargetBehaviorPropertiesContext
    public init() {}
    public func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {}
    public func properties(context: PropertiesContext) -> Properties { Properties() }
}
extension ScrollTargetBehavior where Self == PagingScrollTargetBehavior {
    public static var paging: PagingScrollTargetBehavior { .init() }
}
public struct ViewAlignedScrollTargetBehavior: ScrollTargetBehavior {
    public typealias TargetContext = ScrollTargetBehaviorContext
    public typealias Properties = ScrollTargetBehaviorProperties
    public typealias PropertiesContext = ScrollTargetBehaviorPropertiesContext
    public struct LimitBehavior: Equatable, Hashable, Sendable {
        let value: Int
        public static var automatic: LimitBehavior { .init(value: 0) }
        public static var always: LimitBehavior { .init(value: 1) }
        public static var alwaysByOne: LimitBehavior { .init(value: 2) }
        public static var alwaysByFew: LimitBehavior { .init(value: 3) }
        public static var never: LimitBehavior { .init(value: 4) }
    }
    public var limitBehavior: LimitBehavior
    public var anchor: UnitPoint?
    public init(anchor: UnitPoint?) {
        limitBehavior = .automatic
        self.anchor = anchor
    }
    public init(limitBehavior: LimitBehavior, anchor: UnitPoint? = nil) {
        self.limitBehavior = limitBehavior
        self.anchor = anchor
    }
    public init(limitBehavior: LimitBehavior = .automatic) {
        self.limitBehavior = limitBehavior
        anchor = nil
    }
    public func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {}
    public func properties(context: PropertiesContext) -> Properties { Properties() }
}
extension ScrollTargetBehavior where Self == ViewAlignedScrollTargetBehavior {
    public static var viewAligned: ViewAlignedScrollTargetBehavior { .init() }
    public static func viewAligned(anchor: UnitPoint? = nil) -> ViewAlignedScrollTargetBehavior {
        .init(anchor: anchor)
    }
    public static func viewAligned(limitBehavior: ViewAlignedScrollTargetBehavior.LimitBehavior)
        -> ViewAlignedScrollTargetBehavior
    {
        .init(limitBehavior: limitBehavior)
    }
    public static func viewAligned(
        limitBehavior: ViewAlignedScrollTargetBehavior.LimitBehavior, anchor: UnitPoint? = nil
    ) -> ViewAlignedScrollTargetBehavior {
        .init(limitBehavior: limitBehavior, anchor: anchor)
    }
}

extension View {
    public func contentMargins(
        for guide: ContentMarginGuide, edges: Edge.Set = .all, alignment: Alignment? = nil
    ) -> some View {
        self
    }
    public func edgesIgnoringSafeArea(_ edges: Edge.Set) -> some View { self }
    public func ignoresSafeArea(
        _ regions: SafeAreaRegions = .all, edges: Edge.Set = .all, alignment: Alignment? = nil
    ) -> some View {
        self
    }
    public func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { self }
    public func onScrollTargetVisibilityChange<T: Hashable>(
        idType: T.Type, threshold: Double = 0.5, _ action: @escaping ([T]) -> Void
    ) -> some View {
        self
    }
    public func onScrollVisibilityChange(
        threshold: Double = 0.5, _ action: @escaping (Bool) -> Void
    ) -> some View {
        self
    }
    public func refreshable(action: @escaping () async -> Void) -> some View { self }
    public func safeAreaPadding(_ length: CGFloat) -> some View { self }
    public func safeAreaPadding(_ insets: EdgeInsets) -> some View { self }
    public func safeAreaPadding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { self }
    public func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.horizontal, .vertical])
        -> some View
    {
        self
    }
    public func scrollClipDisabled(_ disabled: Bool = true) -> some View { self }
    public func scrollDisabled(_ disabled: Bool) -> some View { self }
    public func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View { self }
    public func scrollIndicators(_ visibility: ScrollIndicatorVisibility, axes: Axis.Set = [.horizontal, .vertical])
        -> some View
    {
        self
    }
    public func scrollIndicatorsFlash(onAppear: Bool) -> some View { self }
    public func scrollIndicatorsFlash<T: Equatable>(trigger: T) -> some View { self }
    public func scrollInputBehavior(_ behavior: ScrollInputBehavior, for kind: ScrollInputKind) -> some View { self }
    public func scrollPosition(_ position: Binding<ScrollPosition>, anchor: UnitPoint? = nil) -> some View { self }
    public func scrollPosition<T: Hashable>(
        id: Binding<T?>, anchor: UnitPoint? = nil
    ) -> some View {
        self
    }
    public func scrollTargetBehavior<S: ScrollTargetBehavior>(_ behavior: S) -> some View { self }
    public func scrollTargetLayout(isEnabled: Bool = true) -> some View { self }
    public func scrollTransition<T: VisualEffect>(
        _ configuration: ScrollTransitionConfiguration = .interactive, axis: Axis? = nil,
        transition: @escaping (EmptyVisualEffect, ScrollTransitionPhase) -> T
    ) -> some View {
        self
    }
    public func scrollTransition<T: VisualEffect>(
        topLeading: ScrollTransitionConfiguration, bottomTrailing: ScrollTransitionConfiguration,
        axis: Axis? = nil, transition: @escaping (EmptyVisualEffect, ScrollTransitionPhase) -> T
    ) -> some View {
        self
    }
}
