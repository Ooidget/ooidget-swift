import Foundation

extension List where SelectionValue == Never {
    public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == OutlineGroup<Data, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(chosen: nil) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable, Data.Index: Hashable,
        Content == ForEach<LazyMapSequence<Data.Indices, (Data.Index, Data.Element.ID)>, Data.Element.ID, Row>
    {
        self.init(chosen: nil) {
            ForEach<LazyMapSequence<Data.Indices, (Data.Index, Data.Element.ID)>, Data.Element.ID, Row>(
                data, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Index: Hashable,
        Content == ForEach<LazyMapSequence<Data.Indices, (Data.Index, ID)>, ID, Row>
    {
        self.init(chosen: nil) {
            ForEach<LazyMapSequence<Data.Indices, (Data.Index, ID)>, ID, Row>(data, id: id, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable, Data.Index: Hashable,
        Content == ForEach<
            IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<Row, Data>
        >
    {
        self.init(chosen: nil) {
            ForEach<
                IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID,
                EditableCollectionContent<Row, Data>
            >(
                data, editActions: editActions, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Index: Hashable,
        Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>
    {
        self.init(chosen: nil) {
            ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>(
                data, id: id, editActions: editActions, content: rowContent)
        }
    }
    public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Binding<Data>, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(chosen: nil) { OutlineGroup(data, children: children, content: rowContent) }
    }
    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    ) where Content == OutlineGroup<Binding<Data>, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(chosen: nil) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }
}

extension List {
    public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>,
        selection: Binding<SelectionValue?>?, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == OutlineGroup<Data, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }
    public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>,
        selection: Binding<Set<SelectionValue>>?, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == OutlineGroup<Data, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }
    @_disfavoredOverload public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>,
        selection: Binding<SelectionValue>, @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == OutlineGroup<Data, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }
    @_disfavoredOverload public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, Row> {
        self.init(selection: selection) { ForEach(data, content: rowContent) }
    }
    @_disfavoredOverload public init<Data: RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    ) where Content == ForEach<Data, ID, Row> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }
    public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Data, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(selection: selection) { OutlineGroup(data, children: children, content: rowContent) }
    }
    @_disfavoredOverload public init<Data: RandomAccessCollection, Row: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Data, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(selection: selection) { OutlineGroup(data, children: children, content: rowContent) }
    }
    public init<Row: View>(
        _ data: Range<Int>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Int) -> Row
    ) where Content == ForEach<Range<Int>, Int, HStack<Row>> {
        self.init(selection: selection) {
            ForEach(data) { index in HStack { rowContent(index) } }
        }
    }
    @_disfavoredOverload public init<Row: View>(
        _ data: Range<Int>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Int) -> Row
    ) where Content == ForEach<Range<Int>, Int, HStack<Row>> {
        self.init(selection: selection) {
            ForEach(data) { index in HStack { rowContent(index) } }
        }
    }
    public init<Row: View>(
        _ data: Range<Int>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Int) -> Row
    ) where Content == ForEach<Range<Int>, Int, Row> {
        self.init(selection: selection) { ForEach(data, content: rowContent) }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable, Data.Index: Hashable,
        Content == ForEach<LazyMapSequence<Data.Indices, (Data.Index, Data.Element.ID)>, Data.Element.ID, Row>
    {
        self.init(selection: selection) {
            ForEach<LazyMapSequence<Data.Indices, (Data.Index, Data.Element.ID)>, Data.Element.ID, Row>(
                data, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Index: Hashable,
        Content == ForEach<LazyMapSequence<Data.Indices, (Data.Index, ID)>, ID, Row>
    {
        self.init(selection: selection) {
            ForEach<LazyMapSequence<Data.Indices, (Data.Index, ID)>, ID, Row>(data, id: id, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable, Data.Index: Hashable,
        Content == ForEach<LazyMapSequence<Data.Indices, (Data.Index, Data.Element.ID)>, Data.Element.ID, Row>
    {
        self.init(selection: selection) {
            ForEach<LazyMapSequence<Data.Indices, (Data.Index, Data.Element.ID)>, Data.Element.ID, Row>(
                data, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Index: Hashable,
        Content == ForEach<LazyMapSequence<Data.Indices, (Data.Index, ID)>, ID, Row>
    {
        self.init(selection: selection) {
            ForEach<LazyMapSequence<Data.Indices, (Data.Index, ID)>, ID, Row>(data, id: id, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable, Data.Index: Hashable,
        Content == ForEach<
            IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<Row, Data>
        >
    {
        self.init(selection: selection) {
            ForEach<
                IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID,
                EditableCollectionContent<Row, Data>
            >(
                data, editActions: editActions, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable, Data.Index: Hashable,
        Content == ForEach<
            IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<Row, Data>
        >
    {
        self.init(selection: selection) {
            ForEach<
                IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID,
                EditableCollectionContent<Row, Data>
            >(
                data, editActions: editActions, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable, Data.Index: Hashable,
        Content == ForEach<
            IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<Row, Data>
        >
    {
        self.init(selection: selection) {
            ForEach<
                IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID,
                EditableCollectionContent<Row, Data>
            >(
                data, editActions: editActions, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>,
        selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Index: Hashable,
        Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>
    {
        self.init(selection: selection) {
            ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>(
                data, id: id, editActions: editActions, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>,
        selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Index: Hashable,
        Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>
    {
        self.init(selection: selection) {
            ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>(
                data, id: id, editActions: editActions, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>,
        selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Index: Hashable,
        Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>
    {
        self.init(selection: selection) {
            ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<Row, Data>>(
                data, id: id, editActions: editActions, content: rowContent)
        }
    }
    public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>,
        selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Binding<Data>, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(selection: selection) { OutlineGroup(data, children: children, content: rowContent) }
    }
    public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>,
        selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Binding<Data>, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(selection: selection) { OutlineGroup(data, children: children, content: rowContent) }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, Row: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>,
        selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    )
    where
        Data.Element: Identifiable,
        Content == OutlineGroup<Binding<Data>, Data.Element.ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>>
    {
        self.init(selection: selection) { OutlineGroup(data, children: children, content: rowContent) }
    }
    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>,
        selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    ) where Content == OutlineGroup<Binding<Data>, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(selection: selection) {
            OutlineGroup(data, id: id, children: children, content: rowContent)
        }
    }
    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>,
        selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    ) where Content == OutlineGroup<Binding<Data>, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(selection: selection) {
            OutlineGroup(data, id: id, children: children, content: rowContent)
        }
    }
    @_disfavoredOverload public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>,
        selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> Row
    ) where Content == OutlineGroup<Binding<Data>, ID, Row, Row, DisclosureGroup<Row, OutlineSubgroupChildren>> {
        self.init(selection: selection) {
            OutlineGroup(data, id: id, children: children, content: rowContent)
        }
    }
}
