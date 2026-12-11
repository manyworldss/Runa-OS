import Foundation

// Looking further ahead, and looking back at what got done. Plain rules, like the
// rest of RunaCore, so every number on the Week screen can be checked by hand.

extension DayLine {
    /// The free stretches between `start` and `end` of at least `minimum` seconds, in
    /// order. Events must be arranged (sorted, not overlapping), as `arrange` returns.
    public static func freeStretches(_ events: [Event], from start: Date, to end: Date,
                                     minimum: TimeInterval = 30 * 60) -> [DateInterval] {
        guard end > start else { return [] }
        var result: [DateInterval] = []
        var cursor = start
        for event in events.sorted(by: { $0.start < $1.start }) where event.end > cursor {
            if event.start > cursor {
                let gapEnd = min(event.start, end)
                if gapEnd.timeIntervalSince(cursor) >= minimum { result.append(DateInterval(start: cursor, end: gapEnd)) }
            }
            cursor = max(cursor, event.end)
            if cursor >= end { break }
        }
        if end.timeIntervalSince(cursor) >= minimum { result.append(DateInterval(start: cursor, end: end)) }
        return result
    }
}

extension Insights {
    /// A week further ahead that's shaping up heavy, found while there's still time to
    /// move things. The 7-day view only sees a crunch once it's already here.
    public struct Crunch: Equatable, Sendable {
        /// The first day of the 7-day window (7 or 14 days from today).
        public let start: Date
        /// Booked calendar hours in that window.
        public let bookedHours: Double
        /// Hours of to-dos due in that window (padded, as everywhere in Runa).
        public let todoHours: Double
        /// Your usual week, from the last 4 weeks.
        public let usualHours: Double
        /// To-dos due in that window, soonest first.
        public let due: [Todo]

        public var totalHours: Double { bookedHours + todoHours }
        public var change: Double { totalHours / max(usualHours, 1) }
    }

    /// The first of the next two weeks after this one (days 7–13, then 14–20) that is
    /// at least 1.3× your usual week and 4 hours over it, or has 3 or more to-dos due.
    /// Our cut-offs, chosen to stay quiet on ordinary weeks; they're worth checking
    /// against how testers' weeks actually go.
    ///
    /// - Parameters:
    ///   - later: calendar events from day 7 through day 20.
    ///   - usualHours: `Week.usualHours`; without enough history there's no baseline
    ///     and only the to-do count can flag a week.
    public static func crunch(later: [CalendarItem], todos: [Todo], usualHours: Double?,
                              now: Date, calendar: Calendar) -> Crunch? {
        let today = calendar.startOfDay(for: now)
        for offset in [7, 14] {
            guard let start = calendar.date(byAdding: .day, value: offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { continue }
            let window = DateInterval(start: start, end: end)
            let booked = later
                .filter { !$0.isAllDay && $0.start >= start && $0.start < end }
                .reduce(0.0) { $0 + min($1.end, end).timeIntervalSince($1.start) } / 3600
            let due = todos
                .filter { !$0.done && ($0.due.map { window.contains($0) && $0 < end } ?? false) }
                .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
            let todoHours = due.reduce(0.0) { $0 + $1.plannedMinutes } / 60
            let total = booked + todoHours
            let heavy = usualHours.map { total >= $0 * 1.3 && total >= $0 + 4 } ?? false
            if heavy || due.count >= 3 {
                return Crunch(start: start, bookedHours: booked, todoHours: todoHours,
                              usualHours: usualHours ?? total, due: due)
            }
        }
        return nil
    }
}

extension Insights {
    /// Slack: hours free before a to-do is due, minus the hours it needs (padded).
    /// Runa's measure of urgency, worked out instead of asked: a due date alone says
    /// little ("Friday" is relaxed on an empty week and tight on a packed one), and
    /// asking people how urgent things are gets "very" for almost everything.
    /// Planning by least slack first is a standard scheduling rule.
    ///
    /// Free time counts stretches of 30 minutes or more, before the due day (on the
    /// day itself if it's due today or overdue). nil without a due date, or when it's
    /// due beyond the 7 days Runa reads.
    public static func slack(for todo: Todo, in week: Week, now: Date, calendar: Calendar) -> Double? {
        guard !todo.done, let due = todo.due, let lastDay = week.days.last?.day else { return nil }
        let today = calendar.startOfDay(for: now)
        let dueDay = calendar.startOfDay(for: due)
        guard dueDay <= lastDay else { return nil }
        let free = week.days
            .filter { dueDay <= today ? calendar.isDate($0.day, inSameDayAs: today) : $0.day < dueDay }
            .flatMap(\.freeBlocks)
            .reduce(0.0) { $0 + $1.duration }
        return (free / 60 - todo.plannedMinutes) / 60
    }

    /// Tight: less than twice the time it needs is free before it's due (slack under
    /// the to-do's own length). Our cut-off.
    public static func isTight(_ todo: Todo, slack: Double) -> Bool {
        slack < todo.plannedMinutes / 60
    }
}

extension Insights {
    /// Words that only say it's a deadline. Dropped from a deadline's name for its
    /// focus block ("Problem set due" → "Focus · Problem set") and ignored when
    /// matching it to a to-do. "exam", "quiz" and the like stay: they're the subject.
    static let deadlineOnlyWords: Set<String> = ["due", "deadline", "submit", "submission"]
    /// Ignored when matching only.
    static let fillerWords: Set<String> = ["the", "a", "an", "for", "to", "of", "and", "my", "on", "at", "by", "do",
                                           "is", "it", "be", "me", "up", "go", "so", "or", "as", "if", "no", "we", "us",
                                           "finish", "work", "turn", "in", "start", "study"]

    /// A calendar deadline's name without "due": what its focus block is called.
    public static func deadlineName(_ title: String) -> String {
        let kept = title.split(separator: " ").filter { word in
            !deadlineOnlyWords.contains(word.lowercased().trimmingCharacters(in: .punctuationCharacters))
        }
        let name = kept.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return name.isEmpty ? title : name
    }

    /// Whether a to-do is the work for a calendar deadline: they share a word that
    /// names the subject ("econ essay" and "Econ essay due"; "HW 3" and "hw 3 due"),
    /// and if the to-do has a due date, it's within a day of the deadline. So
    /// finishing the to-do, or planning it, answers the deadline too, instead of Runa
    /// still telling you about it.
    public static func covers(_ todo: Todo, deadline: CalendarItem, calendar: Calendar) -> Bool {
        func subjectWords(_ text: String) -> Set<String> {
            Set(text.lowercased()
                .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
                .map(String.init)
                .filter { !deadlineOnlyWords.contains($0) && !fillerWords.contains($0) }
                .filter { $0.count >= 2 || $0.contains(where: \.isNumber) })
        }
        let shared = subjectWords(todo.name).intersection(subjectWords(deadline.title))
        // A number alone ("3") is too weak; it needs a word with it.
        guard shared.contains(where: { $0.contains(where: \.isLetter) }) else { return false }
        if let due = todo.due {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: due),
                                               to: calendar.startOfDay(for: deadline.start)).day ?? 0
            return abs(days) <= 1
        }
        return true
    }
}

/// Did planning a to-do make it more likely to get done? Counts finished to-dos that
/// had a time on the calendar against those that didn't. Deciding when and where makes
/// follow-through more likely (implementation intentions; Gollwitzer, 1999); this shows
/// whether that holds for you.
public struct FollowThrough: Equatable, Sendable {
    public var planned = 0
    public var plannedDone = 0
    public var unplanned = 0
    public var unplannedDone = 0

    public init() {}

    /// Enough to say anything: at least 4 to-dos, at least one of them planned.
    public var isMeaningful: Bool { planned + unplanned >= 4 && planned >= 1 }

    /// - Parameter todos: to-dos from the period, with whether each ever had a time
    ///   on the calendar. Only to-dos that are done or past due count: an open one
    ///   that isn't due yet hasn't had its chance.
    public static func count(_ todos: [(todo: Todo, planned: Bool)], now: Date) -> FollowThrough {
        var result = FollowThrough()
        for entry in todos {
            let settled = entry.todo.done || (entry.todo.due.map { $0 < now } ?? false)
            guard settled else { continue }
            if entry.planned {
                result.planned += 1
                if entry.todo.done { result.plannedDone += 1 }
            } else {
                result.unplanned += 1
                if entry.todo.done { result.unplannedDone += 1 }
            }
        }
        return result
    }
}
