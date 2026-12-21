import Foundation

/// What the iPhone's Today reads: any of the next 7 days as one list (`Agenda`), and the
/// one thing at the top.
extension RunaModel {
    /// Today and the six days after it.
    var stripDays: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    /// Everything the day holds, medicine included (listed as "Private").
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

    /// How much of a day has something in it (0…1), for the strip.
    func share(of day: Date) -> Double {
        kept("share|\(Formats.day(day, calendar: .current))") {
            let calendar = Calendar.current
            let midnight = calendar.startOfDay(for: day)
            guard let start = calendar.date(byAdding: .hour, value: settings.dayStartHour, to: midnight),
                  let end = calendar.date(byAdding: .hour, value: settings.dayEndHour, to: midnight) else { return 0 }
            return Agenda.share(of: everything(on: day), from: start, to: end)
        }
    }

    /// The day in one sentence: "Free until 6 PM.", "Packed morning, then free from 12 PM."
    func gist(for day: Date) -> String? {
        let calendar = Calendar.current
        guard let forecast = week?.days.first(where: { calendar.isDate($0.day, inSameDayAs: day) }) else { return nil }
        return kept("gist|\(Formats.day(day, calendar: calendar))") {
            DayBrief.make(forecast: forecast, items: everything(on: day).filter { !$0.isMedicine }, todos: todos,
                          planned: Set(plannedTodos.keys), profile: profile, now: now,
                          dayStartHour: settings.dayStartHour, dayEndHour: settings.dayEndHour, calendar: calendar).gist
        }
    }

    /// "Work, 9 AM–5 PM" on a day you work, for the line above the day's list.
    func workLine(for day: Date) -> String? {
        let calendar = Calendar.current
        guard let shift = settings.workHours?.times(on: day, calendar: calendar).first(where: { calendar.isDate(day, inSameDayAs: now) ? $0.end > now : true })
        else { return nil }
        return "Work, " + Formats.range(shift.start, shift.end, calendar: calendar)
    }

    /// The time Runa would put a to-do in, if there's one worth suggesting now. Only for
    /// a to-do, only one at a time: after you've planned one it leaves you alone for an
    /// hour, and after a Skip for the day (Dec 21: "let's not just spam times").
    var suggestion: (card: DayCard, plan: DayBrief.Plan)? {
        guard let card = currentCard, answer(for: card) != "notNow",
              let plan = brief(for: card).plan, plan.todo != nil else { return nil }
        if isAnswered(card), let last = lastAnsweredAt, now.timeIntervalSince(last) < 3600 { return nil }
        return (card, plan)
    }

    var lead: Agenda.Lead {
        Agenda.lead(agenda(for: now), suggestion: suggestion?.plan.slot.start, now: now, calendar: .current)
    }

    /// "Tomorrow starts at 9 AM.", once today has nothing left.
    var tomorrowLine: String {
        let calendar = Calendar.current
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return "" }
        let first = agenda(for: tomorrow).rows.first { !$0.item.isMedicine }
        return first.map { "Tomorrow starts at \(Formats.time($0.start, calendar: calendar))." } ?? "Nothing booked tomorrow."
    }
}
