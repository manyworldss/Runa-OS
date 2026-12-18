import Foundation

/// **Debrief** (the evening) and **Briefing** (the day your week starts), as Runa calls
/// them (owner, Dec 18: "Weekly or daily summaries could be good", then "We must have our
/// own identity"). Runa drafts both from what it already has, your calendar and your
/// to-dos; there's nothing to write or rate.
///
/// Why these names and not "shutdown" or "weekly review": other planners make the
/// summary a ritual you perform, writing a reflection and dragging tasks around. Runa's
/// identity is the forecast: it reads your calendar and tells you what's coming. The
/// words come from the same place as Runway, aviation, where a briefing sets up what's
/// ahead and a debrief closes what happened so nothing is carried loose into the next
/// flight. It's also where Human Factors as a field grew up.
///
/// They close loops, they don't grade. Debrief exists to give every to-do that was meant
/// for today and is still open a next step, because an unfinished goal keeps coming back
/// to mind until there's a specific plan for it, and making that plan is enough to stop
/// it (Masicampo & Baumeister, 2011). It never scores the day: Runa stopped measuring
/// days on Dec 15, and a summary that judged would bring that back by another door.
///
/// Briefing looks ahead first (the next 7 days, what's due), then back in one quiet line.
public enum Wrap {
    // MARK: - Debrief

    public struct Debrief: Equatable, Sendable {
        /// To-dos ticked off today, by name, earliest first.
        public let done: [String]
        /// Open to-dos due today or before: what "Move to tomorrow" moves.
        public let leftOver: [Todo]
        /// Open to-dos due later whose focus block today has ended: still open after
        /// their time, so they need a new one rather than a new date.
        public let missedBlocks: [String]
        /// "Tomorrow looks heavy: 6.5h booked, from 9 AM." Times only, never an event's
        /// name, so it can go on the lock screen too.
        public let tomorrow: String

        /// "2 to-dos still open from today", or "3 to-dos done today".
        public var title: String {
            let open = leftOver.count + missedBlocks.count
            if open > 0 { return "\(count(open)) still open from today" }
            return "\(count(done.count)) done today"
        }

        /// Nothing done and nothing left: no wrap-up to show.
        public var isEmpty: Bool { done.isEmpty && leftOver.isEmpty && missedBlocks.isEmpty }
    }

    /// Whether Debrief shows: from your evening hour until the day ends.
    public static func isEvening(_ now: Date, eveningHour: Int, calendar: Calendar) -> Bool {
        calendar.component(.hour, from: now) >= eveningHour
    }

    /// Today's Debrief. `finished` is every to-do with when it was ticked off; `blocks`
    /// is today's calendar (only Runa's focus blocks are read); `tomorrow` is tomorrow's
    /// booked time and level, and `tomorrowStart` its first timed event.
    public static func debrief(todos: [Todo], finished: [Scorecard.Finished], blocks: [CalendarItem],
                           tomorrow: DayLoad?, tomorrowStart: Date?, now: Date, calendar: Calendar) -> Debrief {
        let done = finished
            .compactMap { item in item.doneAt.flatMap { calendar.isDate($0, inSameDayAs: now) ? (item.name, $0) : nil } }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
        let open = todos.filter { !$0.done }
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let leftOver = open.filter { todo in todo.due.map { $0 < endOfToday } ?? false }
        let leftNames = Set(leftOver.map(\.name))
        let ended = blocks.filter { $0.title.hasPrefix("Focus · ") && $0.end <= now && calendar.isDate($0.start, inSameDayAs: now) }
        let missed = ended
            .map { String($0.title.dropFirst("Focus · ".count)) }
            .filter { name in name != Todo.plainFocus && !leftNames.contains(name) && open.contains { $0.name == name } }
        var seen = Set<String>()
        return Debrief(done: done, leftOver: leftOver, missedBlocks: missed.filter { seen.insert($0).inserted },
                   tomorrow: tomorrowLine(tomorrow, start: tomorrowStart, calendar: calendar))
    }

    /// A day's booked time and level, as Debrief and Briefing need it.
    public struct DayLoad: Equatable, Sendable {
        public let day: Date
        public let bookedMinutes: Int
        public let level: LoadLevel

        public init(day: Date, bookedMinutes: Int, level: LoadLevel) {
            self.day = day
            self.bookedMinutes = bookedMinutes
            self.level = level
        }
    }

    static func tomorrowLine(_ load: DayLoad?, start: Date?, calendar: Calendar) -> String {
        guard let load, load.bookedMinutes > 0 else { return "Tomorrow is open: nothing booked." }
        let booked = Insights.hours(Double(load.bookedMinutes) / 60) + " booked"
        let from = start.map { ", from " + Formats.time($0, calendar: calendar) } ?? ""
        return "Tomorrow looks \(load.level.rawValue): \(booked)\(from)."
    }

    // MARK: - Briefing

    public struct Briefing: Equatable, Sendable {
        /// To-dos ticked off in the last 7 days.
        public let doneCount: Int
        /// Focus blocks that ended in the last 7 days, and how many ended with the to-do
        /// done (`Scorecard`). Both 0 when none were judged.
        public let blocksKept: Int
        public let blocksJudged: Int
        /// "This week: 9 to-dos done, 4 of 6 planned blocks ended with the to-do done."
        /// Nil when there's nothing to report.
        public let lookingBack: String?
        /// "Next 7 days: 14.5h booked, most on Thursday (8.5h)." with the comparison with
        /// your usual week only when there's history behind it.
        public let ahead: String
        /// "First up: “Econ essay” (due Fri), then 2 more in the next 7 days." Nil with
        /// nothing due within the week.
        public let due: String?
        /// Open to-dos: Runway is offered from 2.
        public let openTodos: Int
    }

    /// Whether today starts your week (Sunday, or Monday, as the phone's calendar has it):
    /// the day Briefing shows.
    public static func isWeekStart(_ now: Date, calendar: Calendar) -> Bool {
        calendar.component(.weekday, from: now) == calendar.firstWeekday
    }

    public static func briefing(finished: [Scorecard.Finished], outcomes: [Scorecard.BlockOutcome],
                            days: [DayLoad], upcomingHours: Double, usualHours: Double?, change: Double?,
                            todos: [Todo], now: Date, calendar: Calendar) -> Briefing {
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        let doneCount = finished.filter { ($0.doneAt.map { $0 >= weekAgo && $0 <= now }) ?? false }.count
        let recent = outcomes.filter { $0.end >= weekAgo && $0.end <= now }
        let kept = recent.filter(\.kept).count

        // Only what there is to say: "0 to-dos done" is a verdict, not news.
        var parts: [String] = []
        if doneCount > 0 { parts.append("\(count(doneCount)) done") }
        if !recent.isEmpty {
            parts.append("\(kept) of \(recent.count) planned block\(recent.count == 1 ? "" : "s") ended with the to-do done")
        }
        let back = parts.isEmpty ? nil : "This week: " + parts.joined(separator: ", ") + "."

        var ahead = "Next 7 days: " + Insights.hours(upcomingHours) + " booked"
        if let busiest = days.max(by: { $0.bookedMinutes < $1.bookedMinutes }), busiest.bookedMinutes >= 60,
           days.filter({ $0.bookedMinutes > 0 }).count > 1 {
            let name = Insights.dayName(busiest.day, now: now, calendar: calendar)
            ahead += ", most \(name == "today" || name == "tomorrow" ? name : "on " + name) (\(Insights.hours(Double(busiest.bookedMinutes) / 60)))"
        }
        ahead += "."
        if let change, let usualHours {
            if change >= Insights.heavierFrom { ahead += " Heavier than your usual \(Insights.hours(usualHours))." }
            else if change <= Insights.lighterFrom { ahead += " Lighter so far than your usual \(Insights.hours(usualHours))." }
            else { ahead += " About your usual." }
        }

        let open = todos.filter { !$0.done }
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: now)) ?? now
        let dueSoon = open.filter { ($0.due.map { $0 < weekEnd }) ?? false }
            .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        var due: String?
        if let first = dueSoon.first, let date = first.due {
            let when = TodoLoad.duePhrase(date, now: now, calendar: calendar)
            let more = dueSoon.count - 1
            due = "First up: “\(first.name)” (\(when))" + (more > 0 ? ", then \(more) more in the next 7 days." : ".")
        }
        return Briefing(doneCount: doneCount, blocksKept: kept, blocksJudged: recent.count,
                    lookingBack: back, ahead: ahead, due: due, openTodos: open.count)
    }

    static func count(_ number: Int) -> String { number == 1 ? "1 to-do" : "\(number) to-dos" }
}
