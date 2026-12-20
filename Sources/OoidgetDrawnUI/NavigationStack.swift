public import Foundation

/// The values a stack has gone to, whatever their types.
public struct NavigationPath: Equatable {
    var values: [AnyHashable] = []
    public init() {}
    public init<S: Sequence>(_ elements: S) where S.Element: Hashable { values = elements.map { AnyHashable($0) } }
    public init<S: Sequence>(_ elements: S)
    where S.Element: Decodable, S.Element: Encodable, S.Element: Hashable {
        values = elements.map { AnyHashable($0) }
    }
    public init(_ codable: CodableRepresentation) { values = codable.values }
    public var count: Int { values.count }
    public var isEmpty: Bool { values.isEmpty }
    public mutating func append<V: Hashable>(_ value: V) { values.append(AnyHashable(value)) }
    public mutating func append<V: Decodable & Encodable & Hashable>(_ value: V) {
        values.append(AnyHashable(value))
    }
    public mutating func removeLast(_ count: Int = 1) { values.removeLast(count) }
}

/// What the views in a stack go on and back by.
@MainActor final class Navigator {
    /// A view a link went to by itself, after how many of the path's values.
    struct Pushed {
        /// The link it came from, which says anew at each frame what it shows.
        let link: String
        var view: AnyView
        let after: Int
        let id: Int
    }
    var pushed: [Pushed] = []
    var made = 0
    /// What a value is shown as, by its type: said anew at each frame.
    var destinations: [ObjectIdentifier: @MainActor (AnyHashable) -> AnyView?] = [:]
    /// Views shown while a binding says so, above all others.
    var presented: [(view: AnyView, close: @MainActor () -> Void)] = []
    var values: @MainActor () -> [AnyHashable] = { [] }
    var setValues: @MainActor ([AnyHashable]) -> Void = { _ in }
    var changed: @MainActor () -> Void = {}
    /// Whether this is a split view's, whose links each show their view in the detail's place.
    let isSplit: Bool
    init(isSplit: Bool = false) { self.isSplit = isSplit }

    func push(_ value: AnyHashable) { setValues(values() + [value]) }
    func push(_ view: AnyView, from link: String) {
        if isSplit {
            // (the one already shown stays as it is)
            if pushed.first?.link == link { return }
            pushed = []
        }
        made += 1
        pushed.append(Pushed(link: link, view: view, after: values().count, id: made))
        changed()
    }
    func shows(_ view: AnyView, from link: String) {
        for index in pushed.indices where pushed[index].link == link { pushed[index].view = view }
    }
    func back() {
        if let last = presented.last { return last.close() }
        let values = values()
        if let last = pushed.last, last.after >= values.count {
            pushed.removeLast()
            changed()
        } else if !values.isEmpty {
            setValues(values.dropLast())
        }
    }
}

/// A root, and over it the views gone to from it, the last of which is shown.
public struct NavigationStack<Data, Root: View>: Primitive {
    let root: Root
    /// The app's own path, nil where the stack keeps one.
    let values: (get: @MainActor () -> [AnyHashable], set: @MainActor ([AnyHashable]) -> Void)?

    func nodes(_ context: Context) -> [Node] {
        let navigator = context.graph.storage(context.path + "/~navigator", initial: Navigator()).value
        let own = context.graph.storage(context.path + "/~path", initial: [AnyHashable]())
        let (given, interaction) = (values, context.interaction)
        navigator.values = { given?.get() ?? own.value }
        navigator.setValues = { if let given { given.set($0) } else { own.value = $0 } }
        navigator.changed = { interaction.changed() }
        navigator.destinations = [:]
        navigator.presented = []
        // (a path the app shortened takes with it what was gone to from there)
        navigator.pushed.removeAll { $0.after > navigator.values().count }

        let pass = context.pass
        let before = (title: pass.title, toolbar: pass.toolbar.count)
        var shown = context.child("root").with { $0.navigator = navigator }.single(root)
        // (what is gone to may itself say what its values are shown as: each is made in turn, and the last is shown)
        var depth = 0
        func go(_ view: AnyView, _ name: String) {
            pass.title = before.title
            pass.toolbar.removeSubrange(min(before.toolbar, pass.toolbar.count)...)
            shown = context.child(name).with { $0.navigator = navigator }.single(view)
            depth += 1
        }
        let values = navigator.values()
        for index in 0...values.count {
            // (each may say anew what the next shows)
            for at in navigator.pushed.indices where navigator.pushed[at].after == index {
                go(navigator.pushed[at].view, "pushed \(navigator.pushed[at].id)")
            }
            guard index < values.count else { break }
            let value = values[index]
            let make = navigator.destinations[ObjectIdentifier(type(of: value.base))]
            if let view = make?(value) { go(view, "value \(index) \(Context.step(String(reflecting: value.base)))") }
        }
        var asked = 0
        while asked < navigator.presented.count {
            go(navigator.presented[asked].view, "presented \(asked)")
            asked += 1
        }
        return [StackViewNode(shown, back: depth > 0 ? back(navigator, context) : nil)]
    }

    /// The way back: among a split view's title bar's items; over the view's corner in a window that has no such bar.
    private func back(_ navigator: Navigator, _ context: Context) -> Node? {
        let button = Button {
            navigator.back()
        } label: {
            Label("Back", systemImage: "chevron.left")
        }
        guard context.environment.inSplitView else {
            return context.child("back").with {
                $0.iconOnlyLabels = true
                $0.place = .plain
                $0.buttonStyle = BorderedButtonStyle()
            }.single(button)
        }
        let item = ToolbarItem(placement: .navigation) { button }
        let own = context.child("back").with {
            $0.iconOnlyLabels = true
            $0.place = .toolbar
        }
        context.pass.toolbar += item.entries(own, ofSidebar: context.environment.inSidebarColumn)
        return nil
    }
}

extension NavigationStack where Data == NavigationPath {
    public init(@ViewBuilder root: () -> Root) {
        self.root = root()
        values = nil
    }
    public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) {
        self.root = root()
        values = ({ path.wrappedValue.values }, { path.wrappedValue.values = $0 })
    }
}
extension NavigationStack {
    public init(path: Binding<Data>, @ViewBuilder root: () -> Root)
    where Data: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, Data.Element: Hashable {
        self.root = root()
        values = (
            { path.wrappedValue.map { AnyHashable($0) } },
            { path.wrappedValue = Data($0.compactMap { $0.base as? Data.Element }) }
        )
    }
}

/// All the room it is offered, with the view in the middle.
final class StackViewNode: Wrapper {
    private let back: Node?
    init(_ content: Node, back: Node?) {
        self.back = back
        super.init(content)
    }
    override var children: [Node] { [content] + (back.map { [$0] } ?? []) }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let own = content.size(proposal, measure)
        return CGSize(
            width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? Double(own.width),
            height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? Double(own.height))
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        content.placeAligned(in: rect, .center, &canvas)
        guard let back else { return }
        let size = back.size(Proposal(width: nil, height: nil), canvas.measure)
        back.place(CGRect(origin: CGPoint(x: rect.minX + 8, y: rect.minY + 8), size: size), &canvas)
    }
}

/// A button that goes on to a view, or to what a value is shown as. In a list it is the row's words alone.
public struct NavigationLink<Label: View, Destination: View>: Primitive {
    let label: Label
    let destination: Destination?
    let value: AnyHashable?

    func nodes(_ context: Context) -> [Node] {
        let navigator = context.environment.navigator
        let (value, destination) = (value, destination)
        let place = context.environment.place
        let inList = place == .list || place == .sidebar
        let inStack = navigator?.isSplit == false
        // (in a list with no stack around, a link is a row chosen by its value)
        if inList, !inStack, let value {
            return [TagNode(context.child("label").single(label), tag: value)]
        }
        let path = context.path
        if let destination { navigator?.shows(AnyView(destination), from: path) }
        let button = Button {
            if let destination {
                navigator?.push(AnyView(destination), from: path)
            } else if let value {
                navigator?.push(value)
            }
        } label: {
            label
        }
        return context.child("link").with {
            if inList { $0.buttonStyle = PlainButtonStyle() }
            if destination == nil ? value == nil || !inStack : navigator == nil { $0.isEnabled = false }
        }.resolve(button)
    }
}
extension NavigationLink {
    public init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) {
        self.init(label: label(), destination: destination(), value: nil)
    }
    public init(destination: Destination, @ViewBuilder label: () -> Label) {
        self.init(label: label(), destination: destination, value: nil)
    }
}
extension NavigationLink where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder destination: () -> Destination) {
        self.init(label: Text(titleKey), destination: destination(), value: nil)
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder destination: () -> Destination
    ) {
        self.init(label: Text(titleResource), destination: destination(), value: nil)
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder destination: () -> Destination) {
        self.init(label: Text(title), destination: destination(), value: nil)
    }
    public init(_ titleKey: LocalizedStringKey, destination: Destination) {
        self.init(label: Text(titleKey), destination: destination, value: nil)
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, destination: Destination) {
        self.init(label: Text(title), destination: destination, value: nil)
    }
}
extension NavigationLink where Destination == Never {
    public init<P: Hashable>(value: P?, @ViewBuilder label: () -> Label) {
        self.init(label: label(), destination: nil, value: value.map { AnyHashable($0) })
    }
    public init<P: Decodable & Encodable & Hashable>(value: P?, @ViewBuilder label: () -> Label) {
        self.init(label: label(), destination: nil, value: value.map { AnyHashable($0) })
    }
}
extension NavigationLink where Label == Text, Destination == Never {
    @_disfavoredOverload public init<S: StringProtocol, P: Hashable>(_ title: S, value: P?) {
        self.init(label: Text(title), destination: nil, value: value.map { AnyHashable($0) })
    }
    public init<P: Decodable & Encodable & Hashable>(_ titleKey: LocalizedStringKey, value: P?) {
        self.init(label: Text(titleKey), destination: nil, value: value.map { AnyHashable($0) })
    }
    public init<P: Hashable>(_ titleKey: LocalizedStringKey, value: P?) {
        self.init(label: Text(titleKey), destination: nil, value: value.map { AnyHashable($0) })
    }
    @_disfavoredOverload public init<P: Decodable & Encodable & Hashable>(
        _ titleResource: LocalizedStringResource, value: P?
    ) {
        self.init(label: Text(titleResource), destination: nil, value: value.map { AnyHashable($0) })
    }
    @_disfavoredOverload public init<P: Hashable>(_ titleResource: LocalizedStringResource, value: P?) {
        self.init(label: Text(titleResource), destination: nil, value: value.map { AnyHashable($0) })
    }
    @_disfavoredOverload public init<S: StringProtocol, P: Decodable & Encodable & Hashable>(
        _ title: S, value: P?
    ) {
        self.init(label: Text(title), destination: nil, value: value.map { AnyHashable($0) })
    }
}

extension View {
    /// What the stack around shows for a value of a type.
    public func navigationDestination<D: Hashable, C: View>(
        for data: D.Type, @ViewBuilder destination: @escaping (D) -> C
    ) -> some View {
        attached("destination") { context in
            // (the one nearest the root counts)
            guard let navigator = context.environment.navigator, navigator.destinations[ObjectIdentifier(data)] == nil
            else { return }
            navigator.destinations[ObjectIdentifier(data)] = { ($0.base as? D).map { AnyView(destination($0)) } }
        }
    }
    public func navigationDestination<V: View>(isPresented: Binding<Bool>, @ViewBuilder destination: () -> V)
        -> some View
    {
        let view = destination()
        return attached("presented") { context in
            guard isPresented.wrappedValue else { return }
            context.environment.navigator?.presented.append((AnyView(view), { isPresented.wrappedValue = false }))
        }
    }
}
