import Foundation

/// A to-do has a day it's for ("By Friday") and, once it's planned, a time on your calendar.
/// They're two halves of one answer, so changing either one carries the other.
///
/// Until Dec 23 each was changed on its own. A to-do from last week given a time next
/// Tuesday still said "From 16 Dec", and one put off to Friday kept its time tonight (the
/// owner: "it is saving, but it's not changing in the app").
public enum DayAndTime {
    /// The day it's for, once it has a time at `start`. You picked a time after that day, so
    /// the day follows; doing it early leaves the day where it is, and no day stays no day.
    public static func day(_ due: Date?, afterPlanning start: Date, calendar: Calendar) -> Date? {
        guard let due, calendar.startOfDay(for: start) > calendar.startOfDay(for: due) else { return due }
        return TodoLoad.moved(due, to: start, calendar: calendar)
    }

    /// What becomes of its time on the calendar when its day changes.
    public enum Time: Equatable, Sendable {
        /// Still before the new day: nothing to do.
        case stays
        case moves(DateInterval)
        /// Nothing is free on the new day, so it comes off the calendar.
        case comesOff
    }

    /// - Parameters:
    ///   - planned: its time now.
    ///   - busy: what else is on the calendar on the new day.
    ///   - free: the new day's free stretches, for when the same time of day is taken.
    public static func time(_ planned: DateInterval, from old: Date?, to new: Date?, busy: [CalendarItem], free: [DateInterval],
                            now: Date, calendar: Calendar) -> Time {
        guard let new else { return .stays }
        let its = calendar.startOfDay(for: planned.start), day = calendar.startOfDay(for: new)
        guard its != day else { return .stays }
        // Planned for the day it was for (or after it), so the day moving means the plan
        // moves. Planned earlier than that, it was going to be done early, and still is.
        let wasOnItsDay = old.map { its >= calendar.startOfDay(for: $0) } ?? false
        guard its > day || wasOnItsDay else { return .stays }

        let same = DateInterval(start: TodoLoad.moved(planned.start, to: day, calendar: calendar), duration: planned.duration)
        let taken = busy.contains { !$0.isAllDay && $0.start < same.end && $0.end > same.start }
        if !taken, same.start > now { return .moves(same) }
        guard let stretch = free.first(where: { $0.end > now && $0.end.timeIntervalSince(max($0.start, now)) >= planned.duration }) else { return .comesOff }
        return .moves(DateInterval(start: max(stretch.start, now), duration: planned.duration))
    }
}
