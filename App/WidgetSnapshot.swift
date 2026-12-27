import Foundation
#if os(iOS)
import WidgetKit
#endif

extension RunaModel {
    /// Saves what the widgets show and asks them to redraw, only when it changed.
    /// Called after every insight update, so the widget is as fresh as the last time
    /// Runa was open (the widget says when that was if it gets old).
    func publishSnapshot(week: Insights.Week, upcoming: [CalendarItem]) {
        #if os(iOS)
        let calendar = Calendar.current
        let dayInsights = Insights.find(in: week, upcoming: upcoming, now: now, calendar: calendar,
                                        limit: 30, hidden: settings.hiddenInsights)
        let days: [RunaSnapshot.Day] = week.days.enumerated().map { index, forecast in
            // Today as a whole day (the week's today starts now), so the widget stays
            // right later in the day.
            let full = index == 0
                ? DayForecast.make(
                    day: forecast.day,
                    items: calendarService.items(on: forecast.day, excluding: settings.excludedCalendarIDs, dayEndHour: settings.dayEndHour),
                    records: [],
                    dayStartHour: settings.dayStartHour,
                    dayEndHour: settings.dayEndHour,
                    profile: profile,
                    todoMinutes: TodoLoad.minutes(on: forecast.day, todos: todos, planned: Set(plannedTodos.keys), now: now, calendar: calendar),
                    work: settings.workHours?.times(on: forecast.day, calendar: calendar) ?? [],
                    fitsAtWork: settings.workHours?.fitsThingsIn ?? false,
                    rest: nightRest,
                    calendar: calendar)
                : forecast
            let line = dayInsights.first { $0.day.map { calendar.isDate($0, inSameDayAs: forecast.day) } ?? false }?.title
            // The day as the app draws it, without names: when, how hard, and whether
            // it's a to-do you planned (a private appointment is just a block).
            let drawn = self.line(for: forecast.day)
            let done = finishedNames
            return RunaSnapshot.Day(
                date: full.day,
                level: full.level.rawValue,
                bookedMinutes: full.bookedMinutes,
                todoMinutes: full.todoMinutes,
                percent: Int((full.ratio * 100).rounded()),
                eventCount: full.eventCount,
                free: full.freeBlocks.map { RunaSnapshot.Interval(start: $0.start, end: $0.end) },
                line: line,
                window: RunaSnapshot.Interval(start: drawn.start, end: drawn.end),
                blocks: drawn.events.map { event in
                    RunaSnapshot.Block(start: event.start, end: event.end, hard: DayDrawing.isHard(event),
                                       plan: DayDrawing.isPlan(event.title, done: done))
                }
            )
        }
        // In words since Dec 27: "1.3× your usual week" had to be worked out.
        let weekLine = week.change.map {
            $0 >= Insights.heavierFrom ? "Heavier than usual" : $0 <= Insights.lighterFrom ? "Lighter than usual" : "About as usual"
        } ?? "\(Insights.hours(week.upcomingHours)) booked over 7 days"
        let snapshot = RunaSnapshot(
            generatedAt: now,
            eveningHour: settings.eveningHour,
            days: days,
            weekLine: weekLine,
            topInsight: insights.first?.title,
            openTodos: todos.filter(\.comesUp).count
        )
        if snapshot.save() {
            WidgetCenter.shared.reloadTimelines(ofKind: RunaSnapshot.widgetKind)
        }
        #endif
    }
}
