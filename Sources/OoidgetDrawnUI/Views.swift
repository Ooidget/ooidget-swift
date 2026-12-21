import DeveloperToolsSupport
public import Foundation
public import OoidgetAppKit

@MainActor func stack(
    _ axis: Axis, _ spacing: CGFloat?, _ alignment: Alignment, _ content: any View, _ context: Context
) -> [Node] {
    let children = context.with {
        $0.stackAxis = axis
        // (a title within a row of the form's own ends where the others do)
        if axis == .vertical { $0.formColumns = false }
        $0.elementsTagViews = false
    }.resolve(content)
    return [
        StackNode(
            axis: axis, spacing: spacing.map { Double($0) }, alignment: alignment, children: children,
            mover: context.placing)
    ]
}

public struct HStack<Content: View>: Primitive {
    let alignment: VerticalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        stack(.horizontal, spacing, Alignment(horizontal: .center, vertical: alignment), content, context)
    }
}

public struct VStack<Content: View>: Primitive {
    let alignment: HorizontalAlignment
    let spacing: CGFloat?
    let content: Content
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content)
    {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        stack(.vertical, spacing, Alignment(horizontal: alignment, vertical: .center), content, context)
    }
}

public struct ZStack<Content: View>: Primitive {
    let alignment: Alignment
    let content: Content
    public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        overlaid(alignment, content, context)
    }
}

/// Views over one another.
@MainActor func overlaid(_ alignment: Alignment, _ content: any View, _ context: Context) -> [Node] {
    [
        ZStackNode(
            context.with { $0.elementsTagViews = false }.resolve(content), alignment: alignment,
            mover: context.placing)
    ]
}

/// Views as one, to a modifier or a builder; their container lays them out.
@MainActor public struct Group<Content> {
    public typealias Body = Never
    let content: Content
    private init(_content: Content) { self.content = _content }
    static func _make(_ content: Content) -> Group<Content> { Group(_content: content) }
}
extension Group {
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
}
extension Group: View where Content: View {
    public var body: Never { fatalError("Group is drawn by the adapter and has no body") }
}
extension Group: Primitive where Content: View {
    func nodes(_ context: Context) -> [Node] { context.child("group").resolve(content) }
}
extension Group where Content: Scene {
    @_disfavoredOverload public init(@SceneBuilder content: () -> Content) { self.init(_content: content()) }
}
extension Group: Scene where Content: Scene {
    public var body: Never { _noBody() }
    public func _describe(_ into: inout [_SceneInfo]) { content._describe(&into) }
}
extension Group: TableColumnContent where Content: TableColumnContent {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableColumnSortComparator = Content.TableColumnSortComparator
    public typealias TableColumnBody = Never
    public var _columns: [_TableColumn<Content.TableRowValue>] { content._columns }
    public init<RowValue, Sort>(@TableColumnBuilder<RowValue, Sort> content: () -> Content)
    where Content.TableRowValue == RowValue, Content.TableColumnSortComparator == Sort {
        self.init(_content: content())
    }
}
extension Group: TableRowContent where Content: TableRowContent {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableRowBody = Never
    public var _rowValue: Content.TableRowValue? { content._rowValue }
    public var _allRowValues: [Content.TableRowValue] { content._allRowValues }
    public init<RowValue>(@TableRowBuilder<RowValue> content: () -> Content)
    where Content.TableRowValue == RowValue {
        self.init(_content: content())
    }
}

public struct Spacer: Primitive {
    var _minLength: CGFloat?
    public init(minLength: CGFloat? = nil) { _minLength = minLength }
    func nodes(_ context: Context) -> [Node] {
        [SpacerNode(axis: context.environment.stackAxis, minLength: Double(_minLength ?? 8))]
    }
}

public struct Divider: Primitive {
    public init() {}
    func nodes(_ context: Context) -> [Node] {
        if context.environment.collectsItems { return [ItemNode(MenuItem())] }
        let line = DividerNode(across: context.environment.stackAxis ?? .vertical)
        return [MovedNode(line, context.placing)]
    }
}

/// A hairline across the stack it is in.
final class DividerNode: Node {
    let stack: Axis
    init(across stack: Axis) { self.stack = stack }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let length = proposal.across(stack).map { $0.isFinite ? $0 : .infinity } ?? 10
        return stack == .vertical ? CGSize(width: length, height: 1) : CGSize(width: 1, height: length)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) { canvas.fill(rect, canvas.rgba(.separator)) }
}

public struct Image: Primitive, Equatable {
    let symbol: String
    /// A picture of the app's own, and the size it has as points.
    var picture: (image: CGImage, size: CGSize)?
    var isResizable = false

    public init(systemName: String) { symbol = systemName }
    public init(nsImage: NSImage) {
        symbol = ""
        if let image = nsImage._cgImage { picture = (image, nsImage.size) }
    }
    public init(decorative image: CGImage, scale: CGFloat, orientation: Image.Orientation = .up) {
        symbol = ""
        picture = (image, CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale))
    }
    public init(_ image: CGImage, scale: CGFloat, orientation: Image.Orientation = .up, label: Text) {
        self.init(decorative: image, scale: scale, orientation: orientation)
    }

    /// A picture takes the room it is given (its aspect is kept by `aspectRatio` and its kin).
    public func resizable() -> Image {
        var copy = self
        copy.isResizable = true
        return copy
    }
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: ResizingMode = .stretch) -> Image {
        resizable()
    }
    public enum ResizingMode: Sendable { case tile, stretch }
    public enum Interpolation: Sendable { case none, low, medium, high }
    public func interpolation(_ interpolation: Interpolation) -> Image { self }
    public func antialiased(_ isAntialiased: Bool) -> Image { self }

    func nodes(_ context: Context) -> [Node] {
        let environment = context.environment
        if let picture {
            let node = PictureNode(image: picture.image, natural: picture.size, resizable: isResizable)
            return [MovedNode(node, context.placing)]
        }
        return [
            SymbolNode(
                name: symbol, size: (environment.font ?? .body).size,
                color: environment.foreground?._color ?? .primary, tint: environment.tint,
                mover: context.placing, gradient: environment.foreground.flatMap { $0._gradient == nil ? nil : $0 })
        ]
    }
}

public enum ContentMode: Sendable { case fit, fill }

extension View {
    /// A picture that is resizable keeps its shape within (`fit`) or over (`fill`) the room it is offered.
    public func aspectRatio(_ aspectRatio: CGSize, contentMode: ContentMode) -> some View {
        self.aspectRatio(
            aspectRatio.height != 0 ? aspectRatio.width / aspectRatio.height : nil, contentMode: contentMode)
    }
    public func aspectRatio(_ ratio: CGFloat? = nil, contentMode: ContentMode) -> some View {
        wrapped { node, _ in
            if let picture = node.find(PictureNode.self) {
                picture.mode = contentMode
                if let ratio, ratio > 0 { picture.ratio = Double(ratio) }
                return node
            }
            return AspectNode(node, ratio: ratio.flatMap { $0 > 0 ? Double($0) : nil }, mode: contentMode)
        }
    }
    public func scaledToFit() -> some View { aspectRatio(contentMode: .fit) }
    public func scaledToFill() -> some View { aspectRatio(contentMode: .fill) }
}

/// A picture of the app's own in a box.
final class PictureNode: Node {
    let image: CGImage
    let natural: CGSize
    let resizable: Bool
    var mode: ContentMode?
    var ratio: Double?

    init(image: CGImage, natural: CGSize, resizable: Bool) {
        self.image = image
        self.natural = natural
        self.resizable = resizable
    }

    private var shape: Double {
        ratio ?? (natural.height > 0 ? Double(natural.width / natural.height) : 1)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        guard resizable else { return natural }
        let (w, h) = (proposal.width, proposal.height)
        switch (w, h) {
        case (nil, nil): return natural
        case (let w?, nil): return CGSize(width: w, height: w / shape)
        case (nil, let h?): return CGSize(width: h * shape, height: h)
        case (let w?, let h?):
            guard mode == .fit else { return CGSize(width: w, height: h) }
            let scale = min(w / shape, h)
            return CGSize(width: scale * shape, height: scale)
        }
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard rect.width > 0, rect.height > 0 else { return }
        let name = _CGPictures.register(image.applying(canvas.painter.openColourEffects))
        canvas.pictures.insert(name)
        canvas.painter.image(
            name, in: rect, fit: !resizable ? .stretch : (mode == .fill ? .fill : (mode == .fit ? .fit : .stretch)))
    }
}

final class SymbolNode: Node {
    let name: String
    let font: Double
    let color: Color
    let tint: Color?
    let mover: Mover?
    /// The gradient it is drawn in, over its room.
    let gradient: AnyShapeStyle?
    init(
        name: String, size: Double, color: Color, tint: Color?, mover: Mover? = nil, gradient: AnyShapeStyle? = nil
    ) {
        self.gradient = gradient
        self.name = name
        font = size
        self.color = color
        self.tint = tint
        self.mover = mover
    }
    /// The side of the square a stand-in is drawn on at a point size: a line of text's height.
    static func side(_ font: Double) -> Double { (font * 1.2).rounded() }
    private var room: CGSize {
        let sizes = Symbols.drawing(name)?.sizes ?? [:]
        let side = Self.side(font)
        guard let near = sizes.min(by: { (abs($0.key - font), $0.key) < (abs($1.key - font), $1.key) }) else {
            return CGSize(width: side, height: side)
        }
        let scale = font / near.key
        return CGSize(width: Double(near.value.width) * scale, height: Double(near.value.height) * scale)
    }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { room }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let rect = mover?.frame(rect) ?? rect
        // (the drawing keeps its own square, which may reach past a narrow room, and shrinks only with the room)
        let room = room
        let drawn = Self.side(font) * min(1, Double(rect.width / room.width), Double(rect.height / room.height))
        let square = CGRect(
            x: Double(rect.midX) - drawn / 2, y: Double(rect.midY) - drawn / 2, width: drawn, height: drawn)
        if let gradient, canvas.emphasis == nil {
            return canvas.symbol(name, square, canvas.paint(gradient, in: rect, tint: tint))
        }
        canvas.symbol(name, square, canvas.ink(color, tint: tint))
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { Double(size.height) * 0.8 }
    override var hasBaseline: Bool { true }
    /// A symbol sits in a line of text, so it asks like one (less above and below it, of a shape, than a text does).
    override func spacing(_ edge: Edge) -> [EdgeSpacing] {
        guard edge == .top || edge == .bottom else { return [.standard] }
        return [.symbol(size: font, top: edge == .top)]
    }
}

public struct Label<Title: View, Icon: View>: Primitive {
    let title: Title
    let icon: Icon

    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title()
        self.icon = icon()
    }
    public init(_ titleKey: LocalizedStringKey, image: String) where Title == Text, Icon == Image {
        self.init(title: { Text(titleKey) }, icon: { Image(image) })
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, image: String)
    where Title == Text, Icon == Image {
        self.init(title: { Text(titleResource) }, icon: { Image(image) })
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image: String)
    where Title == Text, Icon == Image {
        self.init(title: { Text(title) }, icon: { Image(image) })
    }
    public init(_ configuration: LabelStyleConfiguration)
    where Title == LabelStyleConfiguration.Title, Icon == LabelStyleConfiguration.Icon {
        self.init(title: { configuration.title }, icon: { configuration.icon })
    }

    private func styled<S: LabelStyle>(_ style: S, _ context: Context) -> Node {
        let configuration = LabelStyleConfiguration(
            title: .init(view: AnyView(title)), icon: .init(view: AnyView(icon)))
        var own = context.child("style")
        own.environment.customLabelStyle = nil
        context.link(style, own)
        return own.single(style.makeBody(configuration: configuration))
    }

    func nodes(_ context: Context) -> [Node] {
        if let style = context.environment.customLabelStyle { return [styled(style, context)] }
        let place = context.environment.place
        let symbol = context.child("icon").with {
            // (a list's symbols take the accent, unless a colour is asked for)
            if place == .list || place == .sidebar, $0.foreground == nil {
                $0.foreground = AnyShapeStyle(Color.accentColor)
            }
        }.single(icon)
        let words = context.child("title").single(title)
        // (a title that is not drawn is still the label's name)
        if context.environment.iconOnlyLabels { return [NamedNode(symbol, name: words.words)] }
        let column = SymbolColumn(context.environment)
        let rows = StackNode(
            axis: .horizontal, spacing: column?.spacing ?? 4,
            alignment: Alignment(horizontal: .center, vertical: column == nil ? .center : .top),
            children: [column.map { SymbolColumnNode(symbol, $0) } ?? symbol, words])
        return [LabelNode(rows, title: words)]
    }
}

/// Where the symbols of labels stand one under another, as a Mac's form and sidebar set them.
struct SymbolColumn {
    /// From the row's leading edge to the symbol's middle.
    let middle: Double
    /// The column's width; without one it ends where its symbol does.
    let width: Double?
    let spacing: Double
    /// The height the symbol is centred in.
    let line: Double
    /// Whether that height makes the row at least as tall.
    let holdsLine: Bool

    @MainActor init?(_ environment: EnvironmentValues) {
        switch environment.place {
        case .sidebar: (middle, width, spacing, line, holdsLine) = (13.5, 22, 8, 20, true)
        // (a form: centred on the title's first line, which alone sets the row's height)
        case .form:
            let line = SymbolNode.side((environment.font ?? .body).size)
            (middle, width, spacing, holdsLine) = (9, nil, 9, false)
            self.line = line
        // (another list's row: centred on the title's first line as in a form)
        case .list:
            let line = SymbolNode.side((environment.font ?? .body).size)
            (middle, width, spacing, holdsLine) = (8, 16, 6, false)
            self.line = line
        default: return nil
        }
    }
}

/// A label's symbol in its column.
final class SymbolColumnNode: Wrapper {
    private let column: SymbolColumn
    /// Whether the icon is a symbol, which may reach past its line without making the row taller.
    private let isSymbol: Bool
    init(_ icon: Node, _ column: SymbolColumn) {
        self.column = column
        isSymbol = icon.find(SymbolNode.self) != nil
        super.init(icon)
    }
    /// The height the icon is centred in: its line, or its own where it is not a symbol and is taller.
    private func band(_ size: CGSize) -> Double { isSymbol ? column.line : max(column.line, Double(size.height)) }
    private func symbol(_ measure: TextMeasuring) -> CGSize {
        content.size(Proposal(width: nil, height: nil), measure)
    }
    /// From the column's leading edge to the title, where every title begins at the same place.
    var titleLead: Double? { column.width.map { $0 + column.spacing } }
    /// From the column's leading edge to the symbol's.
    func lead(_ measure: TextMeasuring) -> Double { column.middle - Double(symbol(measure).width) / 2 }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let size = symbol(measure)
        let taller = band(size) > column.line
        let height = column.holdsLine ? max(column.line, Double(size.height)) : taller ? band(size) : 0
        return CGSize(width: column.width ?? column.middle + Double(size.width) / 2, height: height)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let size = symbol(canvas.measure)
        let centre = Double(rect.minY) + band(size) / 2
        content.place(
            CGRect(
                x: Double(rect.minX) + lead(canvas.measure), y: centre - Double(size.height) / 2,
                width: Double(size.width), height: Double(size.height)), &canvas)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { Double(size.height) }
}

/// A label's symbol and title: its first baseline is the title's.
final class LabelNode: Wrapper {
    private let title: Node
    init(_ content: Node, title: Node) {
        self.title = title
        super.init(content)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        // (in a column the label starts where its symbol does, not where the row does)
        let column = (content as? StackNode)?.children.first as? SymbolColumnNode
        let lead = column?.lead(canvas.measure) ?? 0
        canvas.box(
            "label", title.words,
            CGRect(x: rect.minX + lead, y: rect.minY, width: rect.width - lead, height: rect.height))
        content.place(rect, &canvas)
    }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double {
        let inner = title.size(Proposal(size), measure)
        let spare = Double(size.height - inner.height)
        let row = content as? StackNode
        // (in a column the title stands last; in a row at the top or in the middle)
        let top = row?.axis == .vertical ? spare : row?.alignment.vertical == .top ? 0 : spare / 2
        return top + title.baseline(inner, measure)
    }
    /// The same label with its symbol and title arranged anew.
    func arranged(_ content: Node) -> LabelNode { LabelNode(content, title: title) }
}

/// Content named by words that are not drawn.
final class NamedNode: Wrapper {
    let name: String
    init(_ content: Node, name: String) {
        self.name = name
        super.init(content)
    }
    override var words: String { name }
}

extension Label where Title == Text, Icon == Image {
    public init(_ titleKey: LocalizedStringKey, systemImage: String) {
        self.init(title: { Text(titleKey) }, icon: { Image(systemName: systemImage) })
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, systemImage: String) {
        self.init(title: { Text(titleResource) }, icon: { Image(systemName: systemImage) })
    }
    public init(_ titleKey: LocalizedStringKey, image resource: ImageResource) {
        self.init(title: { Text(titleKey) }, icon: { Image(resource) })
    }
    @_disfavoredOverload public init(_ titleResource: LocalizedStringResource, image resource: ImageResource) {
        self.init(title: { Text(titleResource) }, icon: { Image(resource) })
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image resource: ImageResource) {
        self.init(title: { Text(title) }, icon: { Image(resource) })
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage: String) {
        self.init(title: { Text(title) }, icon: { Image(systemName: systemImage) })
    }
}

public struct ContentUnavailableView<Label: View, Description: View, Actions: View>: View {
    let label: Label
    let description: Description
    let actions: Actions

    public init(
        @ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.label = label()
        self.description = description()
        self.actions = actions()
    }

    public var body: some View {
        // (macOS 27's: an empty set of actions keeps its place under the description)
        VStack(spacing: 6) {
            label.font(Font.title3.bold()).labelStyle(LargeLabelStyle()).foregroundStyle(.secondary)
            description.font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            VStack { actions }.padding(.top, 12)
        }
        .padding(20)
        // (a Mac centres it two points under the middle)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension ContentUnavailableView
where Label == OoidgetDrawnUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    public init(_ title: LocalizedStringKey, systemImage name: String, description: Text? = nil) {
        self.init(label: { OoidgetDrawnUI.Label(title, systemImage: name) }, description: { description })
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, systemImage name: String, description: Text? = nil
    ) {
        self.init(label: { OoidgetDrawnUI.Label(titleResource, systemImage: name) }, description: { description })
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, systemImage name: String, description: Text? = nil
    ) {
        self.init(label: { OoidgetDrawnUI.Label(title, systemImage: name) }, description: { description })
    }
}
extension ContentUnavailableView
where Label == OoidgetDrawnUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    public init(_ title: LocalizedStringKey, image name: String, description: Text? = nil) {
        self.init(label: { OoidgetDrawnUI.Label(title, image: name) }, description: { description })
    }
    @_disfavoredOverload public init(_ title: LocalizedStringResource, image name: String, description: Text? = nil) {
        self.init(label: { OoidgetDrawnUI.Label(String(title.key), image: name) }, description: { description })
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image name: String, description: Text? = nil) {
        self.init(label: { OoidgetDrawnUI.Label(title, image: name) }, description: { description })
    }
}
extension ContentUnavailableView
where
    Label == SearchUnavailableContent.Label, Description == SearchUnavailableContent.Description,
    Actions == SearchUnavailableContent.Actions
{
    public static var search: Self {
        Self(
            label: { SearchUnavailableContent.Label() }, description: { SearchUnavailableContent.Description() },
            actions: { SearchUnavailableContent.Actions() })
    }
    public static func search(text: String) -> Self {
        Self(
            label: { SearchUnavailableContent.Label() }, description: { SearchUnavailableContent.Description() },
            actions: { SearchUnavailableContent.Actions() })
    }
}

/// A label with its symbol large over its title, as an empty view's.
struct LargeLabelStyle {}
extension View {
    func labelStyle(_ style: LargeLabelStyle) -> some View {
        Modified(content: self, environment: { $0.place = .plain }, wrap: { node, _ in LargeLabelNode.make(node) })
    }
}
@MainActor enum LargeLabelNode {
    /// The row a label comes to, turned into a column with a large symbol.
    static func make(_ node: Node) -> Node {
        guard let label = node as? LabelNode, let row = label.content as? StackNode, row.axis == .horizontal,
            row.children.count == 2, let symbol = row.children[0].find(SymbolNode.self)
        else { return node }
        let large = SymbolNode(
            name: symbol.name, size: 36, color: symbol.color, tint: symbol.tint, mover: symbol.mover)
        return label.arranged(
            StackNode(axis: .vertical, spacing: 21, alignment: .center, children: [large, row.children[1]]))
    }
}
