import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

extension Backdrop {
    /// `.glassEffect` on a shape this size.
    static func glass(_ glass: Glass, dark: Bool, size: CGSize) -> Backdrop {
        .glass(clear: glass.isClear, dark: dark, side: Double(min(size.width, size.height)))
    }
}

/// A rounded rectangle, or the outline of a shape that is not one.
struct Outline {
    var rect: CGRect
    var radius: Double
    var continuous: Bool
    var path: ListPath

    init(_ rect: CGRect, radius: Double, continuous: Bool = false) {
        self.rect = rect
        self.radius = max(0, min(radius, rect.width / 2, rect.height / 2))
        self.continuous = continuous
        path = .rounded(rect, self.radius, continuous: continuous)
    }

    init(_ shape: any Shape, in rect: CGRect) {
        if shape is Circle {
            let side = min(rect.width, rect.height)
            let square = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
            self.init(square, radius: side / 2)
            return
        }
        let radius = Double(shape._cornerRadius)
        self.init(rect, radius: radius, continuous: shape._continuousCorners)
        guard radius < 0 else { return }
        // (a shape of its own, a circle say: no radius to give)
        path = ListPath(cgPath: shape.placed(in: rect).cgPath)
        self.radius = -1
    }
}

extension PaintCanvas {
    /// What is under the outline, shown through glass or a material.
    mutating func backdrop(_ outline: Outline, _ backdrop: Backdrop) {
        guard outline.rect.width > 0, outline.rect.height > 0 else { return }
        if backdrop.edge.alpha > 0 {
            // (outside the shape, where it can be, so that it is not part of what the glass shows)
            let outer = outline.rect.insetBy(dx: -0.25, dy: -0.25)
            painter.stroke(
                outline.radius < 0
                    ? outline.path
                    : .rounded(outer, outline.radius + 0.25, continuous: outline.continuous, grownBy: 0.25),
                backdrop.edge, width: 0.5)
        }
        painter.glass(outline.path.lines, backdrop)
        box("glass", "", outline.rect)
    }

    /// A panel that floats over the window, a menu or a popover: its shadow outside it, the material, an edge.
    mutating func floatingPanel(
        _ panel: CGRect, _ material: _MaterialKind, radius: Double, shadow: (alpha: Double, blur: Double, y: Double)
    ) {
        let outline = Outline(panel, radius: radius)
        outside(outline) { $0.shadow(panel, radius: radius, alpha: shadow.alpha, blur: shadow.blur, y: shadow.y) }
        backdrop(outline, .panel(material, dark: appearance._isDark))
        border(panel, pick((0x000000, 0.1), (0xffffff, 0.14)), radius: radius, width: 0.5)
    }

    /// What `draw` draws, kept out of the outline: a shadow cast around glass must not be seen through it.
    mutating func outside(_ outline: Outline, _ draw: (inout PaintCanvas) -> Void) {
        let far = outline.rect.insetBy(dx: -200, dy: -200)
        var around = ListPath.rounded(far, 0)
        around.verbs += outline.path.verbs
        around.evenOdd = true
        painter.clip(around)
        draw(&self)
        painter.unclip()
    }
}

/// A view on glass: what is under its shape is shown through it, and the view is drawn over.
final class GlassNode: Wrapper {
    let glass: Glass
    let shape: any Shape
    private let mover: Mover

    init(_ content: Node, glass: Glass, shape: any Shape, mover: Mover) {
        self.mover = mover
        self.glass = glass
        self.shape = shape
        super.init(content)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let shown = mover.frame(rect)
        if !glass.isIdentity {
            let outline = Outline(shape, in: shown)
            // (the shadow falls outside the glass, where the material cannot show it)
            let dark = canvas.appearance._isDark
            canvas.outside(outline) { around in
                around.shadow(
                    outline.rect, radius: max(0, outline.radius), alpha: dark ? 0.32 : 0.10, blur: 16, y: 5)
            }
            canvas.backdrop(outline, .glass(glass, dark: dark, size: shown.size))
        }
        content.place(rect, &canvas)
    }
}
