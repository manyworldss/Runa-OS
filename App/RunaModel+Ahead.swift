import Foundation
import SwiftData

extension RunaModel {
    /// "Not relevant": Runa stops counting and showing every event with this name
    /// (a holiday, someone else's flight on a shared calendar). The event stays in
    /// your calendar. Undo from Settings → Hidden events.
    func hideEvent(_ item: CalendarItem) {
        settings.hiddenEvents[item.kindKey] = item.title
        calendarService.hiddenKinds = Set(settings.hiddenEvents.keys)
        updateInsights()
    }

    func unhideEvent(kind: String) {
        settings.hiddenEvents[kind] = nil
        calendarService.hiddenKinds = Set(settings.hiddenEvents.keys)
        updateInsights()
    }
}

/// What the Week screen adds beyond the 7-day view: a heavy week further ahead,
/// how planned to-dos turned out, and any single day's line with its free stretches.
extension RunaModel {
    /// The first heavy week in days 7–20, if any (see `Insights.crunch`).
    func crunch() -> Insights.Crunch? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: 7, to: today),
              let end = calendar.date(byAdding: .day, value: 21, to: today) else { return nil }
        let later = calendarService.items(from: start, to: end, excluding: settings.excludedCalendarIDs)
        return Insights.crunch(later: later, todos: todos, usualHours: week?.usualHours, now: now, calendar: calendar)
    }

    /// The last 4 weeks of to-dos: did the ones with a time on the calendar get done
    /// more often? "Planned" means a "Focus · name" event existed at some point, in
    /// any calendar, from 4 weeks back to a week ahead.
    func followThrough() -> FollowThrough {
        let calendar = Calendar.current
        // Whole days, so the calendar's answer is reused (see `updateInsights`).
        let today = calendar.startOfDay(for: now)
        guard let from = calendar.date(byAdding: .day, value: -28, to: today),
              let to = calendar.date(byAdding: .day, value: 8, to: today) else { return FollowThrough() }
        let focusTitles = Set(calendarService.items(from: from, to: to, excluding: []).map(\.title))
        let descriptor = FetchDescriptor<TodoEntry>(predicate: #Predicate { $0.createdAt >= from })
        let entries = (try? context.fetch(descriptor)) ?? []
        let todos = entries.map { entry in
            (todo: entry.todo, planned: focusTitles.contains(Todo.blockTitle(for: entry.name)))
        }
        return FollowThrough.count(todos, now: now)
    }

    /// Any day as a line, like the home screen's today: your day window, stretched to
    /// fit an early start or late finish, private events unnamed.
    func line(for day: Date) -> DayWindow {
        kept("line|\(day.timeIntervalSinceReferenceDate)") { makeLine(for: day) }
    }

    private func makeLine(for day: Date) -> DayWindow {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: day)
        var start = calendar.date(byAdding: .hour, value: settings.dayStartHour, to: midnight) ?? midnight
        var end = calendar.date(byAdding: .hour, value: settings.dayEndHour, to: midnight) ?? midnight.addingTimeInterval(86_400)
        let items = calendarService.items(on: day, excluding: settings.excludedCalendarIDs, dayEndHour: settings.dayEndHour)
            .filter { !$0.isAllDay }
        let events = items.map { item in
            let weight = item.isPrivate ? 1 : profile.weight(for: item.kindKey)
            return DayLine.Event(start: item.start, end: item.end,
                                 difficulty: Int((3 + (weight - 1) / 0.15).rounded()),
                                 title: item.isPrivate ? "Private" : item.title)
        }
        if let first = events.map(\.start).min(), first < start { start = max(first, midnight) }
        if let last = events.map(\.end).max(), last > end { end = min(last, midnight.addingTimeInterval(86_400)) }
        return (DayLine.arrange(events, from: start, to: end), start, end, closedTimes(on: day))
    }

    /// Free stretches of half an hour or more on a day; today's start from the next
    /// quarter hour, so nothing is offered in the past.
    func freeStretches(on day: Date) -> [DateInterval] {
        let line = line(for: day)
        let quarter = 15.0 * 60
        let soon = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter)
        let start = max(line.start, soon)
        guard line.end > start else { return [] }
        let free = DayLine.freeStretches(line.events, from: start, to: line.end)
        return WorkHours.outside(line.closed, free)
    }

    /// The work hours Runa leaves alone on a day, to show why they aren't free.
    func workKeptClear(on day: Date) -> [DateInterval] {
        settings.workHours?.keptClear(on: day, calendar: .current) ?? []
    }

    /// Time that can be empty and still isn't on offer: work, unless you fit things in
    /// there; the hours after a night up; and before or after your day, which the line
    /// stretches past for an early start ("5–6 AM, Plan…" was offered before a 6 AM
    /// flight, Dec 22). The lists, the arc and the bars all leave out the same time.
    func closedTimes(on day: Date) -> [DateInterval] {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: day)
        let from = calendar.date(byAdding: .hour, value: settings.dayStartHour, to: midnight) ?? midnight
        let to = calendar.date(byAdding: .hour, value: settings.dayEndHour, to: midnight) ?? midnight.addingTimeInterval(86_400)
        return [DateInterval(start: midnight, end: max(from, midnight)), DateInterval(start: to, duration: 86_400)]
            + workKeptClear(on: day) + nightRest
    }

    /// The hours after each night up, from last night's to next week's (`NightRest`).
    /// Asked from yesterday, so a shift that began before midnight, or is over, counts.
    var nightRest: [DateInterval] {
        kept("nightRest") {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: now)
            let days = (-1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
            guard let from = days.first, let to = days.last else { return [] }
            return NightRest.times(after: calendarService.items(from: from, to: to, excluding: settings.excludedCalendarIDs),
                                   work: settings.workHours, days: days, calendar: calendar)
        }
    }

    /// The block for a to-do at the start of a free stretch: an hour or what you said, at least
    /// 30 minutes and at most 2 hours, never longer than the stretch.
    func block(for todo: Todo, in stretch: DateInterval) -> DateInterval {
        let wanted = max(30, min(todo.blockMinutes, 120)) * 60
        return DateInterval(start: stretch.start, duration: min(wanted, stretch.duration))
    }
}
