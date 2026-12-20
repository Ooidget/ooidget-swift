import Foundation
import OoidgetAppKit

// `DatePicker` and its styles: a field with a stepper (the default on a Mac, as are the compact and stepper-field styles),
// a plain field, or a calendar and a clock. What macOS 27.2 draws is recorded in tango's oracle, the `h4_datepicker_*`
// cases.

/// What a date picker shows of a date.
public struct DatePickerComponents: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let hourAndMinute = DatePickerComponents(rawValue: 1 << 0)
    public static let date = DatePickerComponents(rawValue: 1 << 1)
}

/// What a date picker's style is given.
public struct DatePickerStyleConfiguration {
    public struct Label: View, Primitive {
        let view: AnyView
        func nodes(_ context: Context) -> [Node] { context.child("label").resolve(view) }
    }
    public let label: Label
    @Binding public var selection: Date
    public var minimumDate: Date?
    public var maximumDate: Date?
    public var displayedComponents: DatePickerComponents
}

@MainActor @preconcurrency public protocol DatePickerStyle {
    associatedtype Body: View
    typealias Configuration = DatePickerStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct DatePicker<Label: View>: View {
    public typealias Components = DatePickerComponents
    let label: Label
    let selection: Binding<Date>
    let minimumDate: Date?
    let maximumDate: Date?
    let displayedComponents: DatePickerComponents
    @Environment(\.datePickerStyle) private var style

    public var body: some View {
        let configuration = DatePickerStyleConfiguration(
            label: .init(view: AnyView(label)), selection: selection, minimumDate: minimumDate,
            maximumDate: maximumDate, displayedComponents: displayedComponents)
        let chosen: any DatePickerStyle = style.map { $0 } ?? DefaultDatePickerStyle()
        return StyledDatePicker(configuration: configuration, style: chosen)
    }
}

private struct StyledDatePicker: Primitive {
    let configuration: DatePickerStyleConfiguration
    let style: any DatePickerStyle
    func nodes(_ context: Context) -> [Node] {
        var own = context.child("style")
        own.environment.datePickerStyle = nil
        context.link(style, own)
        return [own.single(style.makeBody(configuration: configuration))]
    }
}

extension DatePicker {
    public init(
        selection: Binding<Date>, displayedComponents: Components = [.hourAndMinute, .date],
        @ViewBuilder label: () -> Label
    ) {
        self.init(
            label: label(), selection: selection, minimumDate: nil, maximumDate: nil,
            displayedComponents: displayedComponents)
    }
    public init(
        selection: Binding<Date>, in range: ClosedRange<Date>,
        displayedComponents: Components = [.hourAndMinute, .date],
        @ViewBuilder label: () -> Label
    ) {
        self.init(
            label: label(), selection: selection, minimumDate: range.lowerBound, maximumDate: range.upperBound,
            displayedComponents: displayedComponents)
    }
    public init(
        selection: Binding<Date>, in range: PartialRangeFrom<Date>,
        displayedComponents: Components = [.hourAndMinute, .date], @ViewBuilder label: () -> Label
    ) {
        self.init(
            label: label(), selection: selection, minimumDate: range.lowerBound, maximumDate: nil,
            displayedComponents: displayedComponents)
    }
    public init(
        selection: Binding<Date>, in range: PartialRangeThrough<Date>,
        displayedComponents: Components = [.hourAndMinute, .date], @ViewBuilder label: () -> Label
    ) {
        self.init(
            label: label(), selection: selection, minimumDate: nil, maximumDate: range.upperBound,
            displayedComponents: displayedComponents)
    }
}

extension DatePicker where Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, displayedComponents: displayedComponents) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, displayedComponents: displayedComponents) { Text(titleResource) }
    }
    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<Date>, in range: ClosedRange<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>, in range: ClosedRange<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleResource) }
    }
    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<Date>, in range: PartialRangeFrom<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>, in range: PartialRangeFrom<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleResource) }
    }
    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<Date>, in range: PartialRangeThrough<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleKey) }
    }
    @_disfavoredOverload public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>, in range: PartialRangeThrough<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleResource) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, selection: Binding<Date>, displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, displayedComponents: displayedComponents) { Text(title) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, selection: Binding<Date>, in range: ClosedRange<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(title) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, selection: Binding<Date>, in range: PartialRangeFrom<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(title) }
    }
    @_disfavoredOverload public init<S: StringProtocol>(
        _ title: S, selection: Binding<Date>, in range: PartialRangeThrough<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(title) }
    }
}

extension DatePicker where Label == DatePickerStyleConfiguration.Label {
    /// The date picker a style was given, for a style that adds to another.
    public init(_ configuration: DatePickerStyleConfiguration) {
        self.init(
            label: configuration.label, selection: configuration.$selection, minimumDate: configuration.minimumDate,
            maximumDate: configuration.maximumDate, displayedComponents: configuration.displayedComponents)
    }
}

// MARK: Styles

public struct DefaultDatePickerStyle: DatePickerStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        DatePickerContent(configuration: configuration, kind: .stepper)
    }
}
public struct CompactDatePickerStyle: DatePickerStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        DatePickerContent(configuration: configuration, kind: .stepper)
    }
}
public struct StepperFieldDatePickerStyle: DatePickerStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        DatePickerContent(configuration: configuration, kind: .stepper)
    }
}
public struct FieldDatePickerStyle: DatePickerStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        DatePickerContent(configuration: configuration, kind: .field)
    }
}
public struct GraphicalDatePickerStyle: DatePickerStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        DatePickerContent(configuration: configuration, kind: .graphical)
    }
}

extension DatePickerStyle where Self == DefaultDatePickerStyle {
    public static var automatic: DefaultDatePickerStyle { .init() }
}
extension DatePickerStyle where Self == CompactDatePickerStyle {
    public static var compact: CompactDatePickerStyle { .init() }
}
extension DatePickerStyle where Self == StepperFieldDatePickerStyle {
    public static var stepperField: StepperFieldDatePickerStyle { .init() }
}
extension DatePickerStyle where Self == FieldDatePickerStyle {
    public static var field: FieldDatePickerStyle { .init() }
}
extension DatePickerStyle where Self == GraphicalDatePickerStyle {
    public static var graphical: GraphicalDatePickerStyle { .init() }
}

extension View {
    public func datePickerStyle<S: DatePickerStyle>(_ style: S) -> some View {
        environment(changing: { $0.datePickerStyle = style })
    }
}

// MARK: What the styles draw

struct DatePickerContent: Primitive {
    enum Kind { case stepper, field, graphical }
    let configuration: DatePickerStyleConfiguration
    let kind: Kind

    func nodes(_ context: Context) -> [Node] {
        let components = configuration.displayedComponents
        let showsDate = components.contains(.date) || !components.contains(.hourAndMinute)
        let showsTime = components.contains(.hourAndMinute)
        let control: Node
        switch kind {
        case .stepper:
            control = DateFieldNode(
                configuration: configuration, kind: .stepper, environment: context.environment, mover: context.placing,
                id: context.path)
        case .field:
            control = DateFieldNode(
                configuration: configuration, kind: .field, environment: context.environment, mover: context.placing,
                id: context.path)
        case .graphical:
            let month: DateMonth = context.graph.storage(context.path + "/~month", initial: DateMonth()).value
            let calendar = DateCalendarNode(
                configuration: configuration, environment: context.environment, mover: context.placing,
                id: context.path, month: month)
            let clock = DateClockNode(
                configuration: configuration, environment: context.environment, mover: context.placing,
                id: context.path)
            if showsDate && showsTime {
                control = StackNode(
                    axis: .horizontal, spacing: 18, alignment: .center, children: [calendar, clock])
            } else {
                control = showsTime ? clock : calendar
            }
        }
        return titled(control, configuration.label, context)
    }
}

/// The measures the controls share, in points as macOS 27.2 draws them.
private enum DateMetrics {
    static let text = Font(size: 13)
    /// As the field writes its date: digits of one width, as a Mac's date picker does.
    static let digits: Font = {
        var font = Font(size: 13)
        font.tabular = true
        return font
    }()
    /// What the field of the stepper takes beyond its words: the room of the border, and the stepper with its gap.
    static let stepperExtra = 22.27
    static let fieldExtra = 5.27
    static let stepperHeight = 20.0
    static let fieldHeight = 21.0
    static let calendar = CGSize(width: 138.5, height: 148)
    static let clock = 119.0
}

/// The words of a date, as the locale writes them.
@MainActor enum DateText {
    private static var formatters: [String: DateFormatter] = [:]
    /// English dates as the Mac that recorded the oracle writes them (14/11/2023, 23:13, weeks from Monday); Linux
    /// Foundation's own default is the world region's twelve-hour clock.
    static let locale = Locale(identifier: "en_GB")

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.timeZone = .current
        return calendar
    }

    private static func format(_ key: String, _ configure: (DateFormatter) -> Void) -> DateFormatter {
        if let known = formatters[key] { return known }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = .current
        configure(formatter)
        formatters[key] = formatter
        return formatter
    }

    static func string(_ date: Date, _ components: DatePickerComponents) -> String {
        let d = components.contains(.date)
        let t = components.contains(.hourAndMinute)
        if d && t {
            return format("both") {
                $0.dateStyle = .short
                $0.timeStyle = .short
            }.string(from: date)
        }
        if t {
            return format("time") {
                $0.dateStyle = .none
                $0.timeStyle = .short
            }.string(from: date)
        }
        return format("date") {
            $0.dateStyle = .short
            $0.timeStyle = .none
        }.string(from: date)
    }

    static func month(_ date: Date) -> String {
        format("month") { $0.setLocalizedDateFormatFromTemplate("MMMy") }.string(from: date)
    }

    static func ampm(_ date: Date) -> String {
        format("ampm") { $0.setLocalizedDateFormatFromTemplate("a") }.string(from: date).uppercased()
    }

    /// The days of the week, short, in the order the locale's weeks run.
    static func weekdays() -> [String] {
        let calendar = calendar
        let symbols = calendar.shortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return (0..<7).map { String(symbols[(first + $0) % 7].prefix(2)) }
    }

    static func clamp(_ date: Date, _ configuration: DatePickerStyleConfiguration) -> Date {
        var value = date
        if let least = configuration.minimumDate, value < least { value = least }
        if let most = configuration.maximumDate, value > most { value = most }
        return value
    }

    static func step(_ configuration: DatePickerStyleConfiguration, by direction: Int) {
        let now = configuration.selection
        let unit: Calendar.Component = configuration.displayedComponents.contains(.date) ? .day : .hour
        guard let moved = calendar.date(byAdding: unit, value: direction, to: now) else { return }
        // (a step further past a bound moves nothing)
        if direction > 0, let most = configuration.maximumDate, moved > most { return }
        if direction < 0, let least = configuration.minimumDate, moved < least { return }
        let next = clamp(moved, configuration)
        if next != now { configuration.selection = next }
    }

    /// Whether `date` is within the picker's range.
    static func within(_ date: Date, _ configuration: DatePickerStyleConfiguration) -> Bool {
        if let least = configuration.minimumDate, date < least { return false }
        if let most = configuration.maximumDate, date > most { return false }
        return true
    }

    /// A date with some of its parts replaced by `components`.
    static func setting(_ date: Date, _ parts: DateComponents) -> Date {
        var merged = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        if let year = parts.year { merged.year = year }
        if let month = parts.month { merged.month = month }
        if let day = parts.day { merged.day = day }
        if let hour = parts.hour { merged.hour = hour }
        if let minute = parts.minute { merged.minute = minute }
        return calendar.date(from: merged) ?? date
    }
}

/// The field of the compact and field styles: the date as words in a rounded box, with a stepper at its right in the
/// compact one.
final class DateFieldNode: Node {
    enum Kind { case stepper, field }
    let configuration: DatePickerStyleConfiguration
    let kind: Kind
    let environment: EnvironmentValues
    let mover: Mover?
    let id: String
    private let font = DateMetrics.digits

    init(
        configuration: DatePickerStyleConfiguration, kind: Kind, environment: EnvironmentValues, mover: Mover,
        id: String
    ) {
        self.configuration = configuration
        self.kind = kind
        self.environment = environment
        self.mover = mover
        self.id = id
    }

    private var shownWords: String {
        DateText.string(configuration.selection, configuration.displayedComponents)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let width = measure.width(shownWords, font: font)
        return kind == .stepper
            ? CGSize(width: width + DateMetrics.stepperExtra, height: DateMetrics.stepperHeight)
            : CGSize(width: width + DateMetrics.fieldExtra, height: DateMetrics.fieldHeight)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let rect = mover?.frame(rect) ?? rect
        let words = shownWords
        let tint = canvas.pick((0xFFFFFF, 1), (0xFFFFFF, 0.07))
        let stroke = canvas.pick((0x000000, 0.078), (0xFFFFFF, 0.1))
        let ink = canvas.rgba(.primary)
        let dimmed = !environment.isEnabled
        if dimmed { canvas.painter.pushOpacity(0.4) }
        defer { if dimmed { canvas.painter.popOpacity() } }
        let x0 = Double(rect.minX)
        let y0 = Double(rect.minY)
        let width = Double(rect.width)
        if kind == .stepper {
            let box = CGRect(x: x0, y: y0 - 1, width: width - 17.5, height: 21)
            canvas.fill(box, tint, radius: 6, continuous: true)
            canvas.border(box, stroke, radius: 6, continuous: true, width: 1)
            canvas.text(words, x: x0 + 4.5, top: y0 + 2, font: font, width: box.width - 8, ink)
            drawStepper(x0 + width - 3, y0, ink, &canvas)
        } else {
            let box = CGRect(x: x0 - 1, y: y0 - 1, width: width + 1.5, height: 23)
            canvas.fill(box, tint, radius: 7, continuous: true)
            canvas.border(box, stroke, radius: 7, continuous: true, width: 1)
            canvas.text(words, x: x0 + 4.5, top: y0 + 2.5, font: font, width: box.width - 9, ink)
        }
        canvas.element("datePicker", "", rect, value: words, enabled: environment.isEnabled)
    }

    /// The pill of two chevrons and the dash between them, at the right of the compact field.
    private func drawStepper(_ sx: Double, _ y0: Double, _ ink: _RGBA, _ canvas: inout PaintCanvas) {
        let pill = CGRect(x: sx - 6.5, y: y0 - 0.5, width: 13, height: 20)
        canvas.fill(pill, canvas.pick((0xECECEC, 1), (0xFFFFFF, 0.11)), radius: 5, continuous: true)
        canvas.chevron(CGPoint(x: sx, y: y0 + 4.1), up: true, half: 2.9, rise: 3.2, ink, width: 1.7)
        canvas.chevron(CGPoint(x: sx, y: y0 + 14.1), up: false, half: 2.9, rise: 3.2, ink, width: 1.7)
        canvas.painter.stroke(
            ListPath([.move(sx - 4.25, y0 + 9.4), .line(sx + 4.25, y0 + 9.4)]), ink, width: 1.25, cap: .butt)
        guard environment.isEnabled else { return }
        let configuration = configuration
        let target = CGRect(x: pill.minX, y: y0, width: 13, height: 20)
        let half = 10.0
        canvas.region(id + "/up", CGRect(x: target.minX, y: y0, width: 13, height: half)) {
            $0.press = { DateText.step(configuration, by: 1) }
        }
        canvas.region(id + "/down", CGRect(x: target.minX, y: y0 + half, width: 13, height: half)) {
            $0.press = { DateText.step(configuration, by: -1) }
        }
    }
}

/// The month a calendar shows, kept while the view lasts; it follows the selection when that moves to another month.
@MainActor final class DateMonth {
    var shown: DateComponents?
    var lastMonth: DateComponents?
}

/// The calendar of the graphical style: a month at a time, with today, the month before and the one after above it.
final class DateCalendarNode: Node {
    let configuration: DatePickerStyleConfiguration
    let environment: EnvironmentValues
    let mover: Mover?
    let id: String
    let month: DateMonth
    private let cell = (137.5 - 7) / 7

    init(
        configuration: DatePickerStyleConfiguration, environment: EnvironmentValues, mover: Mover, id: String,
        month: DateMonth
    ) {
        self.configuration = configuration
        self.environment = environment
        self.mover = mover
        self.id = id
        self.month = month
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize { DateMetrics.calendar }

    /// The month shown: the one chosen, or the selection's when that has moved to another month.
    private func shown(_ selection: Date) -> (year: Int, month: Int) {
        let calendar = DateText.calendar
        let now = calendar.dateComponents([.year, .month], from: selection)
        if month.lastMonth != now || month.shown == nil {
            month.lastMonth = now
            month.shown = DateComponents(year: now.year, month: now.month, day: 1)
        }
        let shown = month.shown ?? now
        return (shown.year ?? now.year ?? 2001, shown.month ?? now.month ?? 1)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let rect = mover?.frame(rect) ?? rect
        let selection = configuration.selection
        let (year, monthNumber) = shown(selection)
        if !environment.isEnabled { canvas.painter.pushOpacity(0.4) }
        defer { if !environment.isEnabled { canvas.painter.popOpacity() } }
        canvas.element(
            "datePicker", "", rect, value: DateText.string(selection, configuration.displayedComponents),
            enabled: environment.isEnabled)
        let box = CGRect(x: Double(rect.minX) + 0.5, y: Double(rect.minY) + 0.5, width: 137.5, height: 147.5)
        drawBox(box, &canvas)
        let calendar = DateText.calendar
        let firstOfMonth = calendar.date(from: DateComponents(year: year, month: monthNumber, day: 1)) ?? selection
        drawHeader(box, firstOfMonth, selection, &canvas)
        drawDays(box, firstOfMonth, year: year, monthNumber: monthNumber, selection: selection, &canvas)
        if environment.isEnabled { addRegions(box, year: year, &canvas) }
    }

    private func drawBox(_ box: CGRect, _ canvas: inout PaintCanvas) {
        canvas.fill(box, canvas.pick((0xFFFFFF, 1), (0xFFFFFF, 0.04)), radius: 6, continuous: true)
        canvas.border(
            box, canvas.pick((0x000000, 0.078), (0xFFFFFF, 0.11)), radius: 6, continuous: true, width: 1)
        let shade = CGRect(x: box.minX + 1, y: box.maxY - 1.5, width: box.width - 2, height: 1.5)
        canvas.fill(shade, canvas.pick((0x000000, 0.24), (0xFFFFFF, 0.16)), radius: 0.75)
        let rule = CGRect(x: box.minX + 0.5, y: box.minY + 36.5, width: box.width - 1, height: 1)
        canvas.fill(rule, canvas.pick((0x000000, 0.098), (0xFFFFFF, 0.09)))
    }

    /// Where the three controls of the header stand, in the box.
    private func headerPoints(_ box: CGRect) -> (left: CGPoint, right: CGPoint, today: CGPoint) {
        let y = Double(box.minY) + 10.5
        return (
            CGPoint(x: Double(box.minX) + 100.25, y: y), CGPoint(x: Double(box.minX) + 129.25, y: y),
            CGPoint(x: Double(box.minX) + 114.75, y: y)
        )
    }

    private func drawHeader(_ box: CGRect, _ firstOfMonth: Date, _ selection: Date, _ canvas: inout PaintCanvas) {
        let ink = canvas.rgba(.primary)
        let quiet = canvas.pick((0x000000, 0.5), (0xFFFFFF, 0.55))
        let title = DateText.month(firstOfMonth)
        canvas.text(
            title, x: Double(box.minX) + 3.5, top: Double(box.minY) + 2, font: Font(size: 13, weight: 700), ink)
        let points = headerPoints(box)
        func triangle(_ at: CGPoint, _ way: Double) {
            let path = ListPath([
                .move(at.x + 3 * way, at.y - 3.25), .line(at.x - 2.75 * way, at.y), .line(at.x + 3 * way, at.y + 3.25),
                .close,
            ])
            canvas.painter.fill(path, quiet)
        }
        triangle(points.left, 1)
        triangle(points.right, -1)
        let dot = CGRect(x: points.today.x - 3.25, y: points.today.y - 3.25, width: 6.5, height: 6.5)
        canvas.painter.fill(ListPath.rounded(dot, 3.25), quiet)
        let weekdayFont = Font(size: 11, weight: 600)
        for (column, day) in DateText.weekdays().enumerated() {
            let centre = Double(box.minX) + 3.5 + cell * (Double(column) + 0.5)
            let wide = canvas.width(day, weekdayFont)
            canvas.text(day, x: centre - wide / 2, top: Double(box.minY) + 22.4, font: weekdayFont, quiet)
        }
    }

    private func drawDays(
        _ box: CGRect, _ firstOfMonth: Date, year: Int, monthNumber: Int, selection: Date,
        _ canvas: inout PaintCanvas
    ) {
        let calendar = DateText.calendar
        let selected = calendar.dateComponents([.year, .month, .day], from: selection)
        let ink = canvas.rgba(.primary)
        let faint = canvas.pick((0x000000, 0.26), (0xFFFFFF, 0.32))
        let firstDay = calendar.component(.weekday, from: firstOfMonth)
        let offset = (firstDay - calendar.firstWeekday + 7) % 7
        let dayFont = DateMetrics.text
        for index in 0..<42 {
            guard let date = calendar.date(byAdding: .day, value: index - offset, to: firstOfMonth) else { continue }
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            let inMonth = parts.year == year && parts.month == monthNumber
            let centreX = Double(box.minX) + 3.5 + cell * (Double(index % 7) + 0.5)
            let centreY = Double(box.minY) + 47.5 + 18 * Double(index / 7)
            let chosen =
                parts.year == selected.year && parts.month == selected.month && parts.day == selected.day
            if chosen {
                let chip = CGRect(x: centreX - 9.5, y: centreY - 8, width: 19, height: 16)
                canvas.fill(chip, canvas.pick((0x000000, 0.137), (0xFFFFFF, 0.2)), radius: 4.5, continuous: true)
            }
            let number = String(parts.day ?? 0)
            let wide = canvas.width(number, dayFont)
            canvas.text(number, x: centreX - wide / 2, top: centreY - 8, font: dayFont, inMonth ? ink : faint)
            drawDayRegion(
                CGRect(x: centreX - cell / 2, y: centreY - 9, width: cell, height: 18), index: index,
                parts: parts, date: date, &canvas)
        }
    }

    private func drawDayRegion(
        _ target: CGRect, index: Int, parts: DateComponents, date: Date, _ canvas: inout PaintCanvas
    ) {
        guard environment.isEnabled, DateText.within(date, configuration) else { return }
        let configuration = configuration
        let id = id
        canvas.region(id + "/day/\(index)", target) {
            $0.press = {
                let moved = DateText.setting(
                    configuration.selection, DateComponents(year: parts.year, month: parts.month, day: parts.day))
                if moved != configuration.selection { configuration.selection = moved }
            }
        }
    }

    private func addRegions(_ box: CGRect, year: Int, _ canvas: inout PaintCanvas) {
        let calendar = DateText.calendar
        let month = month
        let interaction = canvas.interaction
        let points = headerPoints(box)
        let shown = month.shown ?? DateComponents(year: year, month: 1, day: 1)
        let shift: @MainActor (Int) -> Void = { [month, shown] step in
            guard let base = calendar.date(from: shown),
                let moved = calendar.date(byAdding: .month, value: step, to: base)
            else { return }
            let parts = calendar.dateComponents([.year, .month], from: moved)
            month.shown = DateComponents(year: parts.year, month: parts.month, day: 1)
            interaction.changed()
        }
        canvas.region(id + "/previous", CGRect(x: points.left.x - 8, y: points.left.y - 8, width: 15, height: 16)) {
            $0.press = { shift(-1) }
        }
        canvas.region(id + "/next", CGRect(x: points.right.x - 7, y: points.right.y - 8, width: 15, height: 16)) {
            $0.press = { shift(1) }
        }
        canvas.region(id + "/today", CGRect(x: points.today.x - 7, y: points.today.y - 8, width: 14, height: 16)) {
            $0.press = { [configuration] in
                let parts = calendar.dateComponents([.year, .month, .day], from: Date())
                month.shown = DateComponents(year: parts.year, month: parts.month, day: 1)
                let moved = DateText.setting(configuration.selection, parts)
                if DateText.within(moved, configuration), moved != configuration.selection {
                    configuration.selection = moved
                }
                interaction.changed()
            }
        }
    }
}

/// The clock of the graphical style: twelve numbers and two hands on a white face inside a ring of glass.
final class DateClockNode: Node {
    let configuration: DatePickerStyleConfiguration
    let environment: EnvironmentValues
    let mover: Mover?
    let id: String

    init(configuration: DatePickerStyleConfiguration, environment: EnvironmentValues, mover: Mover, id: String) {
        self.configuration = configuration
        self.environment = environment
        self.mover = mover
        self.id = id
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        CGSize(width: DateMetrics.clock, height: DateMetrics.clock)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        let rect = mover?.frame(rect) ?? rect
        let selection = configuration.selection
        let calendar = DateText.calendar
        let parts = calendar.dateComponents([.hour, .minute], from: selection)
        let hour = Double(parts.hour ?? 0)
        let minute = Double(parts.minute ?? 0)
        if !environment.isEnabled { canvas.painter.pushOpacity(0.4) }
        defer { if !environment.isEnabled { canvas.painter.popOpacity() } }
        // (the drawing is centred on the clock, a hair right of where it is laid out)
        let centre = CGPoint(x: Double(rect.midX) + 1, y: Double(rect.midY))
        let radius = 59.75
        let frame = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
        drawFace(centre, frame, radius, &canvas)
        canvas.element(
            "datePicker", "", rect, value: DateText.string(selection, configuration.displayedComponents),
            enabled: environment.isEnabled)
        drawNumbers(centre, &canvas)
        let periodFont = DateMetrics.text
        let period = DateText.ampm(selection)
        let periodWide = canvas.width(period, periodFont)
        canvas.text(
            period, x: centre.x - periodWide / 2, top: centre.y + 9.5, font: periodFont, _RGBA(hex: 0xAAAAAA))
        drawHands(centre, hour: hour, minute: minute, &canvas)
        guard environment.isEnabled else { return }
        addRegions(centre, radius: radius, periodWide: periodWide, &canvas)
    }

    private func drawFace(_ centre: CGPoint, _ frame: CGRect, _ radius: Double, _ canvas: inout PaintCanvas) {
        canvas.shadow(frame, radius: radius, alpha: 0.16, blur: 12, y: 1.5)
        canvas.painter.fill(
            ListPath.rounded(frame, radius),
            .linear(
                from: CGPoint(x: centre.x, y: frame.minY), to: CGPoint(x: centre.x, y: frame.maxY),
                stops: [(0, _RGBA(hex: 0xC8E0E8)), (0.48, _RGBA(hex: 0xA0ACB4)), (1, _RGBA(hex: 0x767574))]))
        let faceRadius = 52.75
        let face = CGRect(
            x: centre.x - faceRadius, y: centre.y - faceRadius, width: faceRadius * 2, height: faceRadius * 2)
        canvas.painter.fill(ListPath.rounded(face, faceRadius), _RGBA(hex: 0xFDFDFD))
        // (the shade the ring casts on the face's edge, deeper at the top)
        canvas.painter.stroke(
            ListPath.rounded(face.insetBy(dx: 0.5, dy: 0.5), faceRadius - 0.5),
            .linear(
                from: CGPoint(x: centre.x, y: face.minY), to: CGPoint(x: centre.x, y: face.maxY),
                stops: [(0, _RGBA(0, 0, 0, 0.14)), (0.5, _RGBA(0, 0, 0, 0.03)), (1, _RGBA(0, 0, 0, 0.0))]),
            width: 1.5)
    }

    private func drawNumbers(_ centre: CGPoint, _ canvas: inout PaintCanvas) {
        let font = DateMetrics.text
        let ink = _RGBA(hex: 0x1A1A1A)
        for hour in 1...12 {
            let angle = Double(hour) * .pi / 6
            let number = "\(hour)"
            let wide = canvas.width(number, font)
            let (x, y) = (centre.x + 43 * sin(angle), centre.y - 43 * cos(angle))
            canvas.text(number, x: x - wide / 2, top: y - 8, font: font, ink)
        }
    }

    private func drawHands(_ centre: CGPoint, hour: Double, minute: Double, _ canvas: inout PaintCanvas) {
        let hourOfDay = hour.truncatingRemainder(dividingBy: 12) + minute / 60
        func hand(_ angle: Double, _ length: Double) {
            let (dx, dy) = (sin(angle), -cos(angle))
            canvas.painter.stroke(
                ListPath([.move(centre.x, centre.y), .line(centre.x + dx * length, centre.y + dy * length)]),
                _RGBA(hex: 0x000000), width: 3.0, cap: .round, join: .round)
        }
        hand(hourOfDay * .pi / 6, 33.5)
        hand(minute * .pi / 30, 51)
        let dot = CGRect(x: centre.x - 3.25, y: centre.y - 3.25, width: 6.5, height: 6.5)
        canvas.painter.fill(ListPath.rounded(dot, 3.25), _RGBA(hex: 0x000000))
    }

    private func addRegions(_ centre: CGPoint, radius: Double, periodWide: Double, _ canvas: inout PaintCanvas) {
        let configuration = configuration
        let id = id
        let target = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
        // What a drag at a point sets: nearer the middle the hour hand, farther out the minute hand.
        var setting = 0
        let apply: @MainActor (CGPoint) -> Void = { point in
            let calendar = DateText.calendar
            let (dx, dy) = (Double(point.x) - Double(centre.x), Double(point.y) - Double(centre.y))
            let distance = (dx * dx + dy * dy).squareRoot()
            guard distance > 4, distance <= radius + 4 else { return }
            if setting == 0 { setting = distance < radius * 0.64 ? 1 : 2 }
            var turn = atan2(dx, -dy)
            if turn < 0 { turn += 2 * .pi }
            let now = configuration.selection
            let moved: Date
            if setting == 1 {
                let clockHour = Int((turn / (.pi / 6)).rounded()) % 12
                let afternoon = calendar.component(.hour, from: now) >= 12
                let nextHour = (clockHour == 0 ? 12 : clockHour) % 12 + (afternoon ? 12 : 0)
                moved = DateText.setting(now, DateComponents(hour: nextHour))
            } else {
                let clockMinute = Int((turn / (.pi / 30)).rounded()) % 60
                moved = DateText.setting(now, DateComponents(minute: clockMinute))
            }
            let next = DateText.clamp(moved, configuration)
            if next != now { configuration.selection = next }
        }
        canvas.region(id, target) {
            $0.down = { point in
                setting = 0
                apply(point)
            }
            $0.drag = { point in apply(point) }
        }
        // (the period lies over the face, and takes a press to the other half of the day)
        let periodBox = CGRect(x: centre.x - periodWide / 2 - 2, y: centre.y + 8, width: periodWide + 4, height: 18)
        canvas.region(id + "/period", periodBox) {
            $0.press = { [configuration] in
                let now = configuration.selection
                let hour = DateText.calendar.component(.hour, from: now)
                let toggled = DateText.setting(now, DateComponents(hour: hour < 12 ? hour + 12 : hour - 12))
                let next = DateText.clamp(toggled, configuration)
                if next != now { configuration.selection = next }
            }
        }
    }
}
