import Foundation
import OoidgetAppKit

/// How a view comes and goes in an animated change.
public struct AnyTransition: Sendable, Equatable {
    /// What a transition does to a view that is not there at all: how it is when it is, `presence` 1, is as it is.
    enum Effect: Sendable, Equatable {
        case opacity
        case scale(Double, x: Double, y: Double)
        case offset(Double, Double)
        /// Off by its own width or height.
        case move(Edge)
    }

    var insertion: [Effect]
    var removal: [Effect]

    init(_ effects: [Effect]) { (insertion, removal) = (effects, effects) }

    public static let identity = AnyTransition([])
    public static let opacity = AnyTransition([.opacity])
    /// In from the leading edge, out past the trailing one.
    public static let slide = asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .trailing))
    public static func move(edge: Edge) -> AnyTransition { AnyTransition([.move(edge)]) }
    public static func scale(scale: CGFloat = 0, anchor: UnitPoint = .center) -> AnyTransition {
        AnyTransition([.scale(Double(scale), x: anchor.x, y: anchor.y)])
    }
    public static var scale: AnyTransition { scale() }
    public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition {
        AnyTransition([.offset(Double(x), Double(y))])
    }
    public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition {
        var result = insertion
        result.removal = removal.removal
        return result
    }
    public func combined(with other: AnyTransition) -> AnyTransition {
        var result = self
        result.insertion += other.insertion
        result.removal += other.removal
        return result
    }
}

/// What a transition makes of a view in `rect` at a presence from 0 (gone) to 1 (there), which a spring may overshoot:
/// scaled about its anchors, then moved, and seen this much.
struct TransitionLook {
    var opacity = 1.0
    var shift = CGSize.zero
    var scales: [(by: Double, around: CGPoint)] = []

    init(_ effects: [AnyTransition.Effect], presence: Double, in rect: CGRect) {
        let missing = 1 - presence
        for effect in effects {
            switch effect {
            case .opacity: opacity *= min(max(presence, 0), 1)
            case .scale(let scale, let x, let y):
                let anchor = CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
                scales.append((1 - (1 - scale) * missing, anchor))
            case .offset(let x, let y):
                shift.width += x * missing
                shift.height += y * missing
            case .move(let edge):
                if edge == .top { shift.height -= rect.height * missing }
                if edge == .bottom { shift.height += rect.height * missing }
                if edge == .leading { shift.width -= rect.width * missing }
                if edge == .trailing { shift.width += rect.width * missing }
            }
        }
    }
}

extension PaintCanvas {
    /// What `draw` draws, looking as the transition has it.
    mutating func transitioned(_ look: TransitionLook, _ draw: (inout PaintCanvas) -> Void) {
        if look.opacity < 1 { painter.pushOpacity(look.opacity) }
        if look.shift != .zero { painter.pushTransform((1, 0, 0, 1, look.shift.width, look.shift.height)) }
        for scale in look.scales { painter.pushTransform(scale: scale.by, around: scale.around) }
        draw(&self)
        for _ in look.scales { painter.popTransform() }
        if look.shift != .zero { painter.popTransform() }
        if look.opacity < 1 { painter.popOpacity() }
    }
}

/// A view as it was last drawn, for it to be shown going once it is gone.
struct Likeness {
    let bytes: [UInt8]
    /// Where they were in their frame.
    let range: Range<Int>
    let pictures: Set<String>
    let rect: CGRect
    let visible: CGRect
    let layer: Int
}

/// A view with a transition: there, coming, or going.
struct Presence {
    var transition: AnyTransition
    /// The path its content is under, and the frame it was first found in.
    let scope: String
    let born: Int
    var motion = Motion([1])
    var leaving = false
    var likeness: Likeness?
}

/// A view with a way of coming and going.
struct Transitioned<Content: View>: Primitive {
    let content: Content
    let transition: AnyTransition

    func nodes(_ context: Context) -> [Node] {
        let inner = context.child("transition")
        let nodes = inner.resolve(content)
        // (a view given a new id is another view: it goes as the new one comes)
        let identity = (content as? any IdentityBearing).map { "/" + Context.step($0.identity) } ?? ""
        return nodes.enumerated().map { index, node in
            let key = inner.path + identity + "/~\(index)"
            if context.graph.appear(key, in: inner.path, transition, by: context.animation) {
                node.membersComeWithAnother(in: context.graph)
            }
            return TransitionNode(node, key: key, graph: context.graph)
        }
    }
}

/// One thing an `if`, a `ForEach` or an `.id()` holds: where that is, and which.
struct Member: Hashable {
    let site: String
    let name: String
}

/// A member on its way in, or out as copies of what it drew.
struct Fade {
    var motion: Motion
    /// The frame it began in.
    var born: Int
    var copies: [Likeness] = []
}

/// Where a member's node was drawn in a frame.
struct Drawing {
    let member: Member
    let traits: Traits?
    let bytes: Range<Int>
    let rect: CGRect
    let visible: CGRect
    let layer: Int
}

/// What a node, and the modifiers around it, say about how it comes and goes.
final class Traits {
    /// It has a way of its own: a `.transition`, or a matched name, which moves from the old view to the new (a copy
    /// left fading where the old was would show both).
    let ownWay: Bool
    /// Its `.transaction`, which what is outside cannot see.
    let change: ((inout Transaction) -> Void)?

    init(ownWay: Bool, change: ((inout Transaction) -> Void)?) {
        self.ownWay = ownWay
        self.change = change
    }
}

extension Traits? {
    /// What a change by `animation` goes by, for a node with these.
    func animation(_ animation: Animation?) -> Animation? {
        guard let change = self?.change else { return animation }
        var transaction = Transaction(animation: animation)
        change(&transaction)
        return transaction.effective
    }
}

extension Node {
    /// Not one that its container takes apart, nor one with a way of its own.
    fileprivate var fadesByDefault: Bool {
        // (all final: their types are compared, which is quicker than a cast, for this is asked of every row)
        let kind = ObjectIdentifier(type(of: self))
        return kind != ObjectIdentifier(SectionNode.self) && kind != ObjectIdentifier(TabNode.self)
            && kind != ObjectIdentifier(GridRowNode.self) && kind != ObjectIdentifier(ItemNode.self)
            && traits?.ownWay != true
    }

    /// What is inside a member that fades in does not come in by itself.
    fileprivate func comesWithAnother(in graph: Graph) {
        if let inner = self as? TransitionNode { graph.comesWithAnother(inner.key) }
        for child in children { child.comesWithAnother(in: graph) }
    }

    /// The members drawn inside a view that comes in by a transition of its own come with it.
    fileprivate func membersComeWithAnother(in graph: Graph) {
        if let inner = self as? FadeNode { graph.staysWithAnother(inner.member) }
        for child in children { child.membersComeWithAnother(in: graph) }
    }
}

// A view that comes or goes in an animated change with no `.transition` of its own fades, as SwiftUI's does (R11's
// "(none)": opacity is the progress).
extension Context {
    /// `view`, which this place holds by a condition or an id, as its one member `name`. Nil holds nothing.
    func holding(_ view: (any View)?, as name: String) -> [Node] {
        let nodes = view.map { child(name).resolve($0) } ?? []
        guard !environment.collectsItems else { return nodes }
        let member = Member(site: path, name: name)
        let fading = nodes.map { $0.fading(as: member, graph) }
        if graph.holds(path, view == nil ? [] : [name], by: animation).contains(name) { comes(fading[...], as: member) }
        return fading
    }

    /// The nodes of a member that was not here at the last frame.
    func comes(_ nodes: ArraySlice<Node>, as member: Member) {
        for case let node as FadeNode in nodes {
            graph.comes(member, by: node.traits.animation(animation))
            node.content.comesWithAnother(in: graph)
        }
    }
}

extension Node {
    /// This node, to be faded as part of `member` if it fades at all.
    func fading(as member: Member, _ graph: Graph) -> Node {
        fadesByDefault ? FadeNode(self, member: member, graph: graph) : self
    }
}

/// A node of a member: faded while that comes, and noted where it is drawn, for when it goes.
final class FadeNode: Wrapper {
    let member: Member
    let graph: Graph
    private let first: Double
    /// What the content said of itself. A `.transaction` outside stamps this node too, but the change it goes by here
    /// has that one in it already.
    private let within: Traits?

    init(_ content: Node, member: Member, graph: Graph) {
        self.member = member
        self.graph = graph
        first = content.priority
        within = content.traits
        super.init(content)
    }

    // (stacks ask as they sort, over and over: asked once here rather than down through the content each time)
    override var priority: Double { first }

    // (it sizes as its content, which remembers: a second memory for every row would only cost)
    override func size(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { content.size(proposal, measure) }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let seen = graph.fading(member)
        if let seen { canvas.painter.pushOpacity(min(max(seen, 0), 1)) }
        let start = canvas.painter.bytes.count
        content.place(rect, &canvas)
        graph.drew(
            Drawing(
                member: member, traits: within, bytes: start..<canvas.painter.bytes.count, rect: rect,
                visible: canvas.visible, layer: canvas.layer))
        if seen != nil { canvas.painter.popOpacity() }
    }
}

final class TransitionNode: Wrapper {
    let key: String
    let graph: Graph

    init(_ content: Node, key: String, graph: Graph) {
        self.key = key
        self.graph = graph
        super.init(content)
        traits = Traits(ownWay: true, change: content.traits?.change)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let (transition, presence) = graph.transition(of: key) else { return content.place(rect, &canvas) }
        let visible = canvas.visible
        var drawn = 0..<0
        canvas.transitioned(TransitionLook(transition.insertion, presence: presence, in: rect)) { canvas in
            let start = canvas.painter.bytes.count
            content.place(rect, &canvas)
            drawn = start..<canvas.painter.bytes.count
        }
        // (the pictures named so far hold its own)
        graph.drew(
            key,
            Likeness(
                bytes: Array(canvas.painter.bytes[drawn]), range: drawn, pictures: canvas.pictures, rect: rect,
                visible: visible, layer: canvas.layer))
    }
}

extension PaintCanvas {
    /// The views that are going, each where it was, over what is there now.
    mutating func drawLeaving(_ going: [(Likeness, AnyTransition, Double)]) {
        for (likeness, transition, presence) in going {
            layer = likeness.layer
            pictures.formUnion(likeness.pictures)
            clipped(likeness.visible) { canvas in
                let look = TransitionLook(transition.removal, presence: presence, in: likeness.rect)
                canvas.transitioned(look) { $0.painter.append(likeness.bytes, reaching: likeness.rect) }
            }
        }
    }
}

/// A view of a matched name. A source shows in its own box, coming from where the name's source last was; a view that
/// is not a source shows in the box of the one that is.
final class MatchedNode: Wrapper {
    let name: String
    let key: String
    let isSource: Bool
    let graph: Graph
    let animation: Animation?

    init(_ content: Node, name: String, isSource: Bool, context: OoidgetDrawnUI.Context) {
        self.name = name
        self.isSource = isSource
        key = context.path + "/~matched"
        graph = context.graph
        animation = context.animation
        super.init(content)
        traits = Traits(ownWay: true, change: content.traits?.change)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        // (its motion is from a place to a place of the whole layout: what moves the containers is left out of it)
        let shift = graph.layout.shift
        let target = rect.offsetBy(dx: -shift.x, dy: -shift.y)
        let box = isSource ? graph.show(name, key, in: target, by: animation) : graph.box(of: name) ?? target
        let outside = graph.layout.anchor(at: box.origin)
        let moved = canvas.shift
        canvas.shift = .zero
        content.place(box, &canvas)
        canvas.shift = moved
        graph.layout.leave(outside)
    }
}

/// What of a view `matchedGeometryEffect` carries from the source to the others.
public struct MatchedGeometryProperties: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let position = MatchedGeometryProperties(rawValue: 1 << 0)
    public static let size = MatchedGeometryProperties(rawValue: 1 << 1)
    public static let frame: MatchedGeometryProperties = [.position, .size]
}

extension View {
    @_disfavoredOverload public func transition(_ transition: AnyTransition) -> some View {
        Transitioned(content: self, transition: transition)
    }
    public func transition<T: Transition>(_ transition: T) -> some View {
        Transitioned(content: self, transition: AnyTransition(transition))
    }

    public func matchedGeometryEffect<ID: Hashable>(
        id: ID, in namespace: Namespace.ID, properties: MatchedGeometryProperties = .frame,
        anchor: UnitPoint = .center, isSource: Bool = true
    ) -> some View {
        let name = "\(namespace.value) \(String(reflecting: id))"
        return wrapped { node, context in
            let matched = MatchedNode(node, name: name, isSource: isSource, context: context)
            if isSource { context.graph.source(name, matched.key) }
            return matched
        }
    }
}
