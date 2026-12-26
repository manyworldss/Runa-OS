import Foundation

/// What counts as a sensible time to suggest. One set of rules for the suggestion on
/// Today, the times after adding, Push to… and the week plan, so they never disagree.
///
/// Before Dec 21 a suggestion was any gap long enough: "4:47–6:17 PM", hard work ending
/// at 11 PM, or a start two minutes from now. The owner, after testing: "let's not just
/// spam times and dates that don't make sense." A time a person would pick themselves:
///
/// - starts on the hour or half hour (a quarter only when nothing else fits);
/// - leaves a few minutes to get to it, if it's soon;
/// - leaves the first hour after your day starts and the last one before it ends alone,
///   and doesn't put hard work in the last two;
/// - unless it's due today or tomorrow, or its date went by: then any free time counts.
///
/// The hours are rules of thumb, ours, not findings from a paper.
public enum PlanTime {
    /// The least notice before a block starts.
    public static let lead: TimeInterval = 5 * 60
    static let half: TimeInterval = 30 * 60
    static let quarter: TimeInterval = 15 * 60

    /// Due today or tomorrow, or its date went by: worth any free time there is.
    public static func isUrgent(_ todo: Todo, now: Date, calendar: Calendar) -> Bool {
        guard let due = todo.due else { return false }
        let gap = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: due)).day ?? 99
        return gap <= 1
    }

    /// The parts of `free` worth offering for work like this, in order.
    /// - Parameters:
    ///   - dayStart: when your day starts and ends, by your settings (`dayEnd` too).
    ///   - minimum: stretches shorter than this after trimming are dropped.
    public static func stretches(_ free: [DateInterval], dayStart: Date, dayEnd: Date, now: Date,
                                 hard: Bool, urgent: Bool, minimum: TimeInterval) -> [DateInterval] {
        let soonest = now.addingTimeInterval(lead)
        // A day shorter than six hours keeps its edges: there'd be too little left.
        let edges = !urgent && dayEnd.timeIntervalSince(dayStart) >= 6 * 3600
        let first = edges ? dayStart.addingTimeInterval(3600) : dayStart
        let last = edges ? dayEnd.addingTimeInterval(hard ? -2 * 3600 : -3600) : dayEnd
        return free.compactMap { stretch in
            let from = max(stretch.start, first, soonest), to = min(stretch.end, last)
            guard to > from else { return nil }
            let start = roundedUp(from, to: half)
            if to.timeIntervalSince(start) >= minimum { return DateInterval(start: start, end: to) }
            let tighter = roundedUp(from, to: quarter)
            guard to.timeIntervalSince(tighter) >= minimum else { return nil }
            return DateInterval(start: tighter, end: to)
        }
    }

    /// The next half hour (or quarter) at or after `date`. Clock time is counted from
    /// the reference date, which every time zone in use is a whole number of quarters from.
    static func roundedUp(_ date: Date, to step: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded(.up) * step)
    }

    /// One block for a to-do: the first stretch with room for all of it, else the
    /// roomiest one that's worth starting in. Hard work takes the roomiest straight away
    /// when it needs a long run.
    public static func block(for todo: Todo, in stretches: [DateInterval], minimum: TimeInterval) -> DateInterval? {
        let wanted = max(minimum, min(todo.blockMinutes * 60, 2 * 3600))
        if let fits = stretches.first(where: { $0.duration >= wanted }) {
            return DateInterval(start: fits.start, duration: wanted)
        }
        guard let longest = stretches.max(by: { $0.duration < $1.duration }), longest.duration >= minimum else { return nil }
        // A shortened session still ends on a quarter hour.
        return DateInterval(start: longest.start, duration: (longest.duration / quarter).rounded(.down) * quarter)
    }
}
