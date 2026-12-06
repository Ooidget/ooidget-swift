import Foundation
import OoidgetAppKit

extension Painter {
    /// Words in a view's face, set in the substitute that stands for it.
    mutating func text(_ text: String, x: Double, baseline: Double, font: Font, italic: Bool, _ c: _RGBA) {
        self.text(
            text, x: x, baseline: baseline, size: SubstituteFit.size(font), weight: font.weight,
            family: font.mono ? AdapterFonts.mono : "", italic: italic, c)
    }

    /// What follows is scaled about a point, until `popTransform`.
    mutating func pushTransform(scale: Double, around c: CGPoint) {
        pushTransform((scale, 0, 0, scale, Double(c.x) * (1 - scale), Double(c.y) * (1 - scale)))
    }
}
