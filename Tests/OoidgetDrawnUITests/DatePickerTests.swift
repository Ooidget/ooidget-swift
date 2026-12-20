import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

private let start = Date(timeIntervalSince1970: 1_700_000_000)

/// A date as the tests word it, in the machine's time zone: the fields are drawn as the Mac writes them.
private func describe(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_GB")
    formatter.timeZone = .current
    formatter.dateFormat = "dd/MM/yyyy HH:mm"
    return formatter.string(from: date)
}

private enum AnyDateStyle { case automatic, field, graphical }

private struct Chosen: View {
    @State private var date = start
    let style: AnyDateStyle
    let components: DatePickerComponents
    let range: ClosedRange<Date>?
    let locked: Bool

    init(
        _ style: AnyDateStyle, _ components: DatePickerComponents, range: ClosedRange<Date>? = nil, locked: Bool = false
    ) {
        self.style = style
        self.components = components
        self.range = range
        self.locked = locked
    }

    @ViewBuilder private var picker: some View {
        if let range {
            switch style {
            case .automatic:
                DatePicker("Date", selection: $date, in: range, displayedComponents: components)
                    .datePickerStyle(.automatic)
            case .field:
                DatePicker("Date", selection: $date, in: range, displayedComponents: components).datePickerStyle(.field)
            case .graphical:
                DatePicker("Date", selection: $date, in: range, displayedComponents: components)
                    .datePickerStyle(.graphical)
            }
        } else {
            switch style {
            case .automatic:
                DatePicker("Date", selection: $date, displayedComponents: components).datePickerStyle(.automatic)
            case .field:
                DatePicker("Date", selection: $date, displayedComponents: components).datePickerStyle(.field)
            case .graphical:
                DatePicker("Date", selection: $date, displayedComponents: components).datePickerStyle(.graphical)
            }
        }
    }

    var body: some View {
        VStack {
            picker.disabled(locked)
            Text(describe(date))
        }
    }
}

extension Driven where Root == Chosen {
    /// The box the picker's control occupies (the last part it drew: the clock when there is one).
    func control() throws -> Element {
        try #require(frame.elements.last { $0.role == "datePicker" })
    }
    var texts: [String] { frame.texts }
    func click(_ x: Double, _ y: Double) {
        host.click(CGPoint(x: x, y: y))
        _ = host.render()
    }
}

@MainActor @Suite struct DatePickerTests {
    private func lines(_ view: Driven<Chosen>) -> [String] { view.frame.lines.map(\.words) }

    @Test func theFieldShowsTheDateAndItsStepperStepsItWithinTheRange() throws {
        let view = try Driven(Chosen(.automatic, [.date, .hourAndMinute]), size: CGSize(width: 400, height: 300))
        #expect(lines(view).contains(DateText.string(start, [.date, .hourAndMinute])))
        #expect(view.texts.contains(describe(start)))
        let field = try view.control()
        let (x, y) = (field.frame.maxX - 3, field.frame.minY)
        func step(_ dy: Double) { view.click(x, y + dy) }
        step(4)
        step(4)
        let twoDays = start.addingTimeInterval(2 * 86400)
        #expect(view.texts.contains(describe(twoDays)))
        step(15)
        let oneDay = start.addingTimeInterval(86400)
        #expect(view.texts.contains(describe(oneDay)))
    }

    @Test func steppingStopsAtTheEndsOfTheRange() throws {
        let end = start.addingTimeInterval(2 * 86400)
        let view = try Driven(
            Chosen(.automatic, [.date, .hourAndMinute], range: start...end), size: CGSize(width: 400, height: 300))
        let field = try view.control()
        let (x, y) = (field.frame.maxX - 3, field.frame.minY)
        for _ in 0..<4 { view.click(x, y + 4) }
        #expect(view.texts.contains(describe(end)))
        for _ in 0..<5 { view.click(x, y + 15) }
        #expect(view.texts.contains(describe(start)))
    }

    @Test func aFieldIsWiderWithMoreToSayAndHasNoStepper() throws {
        let whole = try Driven(Chosen(.automatic, [.date, .hourAndMinute]), size: CGSize(width: 400, height: 300))
        let date = try Driven(Chosen(.automatic, .date), size: CGSize(width: 400, height: 300))
        let time = try Driven(Chosen(.automatic, .hourAndMinute), size: CGSize(width: 400, height: 300))
        let field = try Driven(Chosen(.field, [.date, .hourAndMinute]), size: CGSize(width: 400, height: 300))
        let widths = (try whole.control(), try date.control(), try time.control(), try field.control())
        #expect(widths.0.frame.width > widths.1.frame.width && widths.1.frame.width > widths.2.frame.width)
        #expect(widths.3.frame.width < widths.0.frame.width)
        #expect(abs(widths.0.frame.height - 20) < 0.01 && abs(widths.3.frame.height - 21) < 0.01)
        // (the field style has nothing to step with: a click at its right end does nothing)
        let before = field.texts
        let box = widths.3.frame
        field.click(box.maxX - 3, box.minY + 4)
        #expect(field.texts == before)
    }

    @Test func theCalendarTurnsItsMonthsAndChoosesADay() throws {
        let view = try Driven(Chosen(.graphical, .date), size: CGSize(width: 400, height: 300))
        #expect(lines(view).contains("Nov 2023"))
        let calendar = try view.control().frame
        // (the month after, at the right of the header)
        view.click(calendar.minX + 0.5 + 129.25, calendar.minY + 0.5 + 10.5)
        #expect(lines(view).contains("Dec 2023"))
        // (the month before again, and the 20th: the first column of the fourth row)
        view.click(calendar.minX + 0.5 + 100.25, calendar.minY + 0.5 + 10.5)
        #expect(lines(view).contains("Nov 2023"))
        view.click(calendar.minX + 0.5 + 12.8, calendar.minY + 0.5 + 47.5 + 18 * 3)
        let chosen = DateText.setting(start, DateComponents(year: 2023, month: 11, day: 20))
        #expect(view.texts.contains(describe(chosen)))
        // (today goes to today's month and chooses today, keeping the time of day)
        let parts = DateText.calendar.dateComponents([.year, .month, .day], from: Date())
        let today = DateText.setting(start, parts)
        let month = DateFormatter()
        month.locale = Locale(identifier: "en_GB")
        month.timeZone = .current
        month.dateFormat = "MMM y"
        view.click(calendar.minX + 0.5 + 114.75, calendar.minY + 0.5 + 10.5)
        #expect(lines(view).contains(month.string(from: today)))
        #expect(view.texts.contains(describe(today)))
    }

    @Test func aDisabledCalendarAndItsArrowsDoNothing() throws {
        let view = try Driven(Chosen(.graphical, .date, locked: true), size: CGSize(width: 400, height: 300))
        let calendar = try view.control().frame
        view.click(calendar.minX + 0.5 + 12.8, calendar.minY + 0.5 + 47.5 + 18 * 3)
        #expect(view.texts.contains(describe(start)))
        view.click(calendar.minX + 0.5 + 129.25, calendar.minY + 0.5 + 10.5)
        #expect(lines(view).contains("Nov 2023"))
    }

    @Test func daysOutsideTheRangeCannotBeChosen() throws {
        let least = DateText.setting(start, DateComponents(year: 2023, month: 11, day: 10))
        let most = DateText.setting(start, DateComponents(year: 2023, month: 11, day: 20))
        let view = try Driven(
            Chosen(.graphical, .date, range: least...most), size: CGSize(width: 400, height: 300))
        let calendar = try view.control().frame
        // (the 25th of November: the fourth row's last column)
        view.click(calendar.minX + 0.5 + 3.5 + (137.5 - 7) / 7 * 6.5, calendar.minY + 0.5 + 47.5 + 18 * 3.5)
        #expect(view.texts.contains(describe(start)))
        // (the 20th, inside the range, is chosen)
        view.click(calendar.minX + 0.5 + 3.5 + (137.5 - 7) / 7 * 0.5, calendar.minY + 0.5 + 47.5 + 18 * 3)
        #expect(view.texts.contains(describe(most)))
    }

    @Test func theClockSetsMinutesHoursAndTheHalfOfTheDay() throws {
        let view = try Driven(Chosen(.graphical, .hourAndMinute), size: CGSize(width: 400, height: 300))
        let clock = try view.control().frame
        let centre = CGPoint(x: clock.midX + 1, y: clock.midY)
        // (a press far out on the right: the minute hand, three quarters round)
        view.click(centre.x + 40, centre.y)
        #expect(view.texts.contains(describe(DateText.setting(start, DateComponents(minute: 15)))))
        // (a press near the centre pointing down: the hour hand, six in the afternoon)
        view.click(centre.x, centre.y + 30)
        let six = DateText.setting(start, DateComponents(hour: 18, minute: 15))
        #expect(view.texts.contains(describe(six)))
        // (the period switches the half of the day, keeping the minutes)
        view.click(centre.x, centre.y + 13)
        let morning = DateText.setting(start, DateComponents(hour: 6, minute: 15))
        #expect(view.texts.contains(describe(morning)))
        #expect(lines(view).contains("AM"))
        view.click(centre.x, centre.y + 13)
        #expect(view.texts.contains(describe(six)))
        #expect(lines(view).contains("PM"))
        // (a drag of the minute hand: down at the right, up to twelve o'clock)
        let none = SlotEvent.Modifiers()
        view.host.handle(.down(x: centre.x + 40, y: centre.y, w: 0, h: 0, modifiers: none))
        view.host.render()
        view.host.handle(.move(x: centre.x, y: centre.y - 45, w: 0, h: 0, modifiers: none))
        view.host.render()
        view.host.handle(.up(x: centre.x, y: centre.y - 45, w: 0, h: 0, modifiers: none))
        view.host.render()
        #expect(view.texts.contains(describe(DateText.setting(start, DateComponents(hour: 18, minute: 0)))))
    }

    @Test func browsingAMonthSurvivesATimeChange() throws {
        let view = try Driven(Chosen(.graphical, [.date, .hourAndMinute]), size: CGSize(width: 400, height: 300))
        let calendar = try #require(view.frame.elements.first { $0.role == "datePicker" && $0.frame.width > 100 })
        view.click(calendar.frame.minX + 0.5 + 129.25, calendar.frame.minY + 0.5 + 10.5)
        view.click(calendar.frame.minX + 0.5 + 129.25, calendar.frame.minY + 0.5 + 10.5)
        #expect(lines(view).contains("Jan 2024"))
        // (the clock is the last element)
        let clock = try view.control().frame
        let centre = CGPoint(x: clock.midX + 1, y: clock.midY)
        view.click(centre.x + 40, centre.y)
        #expect(lines(view).contains("Jan 2024"))
        #expect(view.texts.contains(describe(DateText.setting(start, DateComponents(minute: 15)))))
    }

    @Test func aCustomStyleAddsToABuiltInOne() throws {
        struct FieldThenCompact: DatePickerStyle {
            @ViewBuilder func makeBody(configuration: Configuration) -> some View {
                DatePicker(configuration).datePickerStyle(.field)
            }
        }
        struct Custom: View {
            @State private var date = start
            var body: some View {
                DatePicker("Date", selection: $date, displayedComponents: .date).datePickerStyle(FieldThenCompact())
            }
        }
        let view = try Driven(Custom(), size: CGSize(width: 300, height: 200))
        #expect(view.frame.lines.map(\.words).contains(DateText.string(start, .date)))
        let element = try #require(view.frame.elements.last { $0.role == "datePicker" })
        #expect(abs(element.frame.height - 21) < 0.01)
    }
}
