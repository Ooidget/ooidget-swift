import Foundation

/// The system's formats for dates that move with the clock.
public enum SystemFormatStyle {
    /// A date written as an offset from now.
    public struct DateOffset: FormatStyle, DiscreteFormatStyle, Codable, Equatable, Hashable {
        public typealias FormatInput = Date
        public typealias FormatOutput = AttributedString
        var target: Date
        var allowedFields: Set<Date.ComponentsFormatStyle.Field>
        var maxFieldCount: Int
        var sign: NumberFormatStyleConfiguration.SignDisplayStrategy
        var calendar = Calendar.current
        var locale = Locale.current

        public init(
            to date: Date, allowedFields: Set<Date.ComponentsFormatStyle.Field> = [], maxFieldCount: Int = 0,
            sign: NumberFormatStyleConfiguration.SignDisplayStrategy = .automatic
        ) {
            target = date
            self.allowedFields = allowedFields
            self.maxFieldCount = maxFieldCount
            self.sign = sign
        }
        public func calendar(_ calendar: Calendar) -> DateOffset {
            var copy = self
            copy.calendar = calendar
            return copy
        }
        public func locale(_ locale: Locale) -> DateOffset {
            var copy = self
            copy.locale = locale
            return copy
        }
        public func format(_ value: Date) -> AttributedString {
            AttributedString(Text.clock(value.timeIntervalSince(target)))
        }
        public func input(after date: Date) -> Date? { date.addingTimeInterval(60) }
        public func input(before date: Date) -> Date? { date.addingTimeInterval(-60) }
        public func discreteInput(after date: Date) -> Date? { input(after: date) }
        public func discreteInput(before date: Date) -> Date? { input(before: date) }
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let interval = try container.decode(Double.self) ?? 0
            self.init(to: Date(timeIntervalSinceReferenceDate: interval))
        }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(target.timeIntervalSinceReferenceDate)
        }
    }

    /// A date written in relation to another.
    public struct DateReference: FormatStyle, DiscreteFormatStyle, Codable, Equatable, Hashable {
        public typealias FormatInput = Date
        public typealias FormatOutput = AttributedString
        var target: Date
        var allowedFields: Set<Date.RelativeFormatStyle.Field>
        var maxFieldCount: Int
        var thresholdField: Date.RelativeFormatStyle.Field
        var calendar = Calendar.current
        var locale = Locale.current

        public init(
            to date: Date, allowedFields: Set<Date.RelativeFormatStyle.Field> = [], maxFieldCount: Int = 0,
            thresholdField: Date.RelativeFormatStyle.Field = .day
        ) {
            target = date
            self.allowedFields = allowedFields
            self.maxFieldCount = maxFieldCount
            self.thresholdField = thresholdField
        }
        public func calendar(_ calendar: Calendar) -> DateReference {
            var copy = self
            copy.calendar = calendar
            return copy
        }
        public func locale(_ locale: Locale) -> DateReference {
            var copy = self
            copy.locale = locale
            return copy
        }
        public func format(_ value: Date) -> AttributedString {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = locale
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return AttributedString(formatter.string(from: value))
        }
        public func input(after date: Date) -> Date? { date.addingTimeInterval(86_400) }
        public func input(before date: Date) -> Date? { date.addingTimeInterval(-86_400) }
        public func discreteInput(after date: Date) -> Date? { input(after: date) }
        public func discreteInput(before date: Date) -> Date? { input(before: date) }
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let interval = try container.decode(Double.self) ?? 0
            self.init(to: Date(timeIntervalSinceReferenceDate: interval))
        }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(target.timeIntervalSinceReferenceDate)
        }
    }

    /// A stopwatch counting up from a start.
    public struct Stopwatch: FormatStyle, DiscreteFormatStyle, Codable, Equatable, Hashable {
        public typealias FormatInput = Date
        public typealias FormatOutput = AttributedString
        var start: Date
        var showsHours: Bool
        var maxFieldCount: Int
        var maxPrecision: Duration
        var locale = Locale.current

        public init(
            startingAt start: Date, showsHours: Bool = true, maxFieldCount: Int = 2,
            maxPrecision: Duration = .seconds(1)
        ) {
            self.start = start
            self.showsHours = showsHours
            self.maxFieldCount = maxFieldCount
            self.maxPrecision = maxPrecision
        }
        public func locale(_ locale: Locale) -> Stopwatch {
            var copy = self
            copy.locale = locale
            return copy
        }
        public func format(_ value: Date) -> AttributedString {
            AttributedString(Text.clock(value.timeIntervalSince(start), showsHours: showsHours))
        }
        public func input(after date: Date) -> Date? { date.addingTimeInterval(1) }
        public func input(before date: Date) -> Date? { date.addingTimeInterval(-1) }
        public func discreteInput(after date: Date) -> Date? { input(after: date) }
        public func discreteInput(before date: Date) -> Date? { input(before: date) }
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let interval = try container.decode(Double.self) ?? 0
            self.init(startingAt: Date(timeIntervalSinceReferenceDate: interval))
        }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(start.timeIntervalSinceReferenceDate)
        }
    }

    /// A timer counting up or down through a range of dates.
    public struct Timer: FormatStyle, DiscreteFormatStyle, Codable, Equatable, Hashable {
        public typealias FormatInput = Date
        public typealias FormatOutput = AttributedString
        var range: Range<Date>
        var countingDown: Bool
        var showsHours: Bool
        var maxFieldCount: Int
        var maxPrecision: Duration
        var locale = Locale.current

        public init(
            countingDownIn range: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 2,
            maxPrecision: Duration = .seconds(1)
        ) {
            self.range = range
            countingDown = true
            self.showsHours = showsHours
            self.maxFieldCount = maxFieldCount
            self.maxPrecision = maxPrecision
        }
        public init(
            countingUpIn range: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 2,
            maxPrecision: Duration = .seconds(1)
        ) {
            self.range = range
            countingDown = false
            self.showsHours = showsHours
            self.maxFieldCount = maxFieldCount
            self.maxPrecision = maxPrecision
        }
        public func locale(_ locale: Locale) -> Timer {
            var copy = self
            copy.locale = locale
            return copy
        }
        public func format(_ value: Date) -> AttributedString {
            let interval =
                countingDown ? range.upperBound.timeIntervalSince(value) : value.timeIntervalSince(range.lowerBound)
            return AttributedString(Text.clock(interval, showsHours: showsHours))
        }
        public func input(after date: Date) -> Date? { date.addingTimeInterval(1) }
        public func input(before date: Date) -> Date? { date.addingTimeInterval(-1) }
        public func discreteInput(after date: Date) -> Date? { input(after: date) }
        public func discreteInput(before date: Date) -> Date? { input(before: date) }
        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let lower = try container.decode(Double.self) ?? 0
            let start = Date(timeIntervalSinceReferenceDate: lower)
            self.init(countingUpIn: start..<start.addingTimeInterval(60))
        }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(range.lowerBound.timeIntervalSinceReferenceDate)
        }
    }
}

extension FormatStyle where Self == SystemFormatStyle.DateOffset {
    public static func offset(
        to date: Date, allowedFields: Set<Date.ComponentsFormatStyle.Field> = [], maxFieldCount: Int = 0,
        sign: NumberFormatStyleConfiguration.SignDisplayStrategy = .automatic
    ) -> SystemFormatStyle.DateOffset {
        SystemFormatStyle.DateOffset(
            to: date, allowedFields: allowedFields, maxFieldCount: maxFieldCount, sign: sign)
    }
}
extension FormatStyle where Self == SystemFormatStyle.DateReference {
    public static func reference(
        to date: Date, allowedFields: Set<Date.RelativeFormatStyle.Field> = [], maxFieldCount: Int = 0,
        thresholdField: Date.RelativeFormatStyle.Field = .day
    ) -> SystemFormatStyle.DateReference {
        SystemFormatStyle.DateReference(
            to: date, allowedFields: allowedFields, maxFieldCount: maxFieldCount, thresholdField: thresholdField)
    }
}
extension FormatStyle where Self == SystemFormatStyle.Stopwatch {
    public static func stopwatch(
        startingAt start: Date, showsHours: Bool = true, maxFieldCount: Int = 2,
        maxPrecision: Duration = .seconds(1)
    ) -> SystemFormatStyle.Stopwatch {
        SystemFormatStyle.Stopwatch(
            startingAt: start, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
}
extension FormatStyle where Self == SystemFormatStyle.Timer {
    public static func timer(
        countingDownIn range: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 2,
        maxPrecision: Duration = .seconds(1)
    ) -> SystemFormatStyle.Timer {
        SystemFormatStyle.Timer(
            countingDownIn: range, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
    public static func timer(
        countingUpIn range: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 2,
        maxPrecision: Duration = .seconds(1)
    ) -> SystemFormatStyle.Timer {
        SystemFormatStyle.Timer(
            countingUpIn: range, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
}
