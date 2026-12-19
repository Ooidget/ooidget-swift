public import Foundation
import OoidgetAppKit

/// One tab of a tab view: the view it shows, by the value it is chosen with.
public struct Tab<Value: Hashable, Content: View>: Primitive {
    let title: String
    let value: Value
    let content: Content
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, value: Value, @ViewBuilder content: () -> Content
    ) {
        self.title = String(title)
        self.value = value
        self.content = content()
    }
    public init<S: StringProtocol>(_ title: S, value: Value, @ViewBuilder content: () -> Content) {
        self.title = String(title)
        self.value = value
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let own = context.child("tab").with { $0.elementsTagViews = false }
        let late = LateNode(path: own.path) { own.single(content) }
        return [TabNode(late, title: title, value: AnyHashable(value))]
    }
}

/// A view that is made only if it is shown.
final class LateNode: Node {
    let path: String
    private let make: @MainActor () -> Node
    private var made: Node?
    init(path: String, _ make: @escaping @MainActor () -> Node) {
        self.path = path
        self.make = make
    }
    func show() { made = make() }
    override var children: [Node] { made.map { [$0] } ?? [] }
    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        made?.size(proposal, measure) ?? .zero
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) { made?.place(rect, &canvas) }
    override func baseline(_ size: CGSize, _ measure: TextMeasuring) -> Double { made?.baseline(size, measure) ?? 0 }
}

final class TabNode: Wrapper {
    let title: String
    let value: AnyHashable?
    init(_ content: Node, title: String, value: AnyHashable?) {
        self.title = title
        self.value = value
        super.init(content)
    }
}

extension View {
    /// The words of the tab that shows this view; the tab is chosen by the view's `tag`, else by its place.
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> some View {
        let label = label()
        return wrapped { node, context in
            let words = context.child("tabItem").resolve(label).map(\.words).filter { !$0.isEmpty }
            return TabNode(node, title: words.joined(separator: " "), value: nil)
        }
    }
}

extension Node {
    /// What this view is as a tab: the words and the value that the modifiers around it say.
    fileprivate var asTab: (title: String, value: AnyHashable?) {
        var found: (title: String, value: AnyHashable?) = ("", nil)
        var node: Node = self
        // (the id of the element a `ForEach` made it for, where it says no value itself)
        var element: AnyHashable?
        while true {
            if let tab = node as? TabNode {
                found.title = tab.title
                found.value = found.value ?? tab.value
            }
            found.value = found.value ?? (node as? TagNode)?.tag
            element = element ?? (node as? ElementTagNode)?.tag
            guard let inner = (node as? Wrapper)?.content else { return (found.title, found.value ?? element) }
            node = inner
        }
    }
}

/// Views of which one is shown, chosen by the tabs on the edge of the box it lies in.
public struct TabView<SelectionValue: Hashable, Content: View>: Primitive {
    let selection: Binding<SelectionValue>?
    let content: Content
    public init(selection: Binding<SelectionValue>?, @ViewBuilder content: () -> Content) {
        self.selection = selection
        self.content = content()
    }
    func nodes(_ context: Context) -> [Node] {
        let tabs = context.child("tabs").with {
            $0.elementsTagViews = true
            $0.formColumns = false
        }.resolve(content).enumerated().map { index, node in
            let said = node.asTab
            return (node: node, title: said.title, value: said.value ?? AnyHashable(index))
        }
        // (with no selection of the app's the tab view keeps its own)
        let own = context.graph.storage(context.path + "/~tab", initial: AnyHashable?.none)
        let current = selection.map { AnyHashable($0.wrappedValue) } ?? own.value
        // (a value no tab has shows the first)
        let shown = tabs.firstIndex { $0.value == current } ?? 0
        // (the others keep their state, but are not there)
        for (index, tab) in tabs.enumerated() {
            guard let late = tab.node.around(LateNode.self) else { continue }
            if index == shown { late.show() } else { context.graph.keep(under: late.path, alive: false) }
        }
        var bar = context.child("bar")
        bar.environment.place = .plain
        let segments = tabs.enumerated().map { index, tab in
            return Segment(
                label: TextNode(spans: [Span(text: tab.title)], environment: bar.environment), selected: index == shown,
                enabled: context.environment.isEnabled
            ) { [selection] in
                if let selection {
                    if let value = tab.value.base as? SelectionValue { selection.wrappedValue = value }
                } else {
                    own.value = tab.value
                }
            }
        }
        let strip = SegmentedNode(id: bar.path, title: "", segments: segments, environment: bar.environment)
        strip.isTabs = true
        return [
            TabsNode(
                strip: MovedNode(strip, context.placing), shown: tabs.isEmpty ? nil : tabs[shown].node, context.placing)
        ]
    }
}

extension TabView where SelectionValue == Int {
    public init(@ViewBuilder content: () -> Content) { self.init(selection: nil, content: content) }
}

/// The tabs half over the top edge of a box with the view in it (tango tasks/linux/oracle, `h6_tabs_*`).
final class TabsNode: Node {
    private let strip: Node
    private let shown: Node?
    private let mover: Mover
    init(strip: Node, shown: Node?, _ mover: Mover) {
        self.strip = strip
        self.shown = shown
        self.mover = mover
    }
    override var children: [Node] { [strip] + (shown.map { [$0] } ?? []) }
    /// The box's top, and how far in the view lies.
    private static let top = 10.0, above = 27.0, side = 3.0

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let (width, height) = (
            proposal.width.map { max(0, $0 - 2 * Self.side) },
            proposal.height.map { max(0, $0 - Self.above - Self.side) }
        )
        let inner = shown?.size(Proposal(width: width, height: height), measure) ?? .zero
        let tabs = strip.size(Proposal(width: nil, height: nil), measure)
        func fill(_ offered: Double?, _ own: Double) -> Double { offered.flatMap { $0.isFinite ? $0 : nil } ?? own }
        return CGSize(
            width: fill(proposal.width, max(Double(inner.width) + 2 * Self.side, Double(tabs.width))),
            height: fill(proposal.height, Double(inner.height) + Self.above + Self.side))
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let box = mover.frame(
            CGRect(x: rect.minX, y: rect.minY + Self.top, width: rect.width, height: max(0, rect.height - Self.top)))
        canvas.fill(box, canvas.pick((0x000000, 0.031), (0xffffff, 0.031)), radius: 6)
        canvas.border(box, canvas.pick((0x000000, 0.045), (0xffffff, 0.06)), radius: 6, width: 0.5)
        shown?.placeAligned(
            in: CGRect(
                x: rect.minX + Self.side, y: rect.minY + Self.above, width: max(0, rect.width - 2 * Self.side),
                height: max(0, rect.height - Self.above - Self.side)), .center, &canvas)
        let size = strip.size(Proposal(width: nil, height: nil), canvas.measure)
        strip.place(CGRect(origin: CGPoint(x: rect.midX - size.width / 2, y: rect.minY - 1), size: size), &canvas)
    }
}
