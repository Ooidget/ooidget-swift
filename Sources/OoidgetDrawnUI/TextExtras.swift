import Foundation

/// A value that changes with the clock: a date, a range or a duration a text may format.
public struct TimeDataSource<Value> {
    let value: @Sendable () -> Value
    init(value: @escaping @Sendable () -> Value) { self.value = value }
    public static var currentDate: TimeDataSource<Date> { TimeDataSource<Date> { Date() } }
    public static func dateRange(endingAt date: Date) -> TimeDataSource<Range<Date>> {
        TimeDataSource<Range<Date>> { date.addingTimeInterval(-3600)..<date }
    }
    public static func dateRange(startingAt date: Date) -> TimeDataSource<Range<Date>> {
        TimeDataSource<Range<Date>> { date..<date.addingTimeInterval(3600) }
    }
    public static func durationOffset(to date: Date) -> TimeDataSource<Duration> {
        TimeDataSource<Duration> { Duration.seconds(date.timeIntervalSinceNow) }
    }
}

/// A language the typesetter sets text in besides the one the text is written in.
public struct TypesettingLanguage: Equatable, Sendable {
    private var language: Locale.Language?
    public static var automatic: TypesettingLanguage { TypesettingLanguage() }
    public static func explicit(_ language: Locale.Language) -> TypesettingLanguage {
        TypesettingLanguage(language: language)
    }
}

/// A choice of letter shapes for a font.
public protocol TextVariantPreference {
    static var fixed: FixedTextVariant { get }
    static var sizeDependent: SizeDependentTextVariant { get }
}
extension TextVariantPreference {
    public static var fixed: FixedTextVariant { FixedTextVariant() }
    public static var sizeDependent: SizeDependentTextVariant { SizeDependentTextVariant() }
}
public struct FixedTextVariant: TextVariantPreference {}
public struct SizeDependentTextVariant: TextVariantPreference {}

/// The level of a heading in an accessibility outline.
public enum AccessibilityHeadingLevel: UInt, Equatable, Hashable, Sendable {
    case unspecified = 0
    case h1, h2, h3, h4, h5, h6
}

/// What kind of text accessibility reads a text as.
public struct AccessibilityTextContentType: Equatable, Hashable, Sendable {
    let name: String
    public static var console: AccessibilityTextContentType { .init(name: "console") }
    public static var fileSystem: AccessibilityTextContentType { .init(name: "fileSystem") }
    public static var messaging: AccessibilityTextContentType { .init(name: "messaging") }
    public static var narrative: AccessibilityTextContentType { .init(name: "narrative") }
    public static var plain: AccessibilityTextContentType { .init(name: "plain") }
    public static var sourceCode: AccessibilityTextContentType { .init(name: "sourceCode") }
    public static var spreadsheet: AccessibilityTextContentType { .init(name: "spreadsheet") }
    public static var wordProcessing: AccessibilityTextContentType { .init(name: "wordProcessing") }
}

extension Text {
    /// How a text with mixed writing directions is aligned.
    public struct AlignmentStrategy: Equatable, Hashable, Sendable {
        var kind: Int
        public static var `default`: AlignmentStrategy { .init(kind: 0) }
        public static var layoutBased: AlignmentStrategy { .init(kind: 1) }
        public static var writingDirectionBased: AlignmentStrategy { .init(kind: 2) }
    }
    /// How text that may change with the clock is written.
    public struct DateStyle: Codable, Equatable, Sendable {
        enum Kind: String, Codable, Sendable { case date, time, relative, offset, timer }
        var kind: Kind
        public static var date: DateStyle { .init(kind: .date) }
        public static var time: DateStyle { .init(kind: .time) }
        public static var relative: DateStyle { .init(kind: .relative) }
        public static var offset: DateStyle { .init(kind: .offset) }
        public static var timer: DateStyle { .init(kind: .timer) }
    }
    /// A text's size relative to the surrounding text.
    public struct Scale: Equatable, Hashable, Sendable {
        var kind: Int
        public static var `default`: Scale { .init(kind: 0) }
        public static var secondary: Scale { .init(kind: 1) }
    }
    /// How a text of one writing direction is placed among others.
    public struct WritingDirectionStrategy: Equatable, Hashable, Sendable {
        var kind: Int
        public static var `default`: WritingDirectionStrategy { .init(kind: 0) }
        public static var layoutBased: WritingDirectionStrategy { .init(kind: 1) }
        public static var contentBased: WritingDirectionStrategy { .init(kind: 2) }
    }

    public init<T: FormatStyle>(_ input: T.FormatInput, format: T)
    where
        T.FormatInput: Equatable,
        T.FormatOutput == String
    {
        self.init(verbatim: format.format(input))
    }
    public init<T: FormatStyle>(_ input: T.FormatInput, format: T)
    where
        T.FormatInput: Equatable,
        T.FormatOutput == AttributedString
    {
        self.init(format.format(input))
    }
    public init<T, U: DiscreteFormatStyle>(_ data: TimeDataSource<T>, format: U)
    where
        T == U.FormatInput,
        U.FormatOutput == String
    {
        self.init(verbatim: format.format(data.value()))
    }
    public init<T, U: DiscreteFormatStyle>(_ data: TimeDataSource<T>, format: U)
    where
        T == U.FormatInput,
        U.FormatOutput == AttributedString
    {
        self.init(format.format(data.value()))
    }
    public init<T: NSObject>(_ object: T, formatter: Formatter) {
        self.init(verbatim: formatter.string(for: object) ?? "")
    }
    public init<T: ReferenceConvertible>(_ object: T, formatter: Formatter) {
        self.init(verbatim: formatter.string(for: object) ?? "")
    }
    public init(_ image: Image) {
        self.init(verbatim: image.symbol)
    }
    public init(_ dates: ClosedRange<Date>) {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        self.init(
            verbatim: "\(formatter.string(from: dates.lowerBound)) – \(formatter.string(from: dates.upperBound))")
    }
    public init(_ interval: DateInterval) {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        self.init(
            verbatim: "\(formatter.string(from: interval.start)) – \(formatter.string(from: interval.end))")
    }
    public init(_ date: Date, style: Text.DateStyle) {
        switch style.kind {
        case .date:
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            self.init(verbatim: formatter.string(from: date))
        case .time:
            let formatter = DateFormatter()
            formatter.dateStyle = .none
            formatter.timeStyle = .short
            self.init(verbatim: formatter.string(from: date))
        case .relative, .offset:
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            self.init(verbatim: formatter.string(from: date))
        case .timer:
            self.init(verbatim: Text.clock(date.timeIntervalSinceNow))
        }
    }
    public init(
        timerInterval: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true
    ) {
        let end = pauseTime ?? timerInterval.upperBound
        let interval = countsDown ? end.timeIntervalSince(timerInterval.lowerBound) : end.timeIntervalSinceNow
        self.init(verbatim: Text.clock(interval, showsHours: showsHours))
    }
    static func clock(_ interval: TimeInterval, showsHours: Bool = true) -> String {
        let total = max(0, Int(interval.rounded(.down)))
        let (hours, minutes, seconds) = (total / 3600, (total % 3600) / 60, total % 60)
        return showsHours
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds) : String(format: "%d:%02d", minutes, seconds)
    }
}
