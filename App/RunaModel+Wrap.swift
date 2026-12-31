import Foundation
import SwiftData

/// Tonight and Your week (`Wrap` in RunaCore), worked out on this device from your calendar and
/// your to-dos, once a minute with the rest of the week. Nothing here is sent anywhere.
extension RunaModel {
    func refreshWraps(week: Insights.Week) {
        let calendar = Calendar.current
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>())) ?? []
        let finished = entries.sorted { $0.createdAt < $1.createdAt }
            .map { entry in
                // Something you're making time for counts as done on a day you did it.
                let noted = !entry.done && entry.todo.makeTime?.did(on: now, calendar: calendar) == true
                return Scorecard.Finished(name: entry.name, doneAt: noted ? now : entry.done ? entry.doneAt : nil)
            }

        var day: Wrap.Tonight?
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaTonight YES`: show Tonight at any hour, for screenshots.
        let evening = Wrap.isEvening(now, eveningHour: settings.eveningHour, calendar: calendar) || UserDefaults.standard.bool(forKey: "RunaTonight")
        #else
        let evening = Wrap.isEvening(now, eveningHour: settings.eveningHour, calendar: calendar)
        #endif
        if evening {
            let today = calendar.startOfDay(for: now)
            let blocks = calendar.date(byAdding: .day, value: 1, to: today).map {
                calendarService.items(from: today, to: $0, excluding: []).filter { $0.title.hasPrefix("Focus · ") }
            } ?? []
            var load: Wrap.DayLoad?
            var start: Date?
            if week.days.count > 1 {
                let tomorrow = week.days[1]
                load = Wrap.DayLoad(day: tomorrow.day, bookedMinutes: tomorrow.bookedMinutes, level: tomorrow.level)
                // The first thing with a time, from when your day starts: an early pill
                // reminder isn't when tomorrow starts.
                let dayStart = calendar.date(bySettingHour: settings.dayStartHour, minute: 0, second: 0, of: tomorrow.day) ?? tomorrow.day
                start = week.itemsByDay[1]
                    .filter { !$0.isAllDay && !$0.isMedicine && $0.end > dayStart }
                    .map { max($0.start, dayStart) }
                    .min()
            }
            let wrap = Wrap.tonight(todos: todos, finished: finished, blocks: blocks, tomorrow: load, tomorrowStart: start,
                                now: now, calendar: calendar)
            day = wrap.isEmpty ? nil : wrap
        }
        if day != tonight { tonight = day }

        var weekly: Wrap.WeekAhead?
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaWeekAhead YES`: show Your week on any day, for screenshots.
        let weekStart = Wrap.isWeekStart(now, calendar: calendar) || UserDefaults.standard.bool(forKey: "RunaWeekAhead")
        #else
        let weekStart = Wrap.isWeekStart(now, calendar: calendar)
        #endif
        if weekStart {
            let days = week.days.map { Wrap.DayLoad(day: $0.day, bookedMinutes: $0.bookedMinutes, level: $0.level) }
            weekly = Wrap.weekAhead(finished: finished, days: days,
                               upcomingHours: week.upcomingHours, usualHours: week.usualHours, change: week.change,
                               todos: todos, now: now, calendar: calendar)
        }
        if weekly != weekAhead { weekAhead = weekly }
    }
}
