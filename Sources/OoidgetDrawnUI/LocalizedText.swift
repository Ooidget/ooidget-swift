public import Foundation

/// Words written in the source: inline Markdown in them is styled, what is inserted is shown as it is. There are no
/// translations: the words are their own.
public struct LocalizedStringKey: ExpressibleByStringInterpolation, Sendable, Equatable {
    /// The words, a private character standing for each value inserted.
    private let format: String
    private let values: [String]
    private static let first: UInt32 = 0xF0000

    public init(_ value: String) { (format, values) = (value, []) }
    public init(stringLiteral value: String) { self.init(value) }
    public init(stringInterpolation: StringInterpolation) {
        (format, values) = (stringInterpolation.format, stringInterpolation.values)
    }

    public struct StringInterpolation: StringInterpolationProtocol {
        var format = ""
        var values: [String] = []
        public init(literalCapacity: Int, interpolationCount: Int) { format.reserveCapacity(literalCapacity) }
        public mutating func appendLiteral(_ literal: String) { format += literal }
        private mutating func insert(_ value: String) {
            format.unicodeScalars.append(Unicode.Scalar(first + UInt32(values.count)) ?? "?")
            values.append(value)
        }
        public mutating func appendInterpolation(_ value: String) { insert(value) }
        public mutating func appendInterpolation<T: BinaryInteger>(_ value: T) {
            // (grouped as the locale does, as on the Mac; fewer than four digits have no groups)
            insert(Int(exactly: value).map { (-999...999).contains($0) } == true ? "\(value)" : value.formatted())
        }
        public mutating func appendInterpolation(_ value: Double) { insert(String(format: "%f", value)) }
        public mutating func appendInterpolation(_ value: CGFloat) { appendInterpolation(Double(value)) }
        public mutating func appendInterpolation(_ value: Float) { appendInterpolation(Double(value)) }
        public mutating func appendInterpolation<T: CVarArg>(_ value: T, specifier: String) {
            insert(String(format: specifier, value))
        }
        public mutating func appendInterpolation<F: FormatStyle>(_ value: F.FormatInput, format: F)
        where F.FormatOutput == String { insert(format.format(value)) }
        @_disfavoredOverload
        public mutating func appendInterpolation<T>(_ value: T) { insert(String(describing: value)) }
        public mutating func appendInterpolation(accessibilityName color: Color) {
            insert(String(describing: color))
        }
        public mutating func appendInterpolation<T: NSObject>(_ value: T, formatter: Formatter? = nil) {
            insert(formatter?.string(for: value) ?? String(describing: value))
        }
        public mutating func appendInterpolation<T: ReferenceConvertible>(_ value: T, formatter: Formatter? = nil) {
            insert(formatter?.string(for: value) ?? String(describing: value))
        }
        public mutating func appendInterpolation(_ date: Date, style: Text.DateStyle) {
            insert(Text(date, style: style).string)
        }
        public mutating func appendInterpolation(
            timerInterval: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true
        ) {
            insert(
                Text(
                    timerInterval: timerInterval, pauseTime: pauseTime, countsDown: countsDown, showsHours: showsHours
                ).string)
        }
    }

    private func filled(_ text: String) -> String {
        guard !values.isEmpty else { return text }
        var result = ""
        for scalar in text.unicodeScalars {
            let number = Int(scalar.value) - Int(Self.first)
            if values.indices.contains(number) {
                result += values[number]
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    /// What stands for a value's mark in an address that cannot have the mark itself; nil for what is no mark.
    static func name(ofMark scalar: Unicode.Scalar) -> String? {
        (first..<0xFFFFE).contains(scalar.value) ? "inserted-value-\(scalar.value)" : nil
    }

    /// The words as they are written, marks and all.
    var key: String { filled(format) }

    var spans: [Span] {
        guard format.contains(where: { "*_`~[\\".contains($0) }) || format.contains("://") || format.contains("www."),
            let styled = try? AttributedString(markdown: format)
        else { return [Span(text: key)] }
        return Text(styled).spans.map { span in
            var span = span
            span.text = filled(span.text)
            if let link = span.link, !values.isEmpty {
                // (a value inserted in an address is there percent-encoded)
                var address = link.absoluteString
                for (number, value) in values.enumerated() {
                    let mark = String(Unicode.Scalar(Self.first + UInt32(number)).map(Character.init) ?? "?")
                    let written = mark.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? mark
                    address = address.replacingOccurrences(of: written, with: value)
                        .replacingOccurrences(of: mark.unicodeScalars.first.flatMap(Self.name) ?? mark, with: value)
                        .replacingOccurrences(of: mark, with: value)
                }
                span.link = URL(string: address) ?? link
            }
            return span
        }
    }
}

extension Text {
    public init(
        _ key: LocalizedStringKey, tableName: String? = nil, bundle: Bundle? = nil, comment: StaticString? = nil
    ) { self.init(spans: key.spans) }
}

// MARK: What a view says of the words in it

extension EnvironmentValues {
    /// A font as the views round its words say it is set. What the words say themselves counts first, and a weight over
    /// bold.
    func said(of font: Font, weight own: Int? = nil, hasNoWeight: Bool = false, isBold ownBold: Bool? = nil) -> Font {
        var font = font
        if let weight = own ?? (hasNoWeight ? nil : weight) {
            font.weight = weight
        } else if ownBold ?? isBold {
            font.weight = max(font.weight, 700)
        }
        if tabular { font.tabular = true }
        if slanted { font.slanted = true }
        return font
    }
}

extension View {
    public func bold(_ isActive: Bool = true) -> some View {
        environment(changing: { $0.isBold = isActive })
    }
    public func italic(_ isActive: Bool = true) -> some View { environment(changing: { $0.slanted = isActive }) }
    public func underline(
        _ isActive: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil
    ) -> some View {
        environment(changing: { $0.underline = Text.Line(isShown: isActive, pattern: pattern, color: color) })
    }
    public func strikethrough(
        _ isActive: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil
    ) -> some View {
        environment(changing: { $0.strikethrough = Text.Line(isShown: isActive, pattern: pattern, color: color) })
    }
    public func baselineOffset(_ offset: CGFloat) -> some View {
        environment(changing: { $0.baselineOffset = offset })
    }
    public func foregroundColor(_ color: Color?) -> some View {
        environment(changing: { $0.foreground = color.map { AnyShapeStyle($0) } })
    }
    public func textCase(_ textCase: Text.Case?) -> some View { environment(changing: { $0.textCase = textCase }) }
    /// How small words may be set, as a part of their size, to fit a limited number of lines.
    public func minimumScaleFactor(_ factor: CGFloat) -> some View {
        environment(changing: { $0.minimumScaleFactor = factor })
    }
}
