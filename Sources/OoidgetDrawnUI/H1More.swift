import Combine
import Foundation
import OoidgetAppKit

public protocol EnvironmentalModifier: ViewModifier {
    associatedtype ResolvedModifier: ViewModifier
    func resolve(in environment: EnvironmentValues) -> ResolvedModifier
}

public typealias ContentBuilder = ViewBuilder
public typealias EmptyContent = EmptyView

extension ViewBuilder {
    public static func buildLimitedAvailability<T: View>(_ content: T) -> AnyView { AnyView(content) }
    @_disfavoredOverload public static func buildLimitedAvailability(_ content: any ToolbarContent)
        -> some ToolbarContent
    {
        TupleToolbarContent(parts: [content])
    }
    @_disfavoredOverload public static func buildLimitedAvailability(
        _ content: any CustomizableToolbarContent
    ) -> some CustomizableToolbarContent {
        TupleCustomizableToolbarContent(parts: [content])
    }
    @_disfavoredOverload public static func buildLimitedAvailability(_ content: any Commands) -> some Commands {
        _CommandList(commands: [content])
    }
    @_disfavoredOverload public static func buildBlock<each Content: ToolbarContent>(_ content: repeat each Content)
        -> some ToolbarContent
    {
        var parts: [any ToolbarContent] = []
        for part in repeat each content { parts.append(part) }
        return TupleToolbarContent(parts: parts)
    }
    @_disfavoredOverload public static func buildBlock<each Content: CustomizableToolbarContent>(
        _ content: repeat each Content
    ) -> some CustomizableToolbarContent {
        var parts: [any ToolbarContent] = []
        for part in repeat each content { parts.append(part) }
        return TupleCustomizableToolbarContent(parts: parts)
    }
    @_disfavoredOverload public static func buildBlock<each Content: Commands>(_ content: repeat each Content)
        -> some Commands
    {
        var commands: [any Commands] = []
        for part in repeat each content { commands.append(part) }
        return _CommandList(commands: commands)
    }
    @_disfavoredOverload public static func buildBlock<each Content: AccessibilityRotorContent>(
        _ content: repeat each Content
    ) -> some AccessibilityRotorContent {
        TupleContent((repeat each content))
    }
    @_disfavoredOverload public static func buildIf<Content: AccessibilityRotorContent>(_ content: Content?)
        -> some AccessibilityRotorContent
    {
        AccessibilityOptionalRotorContent(content: content)
    }
}

struct AccessibilityOptionalRotorContent<Content: AccessibilityRotorContent>: AccessibilityRotorContent {
    let content: Content?
    typealias Body = Never
    var body: Never { fatalError("Accessibility rotor content is drawn by the adapter") }
}

public struct IndexedIdentifierCollection<Base: Collection, ID: Hashable>: Collection {
    public struct Element {
        let baseElement: Base.Element
        let id: ID
        let index: Base.Index
    }
    public typealias Index = Base.Index
    public typealias Indices = DefaultIndices<IndexedIdentifierCollection<Base, ID>>
    public typealias Iterator = IndexingIterator<IndexedIdentifierCollection<Base, ID>>
    public typealias SubSequence = Slice<IndexedIdentifierCollection<Base, ID>>
    let base: Base
    let id: (Base.Element) -> ID
    init(_ base: Base, id: @escaping (Base.Element) -> ID) {
        self.base = base
        self.id = id
    }
    public var startIndex: Index { base.startIndex }
    public var endIndex: Index { base.endIndex }
    public subscript(position: Index) -> Element {
        let element = base[position]
        return Element(baseElement: element, id: id(element), index: position)
    }
    public func index(after i: Index) -> Index { base.index(after: i) }
}
extension IndexedIdentifierCollection: BidirectionalCollection where Base: BidirectionalCollection {
    public func index(before i: Index) -> Index { base.index(before: i) }
}
extension IndexedIdentifierCollection: RandomAccessCollection where Base: RandomAccessCollection {
    public func index(_ i: Index, offsetBy distance: Int) -> Index { base.index(i, offsetBy: distance) }
    public func distance(from start: Index, to end: Index) -> Int { base.distance(from: start, to: end) }
}

open class AnyLocationBase: @unchecked Sendable {
    public init() {}
}
open class AnyLocation<Value>: AnyLocationBase {
    override public init() { super.init() }
}
extension AnyLocation: Equatable {
    public static func == (lhs: AnyLocation<Value>, rhs: AnyLocation<Value>) -> Bool { lhs === rhs }
}

public struct SubscriptionView<PublisherType: Publisher, Content: View>: View where PublisherType.Failure == Never {
    public typealias Body = Never
    public var content: Content
    public var publisher: PublisherType
    public var action: (PublisherType.Output) -> Void
    public init(content: Content, publisher: PublisherType, action: @escaping (PublisherType.Output) -> Void) {
        self.content = content
        self.publisher = publisher
        self.action = action
    }
    public var body: Never { fatalError("SubscriptionView is drawn by the adapter") }
}
extension SubscriptionView: Primitive {
    func nodes(_ context: Context) -> [Node] { context.child("content").resolve(content) }
}

public struct TupleContent<each Content> {
    public var content: (repeat each Content)
    public init(_ content: (repeat each Content)) { self.content = content }
    @_disfavoredOverload public init(_ content: repeat each Content) { self.init((repeat each content)) }
    public var body: Never { fatalError("TupleContent is drawn by the adapter") }
}
extension TupleContent: View where repeat each Content: View {
    public typealias Body = Never
}
extension TupleContent: Primitive where repeat each Content: View {
    func nodes(_ context: Context) -> [Node] {
        var nodes: [Node] = []
        var index = 0
        for part in repeat each content {
            nodes += context.child("\(index)").resolve(part)
            index += 1
        }
        return nodes
    }
}
extension TupleContent: ToolbarContent where repeat each Content: ToolbarContent {
    public typealias Body = Never
}
extension TupleContent: ToolbarPrimitive where repeat each Content: ToolbarContent {
    func entries(_ context: Context, ofSidebar: Bool) -> [ToolbarEntry] {
        var entries: [ToolbarEntry] = []
        var index = 0
        for part in repeat each content {
            entries += context.child("\(index)").toolbarEntries(part, ofSidebar: ofSidebar)
            index += 1
        }
        return entries
    }
}
extension TupleContent: CustomizableToolbarContent where repeat each Content: CustomizableToolbarContent {}
extension TupleContent: Commands where repeat each Content: Commands {
    public typealias Body = Never
    public func _menus(_ into: inout [_CommandMenu]) {
        for part in repeat each content { part._menus(&into) }
    }
}
extension TupleContent: AccessibilityRotorContent where repeat each Content: AccessibilityRotorContent {
    public typealias Body = Never
}

public struct DebugReplaceableView: View {
    public init() {}
    public var body: some View { EmptyView() }
}
public struct GroupElementsOfContent<Content: View, Label: View>: View {
    public init() {}
    public var body: some View { EmptyView() }
}
@MainActor public struct LimitedAvailabilityConfiguration: WidgetConfiguration {
    public init() {}
}

@MainActor public protocol PreviewProvider {
    associatedtype Previews: View
    @ViewBuilder static var previews: Previews { get }
    static var platform: PreviewPlatform? { get }
}
extension PreviewProvider {
    public static var platform: PreviewPlatform? { nil }
}

public struct ArrangementView<Primary: View, Secondary: View>: View {
    let primary: Primary
    let secondary: Secondary
    public init(@ViewBuilder primary: () -> Primary, @ViewBuilder secondary: () -> Secondary) {
        self.primary = primary()
        self.secondary = secondary()
    }
    public var body: some View {
        ZStack {
            primary
            secondary
        }
    }
}
extension ArrangementView
where Primary == ArrangementViewStyleConfiguration.Primary, Secondary == ArrangementViewStyleConfiguration.Secondary {
    public init(_ configuration: ArrangementViewStyleConfiguration) {
        primary = configuration.primary
        secondary = configuration.secondary
    }
}
public struct AutomaticArrangementViewStyle: ArrangementViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        ArrangementView(primary: { configuration.primary }, secondary: { configuration.secondary })
    }
}
public struct SplitArrangementViewStyle: ArrangementViewStyle {
    var axes: Axis.Set = .horizontal
    public init() {}
    public func axes(_ axes: Axis.Set) -> SplitArrangementViewStyle {
        var copy = self
        copy.axes = axes
        return copy
    }
    public func makeBody(configuration: Configuration) -> some View {
        ArrangementView(primary: { configuration.primary }, secondary: { configuration.secondary })
    }
}
public struct OverlayArrangementViewStyle: ArrangementViewStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        ArrangementView(primary: { configuration.primary }, secondary: { configuration.secondary })
    }
}
extension ArrangementViewStyle where Self == AutomaticArrangementViewStyle {
    public static var automatic: AutomaticArrangementViewStyle { .init() }
}
extension ArrangementViewStyle where Self == SplitArrangementViewStyle {
    public static var split: SplitArrangementViewStyle { .init() }
}
extension ArrangementViewStyle where Self == OverlayArrangementViewStyle {
    public static var overlay: OverlayArrangementViewStyle { .init() }
}
extension View {
    public func arrangementViewStyle<S: ArrangementViewStyle>(_ style: S) -> some View { self }
}
