import OoidgetAppKit

/// The size a substitute face is set at to stand for the Mac's at `font`'s (the table is AppKit's: `_SubstituteFit`).
enum SubstituteFit {
    static func size(_ font: Font) -> Double {
        _SubstituteFit.size(font.size, weight: Double(font.weight), mono: font.mono)
    }
}
