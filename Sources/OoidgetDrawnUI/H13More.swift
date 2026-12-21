import CoreData
import Foundation
import OoidgetAppKit

// MARK: Compositor content

public struct AnyCompositorContent: CompositorContent {
    public typealias Body = Never
    let install: () -> Void
    public init<T: CompositorContent>(erasing content: T) { install = {} }
    public init<T: CompositorContent>(_ content: T) { install = {} }
    public var body: Never { fatalError("compositor content is drawn by a visionOS compositor") }
}
public struct _LimitedAvailabilityCompositorContent: CompositorContent {
    public typealias Body = Never
    public init() {}
    public var body: Never { fatalError("compositor content is drawn by a visionOS compositor") }
}
extension _ConditionalContent: CompositorContent
where First: CompositorContent, Second: CompositorContent {
    public typealias Body = Never
    public var body: Never { fatalError("compositor content is drawn by a visionOS compositor") }
}
extension CompositorContentBuilder {
    public static func buildEither<F: CompositorContent>(first component: _LimitedAvailabilityCompositorContent)
        -> _ConditionalContent<_LimitedAvailabilityCompositorContent, F>
    {
        _ConditionalContent(branch: .first(component))
    }
    public static func buildEither<F: CompositorContent>(
        first component: _ConditionalContent<
            _LimitedAvailabilityCompositorContent, _LimitedAvailabilityCompositorContent
        >
    ) -> _ConditionalContent<_LimitedAvailabilityCompositorContent, F> {
        _ConditionalContent(branch: .first(_LimitedAvailabilityCompositorContent()))
    }
    public static func buildEither<F: CompositorContent>(second component: F)
        -> _ConditionalContent<_LimitedAvailabilityCompositorContent, F>
    {
        _ConditionalContent(branch: .second(component))
    }
    public static func buildLimitedAvailability<T: CompositorContent>(_ content: T)
        -> _LimitedAvailabilityCompositorContent
    {
        _LimitedAvailabilityCompositorContent()
    }
    public static func buildLimitedAvailability(_ content: _LimitedAvailabilityCompositorContent)
        -> _LimitedAvailabilityCompositorContent
    {
        content
    }
}
extension CompositorContent {
    public func contentCaptureProtected(_ protected: Bool = true) -> some CompositorContent { self }
    public func onAppear(perform action: (() -> Void)? = nil) -> some CompositorContent { self }
    public func onDisappear(perform action: (() -> Void)? = nil) -> some CompositorContent { self }
    public func onChange<V: Equatable>(
        of value: V, initial: Bool = false, _ action: @escaping (V, V) -> Void
    ) -> some CompositorContent {
        self
    }
    public func onChange<V: Equatable>(
        of value: V, initial: Bool = false, _ action: @escaping () -> Void
    ) -> some CompositorContent {
        self
    }
    public func onImmersionChange(
        initial: Bool = true, _ action: @escaping (ImmersionChangeContext, ImmersionChangeContext) -> Void
    ) -> some CompositorContent {
        self
    }
    public func onWorldRecenter(action: @escaping () -> Void) -> some CompositorContent { self }
    public func onWorldRecenter(action: @escaping (WorldRecenterPhase) -> Void) -> some CompositorContent { self }
    public func persistentSystemOverlays(_ visibility: Visibility) -> some CompositorContent { self }
    public func preferredSurroundingsEffect(_ effect: SurroundingsEffect?) -> some CompositorContent { self }
    public func upperLimbVisibility(_ visibility: Visibility) -> some CompositorContent { self }
}

public enum WorldRecenterPhase: Equatable, Hashable, Sendable { case began, ended }

// MARK: Remote immersive space

@MainActor public struct RemoteImmersiveSpace<Content: ImmersiveSpaceContent, Data: Codable & Hashable>: Scene {
    public typealias Body = _SceneList
    public var body: _SceneList { _SceneList(scenes: []) }
    public init<C: CompositorContent>(
        @CompositorContentBuilder content: @escaping () -> C
    ) where Content == CompositorContentBuilder.Content<C>, Data == Never {
        _ = content()
    }
    public init<C: CompositorContent>(
        id: String, @CompositorContentBuilder content: @escaping () -> C
    ) where Content == CompositorContentBuilder.Content<C>, Data == Never {
        _ = content()
    }
    public init<C: CompositorContent>(
        id: String, for type: Data.Type,
        @CompositorContentBuilder content: @escaping (Binding<Data?>) -> C
    ) where Content == CompositorContentBuilder.Content<C> {
        _ = content(.constant(nil))
    }
    public init<C: CompositorContent>(
        for type: Data.Type, @CompositorContentBuilder content: @escaping (Binding<Data?>) -> C
    ) where Content == CompositorContentBuilder.Content<C> {
        _ = content(.constant(nil))
    }
    public init<C: CompositorContent>(
        id: String, for type: Data.Type = Data.self,
        @CompositorContentBuilder content: @escaping (Binding<Data>) -> C, defaultValue: @escaping () -> Data
    ) where Content == CompositorContentBuilder.Content<C> {
        _ = content(.constant(defaultValue()))
    }
    public init<C: CompositorContent>(
        for type: Data.Type = Data.self,
        @CompositorContentBuilder content: @escaping (Binding<Data>) -> C, defaultValue: @escaping () -> Data
    ) where Content == CompositorContentBuilder.Content<C> {
        _ = content(.constant(defaultValue()))
    }
}

// MARK: Widgets and controls

@MainActor public protocol Widget {
    associatedtype Body: Widget
    @ViewBuilder var body: Body { get }
    init()
}
extension Widget where Body == Never {
    public var body: Never { fatalError("widgets are drawn by the system") }
}
@MainActor public protocol WidgetBundle {
    associatedtype Body: Widget
    @ViewBuilder var body: Body { get }
    init()
}
@MainActor public protocol WidgetConfiguration {
    associatedtype Body: WidgetConfiguration
    var body: Body { get }
}
extension WidgetConfiguration where Body == Never {
    public var body: Never { fatalError("widgets are drawn by the system") }
}
extension WidgetConfiguration {
    public func backgroundTask<T, U>(
        _ task: BackgroundTask<T, U>, action: @escaping (T) async -> U
    ) -> some WidgetConfiguration {
        self
    }
}
@MainActor public protocol ControlWidgetConfiguration {
    associatedtype Body: ControlWidgetConfiguration
    var body: Body { get }
}
extension ControlWidgetConfiguration where Body == Never {
    public var body: Never { fatalError("control widgets are drawn by the system") }
}
@MainActor public protocol ControlWidgetTemplate {
    associatedtype Body: ControlWidgetTemplate
    var body: Body { get }
}
extension ControlWidgetTemplate where Body == Never {
    public var body: Never { fatalError("control widgets are drawn by the system") }
}
@MainActor public protocol ControlWidget {
    associatedtype Body: ControlWidget
    var body: Body { get }
    init()
}
extension ControlWidget where Body == Never {
    public var body: Never { fatalError("control widgets are drawn by the system") }
}

extension Never {
    public init() { fatalError("Never has no instances") }
}
extension Never: Widget {}
extension Never: WidgetBundle {}
extension Never: WidgetConfiguration {}
extension Never: ControlWidget {}
extension Never: ControlWidgetConfiguration {}
extension Never: ControlWidgetTemplate {}

public struct EmptyWidgetConfiguration: WidgetConfiguration {
    public typealias Body = Never
    public init() {}
    public var body: Never { fatalError("widgets are drawn by the system") }
}
public struct EmptyControlWidgetConfiguration: ControlWidgetConfiguration {
    public typealias Body = Never
    public init() {}
    public var body: Never { fatalError("control widgets are drawn by the system") }
}
public struct EmptyControlWidgetTemplate: ControlWidgetTemplate {
    public typealias Body = Never
    public init() {}
    public var body: Never { fatalError("control widgets are drawn by the system") }
}

@resultBuilder public struct ControlWidgetConfigurationBuilder {
    public static func buildBlock<T: ControlWidgetConfiguration>(_ content: T) -> some ControlWidgetConfiguration {
        content
    }
    public static func buildExpression<T: ControlWidgetConfiguration>(_ content: T) -> T { content }
}
@resultBuilder public struct ControlWidgetTemplateBuilder {
    public static func buildBlock<T: ControlWidgetTemplate>(_ content: T) -> some ControlWidgetTemplate { content }
    public static func buildExpression<T: ControlWidgetTemplate>(_ content: T) -> T { content }
}
public protocol _LimitedAvailabilityWidgetMarker {}
@resultBuilder public struct WidgetBundleBuilder {
    public static func buildBlock() -> some Widget { EmptyWidget() }
    public static func buildBlock<T: Widget>(_ content: T) -> some Widget { content }
    public static func buildBlock<each T: Widget>(_ content: repeat each T) -> some Widget { EmptyWidget() }
    public static func buildExpression<T: Widget>(_ content: T) -> T { content }
    public static func buildExpression<T: ControlWidget>(_ content: T) -> some Widget { EmptyWidget() }
    public static func buildOptional(_ content: (Widget & _LimitedAvailabilityWidgetMarker)?) -> some Widget {
        EmptyWidget()
    }
    public static func buildLimitedAvailability(_ content: some Widget) -> Widget & _LimitedAvailabilityWidgetMarker {
        EmptyWidget()
    }
    public static func buildLimitedAvailability<T: ControlWidget>(_ content: T) -> Widget
        & _LimitedAvailabilityWidgetMarker
    {
        EmptyWidget()
    }
}
struct EmptyWidget: Widget, _LimitedAvailabilityWidgetMarker {
    typealias Body = Never
    nonisolated init() {}
    var body: Never { fatalError("widgets are drawn by the system") }
}

// MARK: Core Data fetches

public struct FetchedResults<Result: NSFetchRequestResult>: RandomAccessCollection {
    public typealias Element = Result
    public typealias Index = Int
    public typealias Indices = Range<Int>
    public typealias Iterator = IndexingIterator<FetchedResults<Result>>
    public typealias SubSequence = Slice<FetchedResults<Result>>
    public var nsSortDescriptors: [NSSortDescriptor] = []
    public var nsPredicate: NSPredicate?
    public var sortDescriptors: [SortDescriptor<Result>] {
        get { [] }
        set {}
    }
    public init() {}
    public var startIndex: Int { 0 }
    public var endIndex: Int { 0 }
    public subscript(position: Int) -> Result { fatalError("no fetched results") }
}

@propertyWrapper @MainActor public struct FetchRequest<Result: NSFetchRequestResult>: DynamicProperty {
    public struct Configuration {
        public var nsSortDescriptors: [NSSortDescriptor] = []
        public var nsPredicate: NSPredicate?
        public var sortDescriptors: [SortDescriptor<Result>] = []
        public init() {}
    }
    public init() {}
    public var wrappedValue: FetchedResults<Result> { FetchedResults() }
    public var projectedValue: Binding<Configuration> { .constant(Configuration()) }
    public mutating func update() {}
    public init(
        entity: NSEntityDescription, sortDescriptors: [NSSortDescriptor], predicate: NSPredicate? = nil,
        animation: Animation? = nil
    ) {}
    public init(fetchRequest: NSFetchRequest<Result>, animation: Animation? = nil) {}
    public init(fetchRequest: NSFetchRequest<Result>, transaction: Transaction) {}
}
extension FetchRequest where Result: NSManagedObject {
    public init(sortDescriptors: [NSSortDescriptor], predicate: NSPredicate? = nil, animation: Animation? = nil) {}
    @_disfavoredOverload public init(
        sortDescriptors: [SortDescriptor<Result>], predicate: NSPredicate? = nil, animation: Animation? = nil
    ) {}
}

public struct SectionedFetchResults<SectionIdentifier: Hashable, Result: NSFetchRequestResult>:
    RandomAccessCollection
{
    public struct Section: RandomAccessCollection, Identifiable {
        public typealias Element = Result
        public typealias Index = Int
        public typealias Indices = Range<Int>
        public typealias Iterator = IndexingIterator<SectionedFetchResults<SectionIdentifier, Result>.Section>
        public typealias SubSequence = Slice<SectionedFetchResults<SectionIdentifier, Result>.Section>
        public typealias ID = SectionIdentifier
        public var id: SectionIdentifier
        public init(id: SectionIdentifier) { self.id = id }
        public var startIndex: Int { 0 }
        public var endIndex: Int { 0 }
        public subscript(position: Int) -> Result { fatalError("no fetched results") }
    }
    public typealias Element = Section
    public typealias Index = Int
    public typealias Indices = Range<Int>
    public typealias Iterator = IndexingIterator<SectionedFetchResults<SectionIdentifier, Result>>
    public typealias SubSequence = Slice<SectionedFetchResults<SectionIdentifier, Result>>
    public var nsSortDescriptors: [NSSortDescriptor] = []
    public var nsPredicate: NSPredicate?
    public var sectionIdentifier: KeyPath<Result, SectionIdentifier> {
        get { fatalError("no section identifier") }
        set {}
    }
    public init() {}
    public var startIndex: Int { 0 }
    public var endIndex: Int { 0 }
    public subscript(position: Int) -> Section { fatalError("no fetched results") }
    public var sortDescriptors: [SortDescriptor<Result>] {
        get { [] }
        set {}
    }
}

@propertyWrapper @MainActor
public struct SectionedFetchRequest<SectionIdentifier: Hashable, Result: NSFetchRequestResult>: DynamicProperty {
    public struct Configuration {
        public var nsSortDescriptors: [NSSortDescriptor] = []
        public var nsPredicate: NSPredicate?
        public var sortDescriptors: [SortDescriptor<Result>] = []
        public var sectionIdentifier: KeyPath<Result, SectionIdentifier> {
            get { fatalError("no section identifier") }
            set {}
        }
        public init() {}
    }
    public init() {}
    public var wrappedValue: SectionedFetchResults<SectionIdentifier, Result> { SectionedFetchResults() }
    public var projectedValue: Binding<Configuration> { .constant(Configuration()) }
    public func update() {}
    public init(
        entity: NSEntityDescription, sectionIdentifier: KeyPath<Result, SectionIdentifier>,
        sortDescriptors: [NSSortDescriptor], predicate: NSPredicate? = nil, animation: Animation? = nil
    ) {}
    public init(
        fetchRequest: NSFetchRequest<Result>, sectionIdentifier: KeyPath<Result, SectionIdentifier>,
        animation: Animation? = nil
    ) {}
    public init(
        fetchRequest: NSFetchRequest<Result>, sectionIdentifier: KeyPath<Result, SectionIdentifier>,
        transaction: Transaction
    ) {}
}
extension SectionedFetchRequest where Result: NSManagedObject {
    public init(
        sectionIdentifier: KeyPath<Result, SectionIdentifier>, sortDescriptors: [NSSortDescriptor],
        predicate: NSPredicate? = nil, animation: Animation? = nil
    ) {}
    @_disfavoredOverload public init(
        sectionIdentifier: KeyPath<Result, SectionIdentifier>, sortDescriptors: [SortDescriptor<Result>],
        predicate: NSPredicate? = nil, animation: Animation? = nil
    ) {}
}

// MARK: User activity and environment

extension NSUserActivity {
    public enum TypedPayloadError: Error, Equatable, Hashable {
        case invalidContent
        case encodingError
    }
    public func setTypedPayload<T: Codable>(_ payload: T) throws {
        do {
            userInfo = ["typedPayload": try JSONEncoder().encode(payload)]
        } catch {
            throw TypedPayloadError.encodingError
        }
    }
    public func typedPayload<T: Codable>(_ type: T.Type) throws -> T {
        guard let data = userInfo?["typedPayload"] as? Data else { throw TypedPayloadError.invalidContent }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw TypedPayloadError.invalidContent
        }
    }
}
extension EnvironmentValues {
    public var managedObjectContext: NSManagedObjectContext {
        get { NSManagedObjectContext() }
        set {}
    }
}
extension View {
    // swift-format-ignore
    public func onContinueUserActivity(
        _ activityType: String, perform action: @escaping (NSUserActivity) -> ()
    ) -> some View {
        self
    }
    // swift-format-ignore
    public func userActivity<T>(
        _ activityType: String, element: T?, _ update: @escaping (T, NSUserActivity) -> ()
    ) -> some View {
        self
    }
    // swift-format-ignore
    public func userActivity(
        _ activityType: String, isActive: Bool = true, _ update: @escaping (NSUserActivity) -> ()
    ) -> some View {
        self
    }
}
