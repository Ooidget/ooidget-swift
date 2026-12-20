import OoidgetCoreGraphics

/// How a font's words are set in the substitute that stands for the Mac's face.
enum SubstituteFit {
    /// The line's width on a Mac, the host asked for what was not measured there; nil for a face whose widths are the
    /// host's.
    static func width(_ text: String, _ font: Font, unmeasured: (String) -> Double?) -> Double? {
        guard !font.mono, !font.natural else { return nil }
        return _SystemFace.width(
            text, size: font.size, weight: Double(font.weight), tabular: font.tabular, unmeasured: unmeasured)
    }

    /// The size the substitute is set at: its letters are as tall as the Mac's.
    static func size(_ font: Font) -> Double {
        font.natural ? font.size : _SystemFace.drawnSize(font.size, mono: font.mono)
    }
}
