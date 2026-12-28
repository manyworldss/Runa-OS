import Foundation

/// Any of the next 7 days as one list (`Agenda`), for what's coming up on Today.
extension RunaModel {
    /// Today and the six days after it.
    var stripDays: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    /// Everything the day holds, medicine included.
    private func everything(on day: Date) -> [CalendarItem] {
        calendarService.items(on: day, excluding: settings.excludedCalendarIDs,
                              dayEndHour: settings.dayEndHour, includingMedicine: true)
    }

    func agenda(for day: Date) -> Agenda.Day {
        kept("agenda|\(Formats.day(day, calendar: .current))") {
            Agenda.day(day, items: everything(on: day), todos: todos, planned: plannedTodos, slack: todoSlack,
                       now: now, calendar: .current)
        }
    }

    /// "Tomorrow starts at 9 AM.", once today has nothing left (Siri).
    var tomorrowLine: String {
        let calendar = Calendar.current
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return "" }
        let first = agenda(for: tomorrow).rows.first { !$0.item.isMedicine }
        return first.map { "Tomorrow starts at \(Formats.time($0.start, calendar: calendar))." } ?? "Nothing booked tomorrow."
    }
}
