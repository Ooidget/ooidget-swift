import Foundation
import OoidgetCoreGraphics

extension Projection {
    /// How a view `size` large is seen turned by `angle` about the axis through `anchor` (in the view, and `anchorZ` in
    /// front of it), by the rules measured of SwiftUI on the Mac: the view's plane is turned about that point, and the eye
    /// is on the axis through the anchor, as far from the plane as the view's longer side over `perspective`; 0 is no
    /// perspective (a plane turned and looked at from far away). nil: nothing turns, as with an axis of no length.
    static func turning(
        _ angle: Double, about axis: (x: Double, y: Double, z: Double), anchor: CGPoint, anchorZ: Double,
        perspective: Double, size: CGSize
    ) -> Projection? {
        guard axis.x.isFinite, axis.y.isFinite, axis.z.isFinite, angle.isFinite, anchorZ.isFinite, perspective.isFinite
        else { return nil }
        // (scaled by the largest part first, so that an axis of 1e200 does not overflow when squared)
        let largest = max(abs(axis.x), abs(axis.y), abs(axis.z))
        guard largest > 0 else { return nil }
        let (sx, sy, sz) = (axis.x / largest, axis.y / largest, axis.z / largest)
        let length = (sx * sx + sy * sy + sz * sz).squareRoot()
        let (x, y, z) = (sx / length, sy / length, sz / length)
        let (c, s) = (cos(angle), sin(angle))
        let t = 1 - c
        // (Rodrigues' formula)
        let r = [
            c + x * x * t, x * y * t - z * s, x * z * t + y * s,
            y * x * t + z * s, c + y * y * t, y * z * t - x * s,
            z * x * t - y * s, z * y * t + x * s, c + z * z * t,
        ]
        let eye = perspective > 0 ? max(Double(size.width), Double(size.height)) / perspective : 0
        let back = eye > 0 ? 1 / eye : 0
        // (a point of the view, from the anchor, turned: its x and y over 1 less its depth over the eye's distance)
        let turned = Projection([
            r[0], r[1], -anchorZ * r[2],
            r[3], r[4], -anchorZ * r[5],
            -r[6] * back, -r[7] * back, 1 + anchorZ * r[8] * back,
        ])
        let about = CGPoint(x: anchor.x, y: anchor.y)
        return Projection(CGAffineTransform(translationX: -about.x, y: -about.y)).then(turned)
            .then(Projection(CGAffineTransform(translationX: about.x, y: about.y)))
    }
}

/// A view turned in space: what is drawn through its projection, and where that puts the view's box.
final class TurnedNode: Wrapper {
    let turn: @MainActor (CGRect) -> Projection?
    init(_ content: Node, _ turn: @escaping @MainActor (CGRect) -> Projection?) {
        self.turn = turn
        super.init(content)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        guard let projection = turn(rect) else { return content.place(rect, &canvas) }
        canvas.projected(projection) { content.place(rect, &$0) }
    }
    /// The outline of the box `rect` where it is seen: the part of it before the eye, none at all (an empty path) when
    /// none is; nil when the view is not turned.
    func outline(of rect: CGRect) -> ListPath? {
        guard let projection = turn(rect) else { return nil }
        let seen = projection.seenPart(of: rect)
        guard let first = seen.first else { return ListPath() }
        // (a corner where the plane meets the eye's is far off; the host's draw lists take no number beyond 1e7)
        guard seen.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return ListPath() }
        let held = { (v: CGFloat) in Double(min(max(v, -5e6), 5e6)) }
        return ListPath(
            [.move(held(first.x), held(first.y))] + seen.dropFirst().map { .line(held($0.x), held($0.y)) } + [.close])
    }
}

extension View {
    /// The view turned in three dimensions about an axis through `anchor`, and seen in perspective.
    public func rotation3DEffect(
        _ angle: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, anchorZ: CGFloat = 0,
        perspective: CGFloat = 1
    ) -> some View {
        wrapped { node, context in
            let turned = context.mover("rotation3D").value(angle.radians)
            return TurnedNode(node) { rect in
                let about = CGPoint(x: rect.minX + rect.width * anchor.x, y: rect.minY + rect.height * anchor.y)
                // (an anchor in front of the view scales it in perspective even when it is not turned yet)
                guard turned != 0 || (anchorZ != 0 && perspective > 0) else { return nil }
                return Projection.turning(
                    turned, about: (Double(axis.x), Double(axis.y), Double(axis.z)), anchor: about,
                    anchorZ: Double(anchorZ), perspective: Double(perspective), size: rect.size)
            }
        }
    }
}
