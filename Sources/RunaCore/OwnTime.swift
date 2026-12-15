import Foundation

/// Planning it yourself: a time you pick, down to the minute, instead of the one Runa
/// found. Runa still says what the time runs into, but doesn't stop you: you know things
/// the calendar doesn't (a class you skip, a meeting that always ends early). Suggest,
/// don't decide (Parasuraman, Sheridan & Wickens, 2000).
public enum OwnTime {
    /// Lengths you can pick, in minutes: quarter hours from 15 minutes to 4 hours.
    public static let lengths = Array(stride(from: 15, through: 240, by: 15))

    /// What a time you're picking overlaps, in order. Not all-day events or medicine
    /// (neither takes time), and not `ignoring` (the block you're moving).
    public static func clashes(_ interval: DateInterval, with items: [CalendarItem], ignoring title: String? = nil) -> [CalendarItem] {
        items
            .filter { !$0.isAllDay && !$0.isMedicine && $0.title != title && $0.start < interval.end && $0.end > interval.start }
            .sorted { $0.start < $1.start }
    }

    /// "Overlaps “Stats lecture”, 9–10:30 AM." Nil when the time is free. Private events
    /// stay private here too, and a focus block says whose it is.
    public static func clashNote(_ interval: DateInterval, with items: [CalendarItem], ignoring title: String? = nil, calendar: Calendar) -> String? {
        let found = clashes(interval, with: items, ignoring: title)
        guard let first = found.first else { return nil }
        if found.count > 1 {
            return "Overlaps \(found.count) events, from \(Formats.time(first.start, calendar: calendar))."
        }
        return "Overlaps \(name(first)), \(Formats.range(first.start, first.end, calendar: calendar))."
    }

    static func name(_ item: CalendarItem) -> String {
        if item.isPrivate { return "a private event" }
        if item.title.hasPrefix("Focus · ") {
            let planned = String(item.title.dropFirst("Focus · ".count))
            return planned == Todo.plainFocus ? "your focus time" : "your time for “\(planned)”"
        }
        return "“\(item.title)”"
    }

    /// A length to start from: the to-do's block (its padded time, to the quarter hour,
    /// 2 hours at most), or an hour for plain focus time. Always one of `lengths`.
    public static func startingLength(for todo: Todo?) -> Int {
        let minutes = todo.map { Int(min($0.blockMinutes, 120)) } ?? 60
        return lengths.min { abs($0 - minutes) < abs($1 - minutes) } ?? 60
    }

    /// Where the time picker starts: Runa's own suggestion if there is one, otherwise the
    /// next quarter hour (on `day`, if that's later today or another day: its start).
    public static func startingTime(suggested: Date?, day: Date, now: Date, dayStartHour: Int, calendar: Calendar) -> Date {
        if let suggested, suggested > now { return suggested }
        let quarter = 15.0 * 60
        let soon = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter)
        let dayStart = calendar.date(bySettingHour: dayStartHour, minute: 0, second: 0, of: calendar.startOfDay(for: day)) ?? day
        return max(soon, dayStart)
    }
}
