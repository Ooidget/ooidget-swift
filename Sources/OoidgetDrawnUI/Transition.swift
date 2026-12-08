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
            context.graph.appear(key, in: inner.path, transition, by: context.animation)
            return TransitionNode(node, key: key, graph: context.graph)
        }
    }
}

final class TransitionNode: Wrapper {
    let key: String
    let graph: Graph

    init(_ content: Node, key: String, graph: Graph) {
        self.key = key
        self.graph = graph
        super.init(content)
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
                bytes: Array(canvas.painter.bytes[drawn]), pictures: canvas.pictures, rect: rect, visible: visible,
                layer: canvas.layer))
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
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let box = isSource ? graph.show(name, key, in: rect, by: animation) : graph.box(of: name) ?? rect
        content.place(box, &canvas)
    }
}

extension View {
    public func transition(_ transition: AnyTransition) -> some View {
        Transitioned(content: self, transition: transition)
    }

    public func matchedGeometryEffect<ID: Hashable>(id: ID, in namespace: Namespace.ID, isSource: Bool = true)
        -> some View
    {
        let name = "\(namespace.value) \(String(reflecting: id))"
        return wrapped { node, context in
            let matched = MatchedNode(node, name: name, isSource: isSource, context: context)
            if isSource { context.graph.source(name, matched.key) }
            return matched
        }
    }
}
