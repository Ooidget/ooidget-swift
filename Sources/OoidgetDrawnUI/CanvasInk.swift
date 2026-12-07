import OoidgetAppKit

extension PaintCanvas {
    /// The colour of words and symbols: over a selection, the label colours and the tint give way to the selection's
    /// ink, at their strength; a colour the view chose itself stays.
    func ink(_ color: Color, tint: Color?) -> _RGBA {
        let rgba = rgba(color, tint: tint)
        guard let emphasis, color.givesWayToSelection else { return rgba }
        // (the label colour's own strength, 0.85, is full ink on a selection; fainter ones keep their share)
        return _RGBA(emphasis.red, emphasis.green, emphasis.blue, min(1, max(rgba.alpha / 0.85, 0.7)))
    }
}
