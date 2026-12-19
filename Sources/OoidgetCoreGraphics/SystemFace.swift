import Foundation

/// How wide the Mac's system face sets a line, from what macOS gives for each character and each pair (`SystemWidths`): to
/// a hundredth of a point up to 17 pt, and about as near above. The substitute is drawn to that width (the draw list's
/// `fittedText`), so boxes and line breaks are the Mac's though the letters' shapes are not. Public for what measures
/// text without AppKit's fonts, and has to find what they draw.
public enum _SystemFace {
    /// The size the substitute is set at: its capitals and small letters are then as tall as the Mac's.
    private static let drawnScale = 0.982
    /// JetBrains Mono's, so that its advance is SF Mono's.
    private static let monospacedScale = 1.0303

    public static func drawnSize(_ size: Double, mono: Bool) -> Double { size * (mono ? monospacedScale : drawnScale) }

    private struct Numbers: Sendable {
        var index: [UInt32: Int] = [:]
        /// The first 128 characters' numbers, or -1: most text needs no more.
        var ascii = [Int](repeating: -1, count: 128)
        var count = 0
        var advances: [Int16] = []
        var pairs: [Int: SIMD4<Double>] = [:]

        init() {
            let characters = Array(SystemWidths.characters.unicodeScalars)
            count = characters.count
            for (number, character) in characters.enumerated() {
                index[character.value] = number
                if character.value < 128 { ascii[Int(character.value)] = number }
            }
            // (a space that is not broken at)
            index[0xa0] = ascii[32]
            func bytes(_ text: String) -> [UInt8] { [UInt8](Data(base64Encoded: text) ?? Data()) }
            func number(_ bytes: [UInt8], _ at: Int) -> Int16 {
                Int16(bitPattern: UInt16(bytes[at]) | UInt16(bytes[at + 1]) << 8)
            }
            let widths = bytes(SystemWidths.advances)
            advances = stride(from: 0, to: widths.count, by: 2).map { number(widths, $0) }
            let kept = bytes(SystemWidths.pairs)
            for at in stride(from: 0, to: kept.count, by: 10) {
                pairs[Int(kept[at]) * count + Int(kept[at + 1])] = SIMD4(
                    (0..<4).map { Double(number(kept, at + 2 + 2 * $0)) })
            }
        }
    }
    private static let numbers = Numbers()

    /// The width of a line at `size` and `weight` (CSS: 100 to 900). `tabular`: digits are as wide as a zero. Stretches of
    /// characters that were not measured are as wide as `unmeasured` says (the host, at `drawnSize`); nil when it cannot.
    public static func width(
        _ text: String, size: Double, weight: Double, tabular: Bool = false, unmeasured: (String) -> Double?
    ) -> Double? {
        func known(_ text: String) -> Double? { measured(text, size: size, weight: weight, tabular: tabular) }
        if let width = known(text) { return width }
        /// How much narrower the Mac's letters are than the substitute's, by a word of measured ones.
        func ratio() -> Double {
            let word = "Handgloves"
            guard let here = unmeasured(word), here > 0, let there = known(word) else { return 1 }
            return there / here
        }
        var (sum, run, other) = (0.0, "", "")
        func endRun() {
            sum += known(run) ?? 0
            run = ""
        }
        func endOther() -> Bool {
            guard !other.isEmpty else { return true }
            guard let width = unmeasured(other) else { return false }
            sum += width * (other.unicodeScalars.allSatisfy(isLettered) ? ratio() : 1)
            other = ""
            return true
        }
        for character in text {
            let own = String(character)
            // (a letter and its accent written apart are the letter with it)
            let whole = own.unicodeScalars.count > 1 ? own.precomposedStringWithCanonicalMapping : own
            if known(whole) != nil {
                guard endOther() else { return nil }
                run += whole
            } else {
                endRun()
                other += own
            }
        }
        endRun()
        return endOther() ? sum : nil
    }

    /// Letters of the scripts drawn as Latin is (Greek, Cyrillic): they are as much narrower at large sizes.
    private static func isLettered(_ scalar: Unicode.Scalar) -> Bool {
        // (and the accents written after them)
        (0x300..<0x370).contains(scalar.value)
            || (0x100..<0x590).contains(scalar.value) && scalar.properties.isAlphabetic
    }

    /// nil where the line holds a character that was not measured.
    private static func measured(_ text: String, size: Double, weight: Double, tabular: Bool) -> Double? {
        let numbers = numbers
        let (display, room) = face(size)
        let step = (min(max(weight, 100), 900) - 100) / 100
        let (light, part) = (min(Int(step), 7), step - Double(min(Int(step), 7)))
        let count = numbers.count
        func advance(_ character: Int) -> Double {
            func at(_ row: Int) -> Double { Double(numbers.advances[row * count + character]) }
            func of(_ weight: Int) -> Double { at(2 * weight) * (1 - display) + at(2 * weight + 1) * display }
            return of(light) * (1 - part) + of(light + 1) * part
        }
        let bold = min(max((weight - 400) / 300, 0), 1)
        let share = SIMD4((1 - bold) * (1 - display), (1 - bold) * display, bold * (1 - display), bold * display)
        let zero = numbers.ascii[48]
        var sum = 0.0
        var characters = 0.0
        var before = -1
        for scalar in text.unicodeScalars {
            let value = scalar.value
            let found = value < 128 ? numbers.ascii[Int(value)] : numbers.index[value] ?? -1
            guard found >= 0 else { return nil }
            let isDigit = tabular && (48...57).contains(value)
            sum += advance(isDigit ? zero : found)
            if before >= 0, !isDigit, let pair = numbers.pairs[before * count + found] { sum += (pair * share).sum() }
            characters += 1
            before = isDigit ? -1 : found
        }
        return (sum / 10_000 + room * characters) * size
    }

    /// Where the letter after `start` stands in a line drawn `width` wide: as far as `natural`, the substitute's own width,
    /// puts it, and the gaps before it widened as the host widens them. nil when there is no such width.
    package static func offset(
        after start: String, in line: String, width: Double, tabular: Bool = false, natural: (String) -> Double?
    ) -> Double? {
        // (digits of one width are all as wide as one of them; the gaps take what that one is out by)
        func set(_ text: String) -> Double? {
            natural(tabular ? String(text.map { $0.isASCII && $0.isNumber ? "0" : $0 }) : text)
        }
        let (before, count) = (start.count, line.count)
        guard before > 0 else { return 0 }
        guard before < count else { return width }
        guard let whole = set(line), let part = set(start) else { return nil }
        return part + (width - whole) / Double(count - 1) * Double(before)
    }

    /// How far a size's letters are to the display face's, and the room after each: between the measured sizes.
    private static func face(_ size: Double) -> (display: Double, room: Double) {
        let sizes = SystemWidths.sizes
        guard let after = sizes.firstIndex(where: { $0.size >= size }) else {
            return (sizes[sizes.count - 1].display, sizes[sizes.count - 1].room)
        }
        guard after > 0 else { return (sizes[0].display, sizes[0].room) }
        let (low, high) = (sizes[after - 1], sizes[after])
        let part = (size - low.size) / (high.size - low.size)
        return (low.display + (high.display - low.display) * part, low.room + (high.room - low.room) * part)
    }
}
