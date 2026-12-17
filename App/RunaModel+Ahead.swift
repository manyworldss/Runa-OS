import Foundation
import SwiftData

extension RunaModel {
    /// "Not relevant": Runa stops counting and showing every event with this name
    /// (a holiday, someone else's flight on a shared calendar). The event stays in
    /// your calendar. Undo from Settings → Hidden events.
    func hideEvent(_ item: CalendarItem) {
        settings.hiddenEvents[item.kindKey] = item.title
        calendarService.hiddenKinds = Set(settings.hiddenEvents.keys)
        scheduleInsightsUpdate()
    }

    func unhideEvent(kind: String) {
        settings.hiddenEvents[kind] = nil
        calendarService.hiddenKinds = Set(settings.hiddenEvents.keys)
        scheduleInsightsUpdate()
    }
}

/// What the Week screen adds beyond the 7-day view: a week further ahead with a lot
/// due, how planned to-dos turned out, and any single day's line with its free stretches.
extension RunaModel {
    /// The first week in days 7–20 with 3 or more to-dos due, if any (see `Insights.crunch`).
    func crunch() -> Insights.Crunch? {
        Insights.crunch(todos: todos, now: now, calendar: .current)
    }

    /// The last 4 weeks of to-dos: did the ones with a time on the calendar get done
    /// more often? "Planned" means a "Focus · name" event existed at some point, in
    /// any calendar, from 4 weeks back to a week ahead.
    func followThrough() -> FollowThrough {
        let calendar = Calendar.current
        guard let from = calendar.date(byAdding: .day, value: -28, to: now),
              let to = calendar.date(byAdding: .day, value: 7, to: now) else { return FollowThrough() }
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
    func line(for day: Date) -> (events: [DayLine.Event], start: Date, end: Date) {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: day)
        var start = calendar.date(byAdding: .hour, value: settings.dayStartHour, to: midnight) ?? midnight
        var end = calendar.date(byAdding: .hour, value: settings.dayEndHour, to: midnight) ?? midnight.addingTimeInterval(86_400)
        let items = calendarService.items(on: day, excluding: settings.excludedCalendarIDs, dayEndHour: settings.dayEndHour)
            .filter { !$0.isAllDay }
        let events = items.map { item in
            DayLine.Event(start: item.start, end: item.end, title: item.isPrivate ? "Private" : item.title)
        }
        if let first = events.map(\.start).min(), first < start { start = max(first, midnight) }
        if let last = events.map(\.end).max(), last > end { end = min(last, midnight.addingTimeInterval(86_400)) }
        return (DayLine.arrange(events, from: start, to: end), start, end)
    }

    /// A day's timed events as they are, overlaps kept, for Week's By time grid. (The
    /// line trims overlaps so it never runs backwards in time; the grid puts them side
    /// by side instead.) Private events unnamed, as everywhere.
    func events(on day: Date) -> [DayLine.Event] {
        calendarService.items(on: day, excluding: settings.excludedCalendarIDs, dayEndHour: settings.dayEndHour)
            .filter { !$0.isAllDay && $0.end > $0.start }
            .map { DayLine.Event(start: $0.start, end: $0.end, title: $0.isPrivate ? "Private" : $0.title) }
            .sorted { $0.start < $1.start }
    }

    /// Free stretches of half an hour or more on a day; today's start from the next
    /// quarter hour, so nothing is offered in the past.
    func freeStretches(on day: Date) -> [DateInterval] {
        let line = line(for: day)
        let quarter = 15.0 * 60
        let soon = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter)
        let start = max(line.start, soon)
        guard line.end > start else { return [] }
        return DayLine.freeStretches(line.events, from: start, to: line.end)
    }

    /// The block for a to-do at the start of a free stretch: its padded size, at least
    /// 30 minutes and at most 2 hours, never longer than the stretch.
    func block(for todo: Todo, in stretch: DateInterval) -> DateInterval {
        let wanted = max(30, min(todo.plannedMinutes, 120)) * 60
        return DateInterval(start: stretch.start, duration: min(wanted, stretch.duration))
    }
}
