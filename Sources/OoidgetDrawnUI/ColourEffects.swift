import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

// MARK: The colours of a view changed

extension View {
    /// Every colour the view draws, changed as the effect says (made when the view is placed: a colour may go by the
    /// appearance); for a view in a view, the inner one first.
    private func colourEffect(_ effect: @escaping @MainActor (PaintCanvas) -> ColourEffect) -> some View {
        wrapped { node, _ in
            AroundNode(node) { node, rect, canvas in
                canvas.painter.pushColourEffect(effect(canvas))
                node.place(rect, &canvas)
                canvas.painter.popColourEffect()
            }
        }
    }

    /// Adds `amount` to each colour's red, green and blue.
    public func brightness(_ amount: Double) -> some View { colourEffect { _ in .brightness(amount) } }
    /// Moves each colour's red, green and blue from a middle gray, by `amount` times how far they were.
    public func contrast(_ amount: Double) -> some View { colourEffect { _ in .contrast(amount) } }
    /// 0 makes the colours gray, 1 leaves them as they are, and more makes them stronger.
    public func saturation(_ amount: Double) -> some View { colourEffect { _ in .saturation(amount) } }
    /// 1 makes the colours gray, 0 leaves them as they are.
    public func grayscale(_ amount: Double) -> some View {
        colourEffect { _ in .saturation(1 - min(max(amount, 0), 1)) }
    }
    public func hueRotation(_ angle: Angle) -> some View { colourEffect { _ in .hueRotation(radians: angle.radians) } }
    public func colorInvert() -> some View { colourEffect { _ in .invert } }
    public func colorMultiply(_ color: Color) -> some View { colourEffect { .multiply($0.rgba(color)) } }
}
