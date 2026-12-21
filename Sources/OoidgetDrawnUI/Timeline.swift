import Foundation

/// When a timeline view's content is made again.
public enum TimelineScheduleMode: Sendable { case normal, lowFrequency }

/// A clock for a timeline view's content: which dates it is drawn for.
public protocol TimelineSchedule {
    typealias Mode = TimelineScheduleMode
    associatedtype Entries: Sequence where Entries.Element == Date
    func entries(from startDate: Date, mode: Mode) -> Entries
}

extension TimelineSchedule where Self == PeriodicTimelineSchedule {
    public static func periodic(from startDate: Date, by interval: TimeInterval) -> PeriodicTimelineSchedule {
        PeriodicTimelineSchedule(from: startDate, by: interval)
    }
}
extension TimelineSchedule where Self == EveryMinuteTimelineSchedule {
    public static var everyMinute: EveryMinuteTimelineSchedule { EveryMinuteTimelineSchedule() }
}
extension TimelineSchedule {
    public static func explicit<S: Sequence>(_ dates: S) -> ExplicitTimelineSchedule<S>
    where Self == ExplicitTimelineSchedule<S>, S.Element == Date {
        ExplicitTimelineSchedule(dates)
    }
}
extension TimelineSchedule where Self == AnimationTimelineSchedule {
    public static var animation: AnimationTimelineSchedule { AnimationTimelineSchedule() }
    public static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule {
        AnimationTimelineSchedule(minimumInterval: minimumInterval, paused: paused)
    }
}

/// Entries at a fixed interval from a start date.
public struct PeriodicTimelineSchedule: TimelineSchedule {
    public struct Entries: Sequence, IteratorProtocol {
        public typealias Element = Date
        public typealias Iterator = Entries
        var dates: [Date]
        var index = 0
        public mutating func next() -> Date? {
            guard index < dates.count else { return nil }
            defer { index += 1 }
            return dates[index]
        }
    }
    let start: Date
    let interval: TimeInterval
    public init(from startDate: Date, by interval: TimeInterval) {
        start = startDate
        self.interval = max(interval, 1.0 / 60)
    }
    public func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries {
        let step = max(interval, 1.0 / 60)
        return Entries(dates: (0..<60).map { start.addingTimeInterval(Double($0) * step) })
    }
}

/// Entries every minute, on the minute.
public struct EveryMinuteTimelineSchedule: TimelineSchedule {
    public struct Entries: Sequence, IteratorProtocol {
        public typealias Element = Date
        public typealias Iterator = Entries
        var dates: [Date]
        var index = 0
        public mutating func next() -> Date? {
            guard index < dates.count else { return nil }
            defer { index += 1 }
            return dates[index]
        }
    }
    public init() {}
    public func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries {
        let calendar = Calendar.current
        let second = calendar.component(.second, from: startDate)
        let first = startDate.addingTimeInterval(TimeInterval(60 - second))
        return Entries(dates: (0..<60).map { first.addingTimeInterval(Double($0) * 60) })
    }
}

/// The dates it is given, and no others.
public struct ExplicitTimelineSchedule<Entries: Sequence>: TimelineSchedule
where Entries.Element == Date {
    let dates: Entries
    public init(_ dates: Entries) { self.dates = dates }
    public func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries {
        dates
    }
}

/// Entries at the frames of an animation (the start date alone is drawn here).
public struct AnimationTimelineSchedule: TimelineSchedule {
    public struct Entries: Sequence, IteratorProtocol {
        public typealias Element = Date
        public typealias Iterator = Entries
        var dates: [Date]
        var index = 0
        public mutating func next() -> Date? {
            guard index < dates.count else { return nil }
            defer { index += 1 }
            return dates[index]
        }
    }
    let minimumInterval: Double?
    let paused: Bool
    public init(minimumInterval: Double? = nil, paused: Bool = false) {
        self.minimumInterval = minimumInterval
        self.paused = paused
    }
    public func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries {
        Entries(dates: [startDate])
    }
}

/// The context a timeline view's content is made in: the date, and how fast it is going.
public struct TimelineView<Schedule: TimelineSchedule, Content> {
    /// How often the content is made again.
    public struct Context {
        public enum Cadence: Hashable, Comparable, Sendable {
            case live
            case seconds
            case minutes
            public static func < (a: Cadence, b: Cadence) -> Bool {
                switch (a, b) {
                case (.live, .seconds), (.live, .minutes), (.seconds, .minutes): return true
                default: return false
                }
            }
        }
        public var date: Date
        public var cadence: Cadence
        init(date: Date = Date(), cadence: Cadence = .live) {
            self.date = date
            self.cadence = cadence
        }
    }
    let schedule: Schedule
    let content: (Context) -> Content
}
extension TimelineView where Content: View {
    public init(_ schedule: Schedule, @ViewBuilder content: @escaping (Context) -> Content) {
        self.schedule = schedule
        self.content = content
    }
    @_disfavoredOverload public init(
        _ schedule: Schedule, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content
    ) {
        self.schedule = schedule
        self.content = { context in
            let cadence: TimelineViewDefaultContext.Cadence =
                switch context.cadence {
                case .live: .live
                case .seconds: .seconds
                case .minutes: .minutes
                }
            return content(TimelineViewDefaultContext(date: context.date, cadence: cadence))
        }
    }
}
extension TimelineView: View, Primitive where Content: View {
    public typealias Body = Never
    func nodes(_ context: OoidgetDrawnUI.Context) -> [Node] {
        // (the date is the moment it is drawn: nothing ticks here)
        let here = TimelineView<Schedule, Content>.Context(date: Date(), cadence: .live)
        return context.child("content").resolve(content(here))
    }
}

public typealias TimelineViewDefaultContext = TimelineView<EveryMinuteTimelineSchedule, Never>.Context

/// A preview's shared context's modifier: what a preview in Xcode is wrapped in, and with what.
@MainActor public protocol PreviewModifier {
    associatedtype Context = Void
    associatedtype Body: View
    typealias Content = PreviewModifierContent
    static func makeSharedContext() async throws -> Context
    @ViewBuilder func body(content: Self.Content, context: Self.Context) -> Self.Body
}
extension PreviewModifier where Context == () {
    public static func makeSharedContext() async throws -> Context { () }
}

/// The content a preview modifier is handed to wrap.
public struct PreviewModifierContent: View {
    public var body: Never { fatalError("a preview's content is not drawn") }
}
