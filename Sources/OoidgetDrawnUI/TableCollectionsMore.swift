import Foundation
import OoidgetAppKit
import OoidgetUTType

public struct PaletteSelectionEffect: Equatable, Sendable {
    let value: Int
    public static var automatic: PaletteSelectionEffect { .init(value: 0) }
    public static var custom: PaletteSelectionEffect { .init(value: 1) }
    public static func symbolVariant(_ variant: SymbolVariants) -> PaletteSelectionEffect { .init(value: 2) }
}
public struct ListItemTint {
    let color: Color?
    public static var monochrome: ListItemTint { .init(color: nil) }
    public static func fixed(_ color: Color) -> ListItemTint { .init(color: color) }
    public static func preferred(_ color: Color) -> ListItemTint { .init(color: color) }
}
public struct AutomaticDisclosureGroupStyle: DisclosureGroupStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}
extension DisclosureGroupStyle where Self == AutomaticDisclosureGroupStyle {
    public static var automatic: AutomaticDisclosureGroupStyle { .init() }
}

public struct Subview: Identifiable, View {
    public struct ID: Equatable, Hashable, Sendable {
        let value: Int
        public init(value: Int = 0) { self.value = value }
    }
    public var id = ID()
    public var containerValues = ContainerValues()
    public init(id: ID = ID()) { self.id = id }
    public var body: some View { EmptyView() }
}
public struct SubviewsCollection: View, @MainActor BidirectionalCollection, @MainActor Collection,
    @MainActor RandomAccessCollection, @MainActor Sequence
{
    public typealias Element = Subview
    public typealias Index = Int
    public typealias Indices = Range<Int>
    public typealias Iterator = IndexingIterator<SubviewsCollection>
    public typealias SubSequence = SubviewsCollectionSlice
    var subviews: [Subview]
    public init() { subviews = [] }
    init(_ subviews: [Subview]) { self.subviews = subviews }
    public var startIndex: Int { subviews.startIndex }
    public var endIndex: Int { subviews.endIndex }
    public subscript(index: Int) -> Subview { subviews[index] }
    public subscript(bounds: Range<Int>) -> SubviewsCollectionSlice {
        SubviewsCollectionSlice(subviews: Array(subviews[bounds]))
    }
    public var body: some View { EmptyView() }
}
public struct SubviewsCollectionSlice: View, @MainActor BidirectionalCollection, @MainActor Collection,
    @MainActor RandomAccessCollection, @MainActor Sequence
{
    public typealias Element = Subview
    public typealias Index = Int
    public typealias Indices = Range<Int>
    public typealias Iterator = IndexingIterator<SubviewsCollectionSlice>
    public typealias SubSequence = SubviewsCollectionSlice
    var subviews: [Subview]
    public var startIndex: Int { subviews.startIndex }
    public var endIndex: Int { subviews.endIndex }
    public subscript(index: Int) -> Subview { subviews[index] }
    public subscript(bounds: Range<Int>) -> SubviewsCollectionSlice {
        SubviewsCollectionSlice(subviews: Array(subviews[bounds]))
    }
    public var body: some View { EmptyView() }
}

public struct SectionConfiguration: Identifiable {
    public struct ID: Equatable, Hashable, Sendable {
        let value: Int
        public init(value: Int = 0) { self.value = value }
    }
    public struct Actions: View {
        public var body: some View { EmptyView() }
    }
    public var id: ID
    public var actions: Actions
    public var containerValues: ContainerValues
    public var content: SubviewsCollection
    public var footer: SubviewsCollection
    public var header: SubviewsCollection
    public init() {
        id = ID()
        actions = Actions()
        containerValues = ContainerValues()
        content = SubviewsCollection()
        footer = SubviewsCollection()
        header = SubviewsCollection()
    }
}
public struct SectionCollection: @MainActor BidirectionalCollection, @MainActor Collection,
    @MainActor RandomAccessCollection, @MainActor Sequence
{
    public typealias Element = SectionConfiguration
    public typealias Index = Int
    public typealias Indices = Range<Int>
    public typealias Iterator = IndexingIterator<SectionCollection>
    public typealias SubSequence = Slice<SectionCollection>
    var sections: [SectionConfiguration]
    public init() { sections = [] }
    public var startIndex: Int { sections.startIndex }
    public var endIndex: Int { sections.endIndex }
    public subscript(index: Int) -> SectionConfiguration { sections[index] }
}
public struct ForEachSectionCollection<T: View>: @MainActor BidirectionalCollection, @MainActor Collection,
    @MainActor RandomAccessCollection, @MainActor Sequence
{
    public typealias Element = SectionConfiguration
    public typealias Index = Int
    public typealias Indices = Range<Int>
    public typealias Iterator = IndexingIterator<ForEachSectionCollection<T>>
    public typealias SubSequence = Slice<ForEachSectionCollection<T>>
    var sections: [SectionConfiguration] = []
    public var startIndex: Int { sections.startIndex }
    public var endIndex: Int { sections.endIndex }
    public subscript(index: Int) -> SectionConfiguration { sections[index] }
}
public struct ForEachSubviewCollection<T: View>: @MainActor BidirectionalCollection, @MainActor Collection,
    @MainActor RandomAccessCollection, @MainActor Sequence
{
    public typealias Element = Subview
    public typealias Index = Int
    public typealias Indices = Range<Int>
    public typealias Iterator = IndexingIterator<ForEachSubviewCollection<T>>
    public typealias SubSequence = Slice<ForEachSubviewCollection<T>>
    var subviews: [Subview] = []
    public var startIndex: Int { subviews.startIndex }
    public var endIndex: Int { subviews.endIndex }
    public subscript(index: Int) -> Subview { subviews[index] }
}
public struct OutlineSubgroupChildren: View {
    public var body: Never { fatalError("OutlineSubgroupChildren is drawn by the adapter") }
}
public struct EditableCollectionContent<Content, Data> {
    public init() {}
}
extension EditableCollectionContent: View where Content: View {
    public var body: some View { EmptyView() }
}
public struct GroupSectionsOfContent<Content: View, Label: View>: View {
    public var body: some View { EmptyView() }
}
public struct EquatableView<Content: View & Equatable>: View {
    public var content: Content
    public init(content: Content) { self.content = content }
    public init(_ content: Content) { self.content = content }
    public var body: some View { content }
}

@MainActor public protocol DynamicTableRowContent: TableRowContent {
    associatedtype Data
    var data: Data { get }
}
@MainActor public protocol _TableRowContentModifier {
    associatedtype Body: _TableRowContentModifier
    var body: Body { get }
}
extension Never: _TableRowContentModifier {}
extension DynamicTableRowContent {
    public func onInsert(
        of supportedContentTypes: [UTType], perform action: @escaping (Int, [NSItemProvider]) -> Void
    ) -> ModifiedContent<Self, OnInsertTableRowModifier> {
        ModifiedContent(content: self, modifier: OnInsertTableRowModifier())
    }
}
extension ModifiedContent: TableRowContent where Content: TableRowContent, Modifier: _TableRowContentModifier {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableRowBody = Never
    public var tableRowBody: Never { fatalError("Never has no table row body") }
    public var _rowValue: Content.TableRowValue? { content._rowValue }
    public var _allRowValues: [Content.TableRowValue] { content._allRowValues }
}
extension ModifiedContent: DynamicTableRowContent
where Content: DynamicTableRowContent, Modifier: _TableRowContentModifier {
    public typealias Data = Content.Data
    public var data: Content.Data { content.data }
}
public struct EmptyTableRowContent<RowValue: Identifiable>: TableRowContent {
    public var _rowValue: RowValue? { nil }
    public var _allRowValues: [RowValue] { [] }
    public init() {}
}
public struct TableForEachContent<Data: RandomAccessCollection>: TableRowContent where Data.Element: Identifiable {
    public typealias TableRowValue = Data.Element
    public var data: Data
    public var _rowValue: Data.Element? { data.first }
    public var _allRowValues: [Data.Element] { Array(data) }
    public init(_ data: Data) { self.data = data }
}
public struct TableHeaderRowContent<RowValue: Identifiable, Content: View>: TableRowContent {
    public var rowValue: RowValue
    public var content: Content
    public var _rowValue: RowValue? { rowValue }
    public var _allRowValues: [RowValue] { [rowValue] }
    public init(_ rowValue: RowValue, @ViewBuilder content: () -> Content) {
        self.rowValue = rowValue
        self.content = content()
    }
}
public struct TableOutlineGroupContent<Data: RandomAccessCollection>: TableRowContent
where Data.Element: Identifiable {
    public typealias TableRowValue = Data.Element
    public var data: Data
    public var _rowValue: Data.Element? { data.first }
    public var _allRowValues: [Data.Element] { Array(data) }
    public init(_ data: Data) { self.data = data }
}
public struct DisclosureTableRow<Row: Identifiable, Content: TableRowContent>: TableRowContent
where Content.TableRowValue == Row {
    public var row: Row
    public var isExpanded: Binding<Bool>?
    public var content: Content
    public var _rowValue: Row? { row }
    public var _allRowValues: [Row] { [row] + content._allRowValues }
    public init(_ row: Row, isExpanded: Binding<Bool>? = nil, content: () -> Content) {
        self.row = row
        self.isExpanded = isExpanded
        self.content = content()
    }
}
@MainActor public struct OnInsertTableRowModifier: _TableRowContentModifier {
    public var body: some _TableRowContentModifier { fatalError("OnInsertTableRowModifier has no body") }
    public init() {}
}

public struct SliderTickContentForEach<Data: RandomAccessCollection, ID: Hashable, Content: SliderTickContent>:
    SliderTickContent
{
    public typealias Value = Content.Value
    public var data: Data
    public var content: (Data.Element) -> Content
    public var body: [SliderTick<Value>] {
        data.flatMap { content($0).body }
    }
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
    }
}
extension SliderTickContentForEach where Data.Element: Identifiable, ID == Data.Element.ID {
    public init(_ data: Data, content: @escaping (Data.Element) -> Content) {
        self.init(data, id: \.id, content: content)
    }
}
extension SliderTickContentForEach where Data == Range<Int>, ID == Int {
    public init(_ range: Range<Int>, content: @escaping (Int) -> Content) {
        self.init(range, id: \.self, content: content)
    }
}
