import Combine
import DeveloperToolsSupport
import Foundation
import Observation
import OoidgetAppKit
import OoidgetCoreGraphics

extension Anchor.Source where Value == CGPoint {
    public static func unitPoint(_ point: UnitPoint) -> Anchor<CGPoint>.Source {
        Anchor<CGPoint>.Source(.point)
    }
}
extension AnyView {
    public init<T: View>(erasing view: T) { self.init(view) }
}
extension DebugReplaceableView {
    public init<T: View>(erasing view: T) {}
}
extension Bindable where Value: Identifiable {
    public typealias ID = Value.ID
}
extension CGPoint: Animatable {
    public typealias AnimatableData = AnimatablePair<CGFloat, CGFloat>
    public var animatableData: AnimatableData {
        get { AnimatablePair(x, y) }
        set {
            x = newValue.first
            y = newValue.second
        }
    }
}
extension CGRect: Animatable {
    public typealias AnimatableData = AnimatablePair<CGPoint.AnimatableData, CGSize.AnimatableData>
    public var animatableData: AnimatableData {
        get {
            AnimatablePair(origin.animatableData, size.animatableData)
        }
        set {
            origin.animatableData = newValue.first
            size.animatableData = newValue.second
        }
    }
}
extension ContentMode: CaseIterable {
    public typealias AllCases = [ContentMode]
    public static var allCases: [ContentMode] { [.fit, .fill] }
}
extension Visibility: CaseIterable {
    public typealias AllCases = [Visibility]
    public static var allCases: [Visibility] { [.automatic, .visible, .hidden] }
}
extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    public static func scrollView(axis: Axis) -> NamedCoordinateSpace { .scrollView }
}
extension Edge.Set {
    public init(_ edge: Edge) {
        if edge == .top {
            self = .top
        } else if edge == .leading {
            self = .leading
        } else if edge == .bottom {
            self = .bottom
        } else {
            self = .trailing
        }
    }
}
extension HorizontalDirection.Set {
    public init(_ direction: HorizontalDirection) {
        switch direction {
        case .leading: self = .leading
        case .trailing: self = .trailing
        }
    }
}
extension VerticalDirection.Set {
    public init(_ direction: VerticalDirection) {
        switch direction {
        case .down: self = .down
        case .up: self = .up
        }
    }
}
extension FrameResizeDirection.Set {
    public init(_ direction: FrameResizeDirection) {
        switch direction {
        case .inward: self = .inward
        case .outward: self = .outward
        }
    }
}
extension EnvironmentObject.Wrapper {
    @MainActor
    public subscript<U>(
        dynamicMember keyPath: ReferenceWritableKeyPath<ObjectType, U>
    ) -> Binding<U> {
        Binding(
            get: { fatalError("EnvironmentObject has no object in this environment") },
            set: { _ in })
    }
}
extension ForEach where Data == ForEachSubviewCollection<Content>, ID == Subview.ID, Content: View {
    public init<T: View>(_ subviews: T, content: @escaping (Subview) -> Content) {
        self.init(ForEachSubviewCollection<Content>(), id: \.id, content: content)
    }
    public init<T: View>(subviews view: T, @ViewBuilder content: @escaping (Subview) -> Content) {
        _ = view
        self.init(ForEachSubviewCollection<Content>(), id: \.id, content: content)
    }
}
extension GridItem.Size {
    public static func == (a: GridItem.Size, b: GridItem.Size) -> Bool {
        switch (a, b) {
        case (.fixed(let x), .fixed(let y)): return x == y
        case (.flexible(let x0, let x1), .flexible(let y0, let y1)): return x0 == y0 && x1 == y1
        case (.adaptive(let x0, let x1), .adaptive(let y0, let y1)): return x0 == y0 && x1 == y1
        default: return false
        }
    }
}
extension GridItem {
    public static func == (a: GridItem, b: GridItem) -> Bool {
        a.size == b.size && a.spacing == b.spacing && a.alignment == b.alignment
    }
}
extension HStackLayout { public typealias AnimatableData = EmptyAnimatableData }
extension VStackLayout { public typealias AnimatableData = EmptyAnimatableData }
extension ZStackLayout { public typealias AnimatableData = EmptyAnimatableData }
extension GridLayout {
    public typealias AnimatableData = EmptyAnimatableData
    public typealias Body = Never
}
extension AnyLayout {
    public typealias AnimatableData = EmptyAnimatableData
    public var animatableData: AnimatableData {
        get { EmptyAnimatableData() }
        set {}
    }
}
extension GeometryReader {
    public var content: (GeometryProxy) -> Content {
        get { self._content }
        set { self._content = newValue }
    }
}
extension LayoutSubview {
    public var containerValues: ContainerValues {
        get { ContainerValues() }
        set {}
    }
}
extension LimitedAvailabilityConfiguration {
    public typealias Body = Never
}
extension ModifiedContent: DynamicViewContent where Content: DynamicViewContent, Modifier: ViewModifier {
    public typealias Data = Content.Data
    public var data: Content.Data { content.data }
}
extension ModifiedContent where Content: Equatable, Modifier: Equatable {
    public static func == (a: ModifiedContent<Content, Modifier>, b: ModifiedContent<Content, Modifier>) -> Bool {
        a.content == b.content && a.modifier == b.modifier
    }
}
extension Never: ShapeStyle {
    public typealias Resolved = Never
    public var _color: Color { fatalError("Never has no style") }
}
extension NSDirectionalEdgeInsets {
    public init(_ insets: EdgeInsets) {
        self.init(top: insets.top, leading: insets.leading, bottom: insets.bottom, trailing: insets.trailing)
    }
}
extension ReservedRegion.QueryOptions {
    public static var includeInactive: ReservedRegion.QueryOptions { .init(rawValue: 1 << 1) }
}
extension Spacer {
    public var minLength: CGFloat? {
        get { _minLength }
        set { _minLength = newValue }
    }
}
extension Subview {
    public enum ContainerSizingOptions: Sendable {
        case variable
        case uniform(Axis.Set)
    }
}
extension SubviewsCollection {
    public func index(after i: Int) -> Int { i + 1 }
    public func index(before i: Int) -> Int { i - 1 }
}
extension VerticalAlignment {
    public func combineExplicit<T: Sequence>(_ values: T) -> CGFloat? where T.Element == CGFloat? {
        let said = values.compactMap { $0 }
        return said.isEmpty ? nil : said.reduce(0, +) / CGFloat(said.count)
    }
}
extension Scene {
    public func environment<T: AnyObject & Observable>(_ object: T?) -> some Scene { self }
    public func environment<T>(_ keyPath: WritableKeyPath<EnvironmentValues, T>, _ value: T) -> some Scene { self }
    public func environmentObject<T: ObservableObject>(_ object: T) -> some Scene { self }
    public func onChange<T: Equatable>(of value: T, initial: Bool = false, _ action: @escaping (T, T) -> Void)
        -> some Scene
    {
        self
    }
    public func onChange<T: Equatable>(of value: T, initial: Bool = false, _ action: @escaping () -> Void)
        -> some Scene
    {
        self
    }
    public func onChange<T: Equatable>(of value: T, perform action: @escaping (T) -> Void) -> some Scene { self }
}
extension View {
    public func task<T: Equatable>(
        id: T, name: String? = nil, priority: TaskPriority = .userInitiated, file: String = #fileID,
        line: Int = #line, _ action: @escaping () async -> Void
    ) -> some View {
        taskWithID(id: id, priority: priority) { await action() }
    }
    public func task<T: Equatable>(
        id: T, name: String? = nil, executorPreference taskExecutor: TaskExecutor,
        priority: TaskPriority = .userInitiated, file: String = #fileID, line: Int = #line,
        _ action: @escaping () async -> Void
    ) -> some View {
        taskWithID(id: id, priority: priority) { await action() }
    }
}

extension Preview {
    @MainActor public init(
        _ name: String? = nil, traits: PreviewTrait<Preview.ViewTraits>...,
        body: @escaping @MainActor () -> any View
    ) {
        self.init()
    }
    @MainActor public init<T>(
        _ name: String? = nil, traits: PreviewTrait<Preview.ViewTraits>...,
        arguments: [T], body: @escaping @MainActor (T) -> any View
    ) {
        self.init()
    }
}
extension PreviewTrait where T == Preview.ViewTraits {
    @MainActor public static func modifier<M: PreviewModifier>(_ modifier: M) -> PreviewTrait<T> {
        _ = modifier
        return PreviewTrait<T>()
    }
}
