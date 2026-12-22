import Foundation

/// When you work, if it isn't on your calendar: the days and from–to.
///
/// Dec 21, from the audit of whole weeks (`swift run RunaAudit weeks`): for someone with a
/// 9-to-5 and only their meetings on the calendar, 73% of the times Runa offered fell in
/// work or the trip there. The calendar is what Runa knows, and most people's job isn't
/// on it.
///
/// It's time Runa doesn't offer, unless you say you can fit things in there too. It isn't
/// an event and doesn't count as load: every weekday would read heavy, and the reading
/// would say nothing.
///
/// Off, and never asked about in setup (owner, Dec 22: "We don't necessarily need to push
/// them to use it at work or not"). Some people keep work and the rest apart and some mix
/// them, and which one you are is a preference, not something to guess (Kreiner, 2006).
public struct WorkHours: Equatable, Sendable {
    /// Weekdays as `Calendar` numbers them: 1 is Sunday, 7 is Saturday.
    public var days: Set<Int>
    /// Minutes after midnight. `end` runs past 1440 for a shift that ends the next day.
    public var start: Int
    public var end: Int
    /// Runa may offer times during work too: you work from home, or the job has room.
    public var fitsThingsIn: Bool

    public init(days: Set<Int> = [2, 3, 4, 5, 6], start: Int = 9 * 60, end: Int = 17 * 60, fitsThingsIn: Bool = false) {
        self.days = days
        self.start = start
        self.end = max(end, start)
        self.fitsThingsIn = fitsThingsIn
    }

    /// The work Runa keeps clear on a day: all of it, or none if you fit things in there.
    public func keptClear(on day: Date, calendar: Calendar) -> [DateInterval] {
        fitsThingsIn ? [] : times(on: day, calendar: calendar)
    }

    /// The work that falls in a day, morning part of last night's shift included.
    public func times(on day: Date, calendar: Calendar) -> [DateInterval] {
        let midnight = calendar.startOfDay(for: day)
        return [-1, 0].compactMap { offset -> DateInterval? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: midnight),
                  let shift = shift(from: date, calendar: calendar), shift.end > midnight else { return nil }
            return DateInterval(start: max(shift.start, midnight), end: shift.end)
        }
    }

    /// The shift that starts on a day, whole.
    func shift(from day: Date, calendar: Calendar) -> DateInterval? {
        guard days.contains(calendar.component(.weekday, from: day)),
              let from = Self.clock(start, on: day, calendar: calendar),
              let to = Self.clock(end, on: day, calendar: calendar), to > from else { return nil }
        return DateInterval(start: from, end: to)
    }

    /// The clock time, so 9 AM stays 9 AM on the day the clocks change.
    public static func clock(_ minutes: Int, on day: Date, calendar: Calendar) -> Date? {
        guard let date = calendar.date(byAdding: .day, value: minutes / 1440, to: calendar.startOfDay(for: day)) else { return nil }
        return calendar.date(bySettingHour: minutes % 1440 / 60, minute: minutes % 60, second: 0, of: date)
    }

    // Saved as a plain dictionary, so it goes to iCloud with the other settings.
    public var saved: [String: [Int]] {
        var saved = ["days": days.sorted(), "hours": [start, end]]
        if fitsThingsIn { saved["during"] = [1] }
        return saved
    }

    /// Switched off, said out loud: a missing value would be filled back in from another
    /// device that still has the hours.
    public static let off: [String: [Int]] = ["days": [], "hours": []]

    public init?(saved: [String: [Int]]?) {
        guard let saved, let days = saved["days"], let hours = saved["hours"], hours.count == 2, hours[1] > hours[0] else { return nil }
        self.init(days: Set(days.filter { (1...7).contains($0) }), start: hours[0], end: hours[1],
                  fitsThingsIn: saved["during"] == [1])
    }

    /// What's left of `free` outside `times`, in pieces of at least `minimum`.
    public static func outside(_ times: [DateInterval], _ free: [DateInterval], minimum: TimeInterval = 30 * 60) -> [DateInterval] {
        times.reduce(free) { pieces, busy in
            pieces.flatMap { piece -> [DateInterval] in
                guard busy.end > piece.start, busy.start < piece.end else { return [piece] }
                return [(piece.start, busy.start), (busy.end, piece.end)].compactMap { $1 > $0 ? DateInterval(start: $0, end: $1) : nil }
            }
        }.filter { $0.duration >= minimum }
    }
}
