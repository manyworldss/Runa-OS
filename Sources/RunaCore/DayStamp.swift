import Foundation

/// How a to-do's day is saved, so "by Friday" is still Friday in another time zone.
///
/// A day used to be saved as its midnight. Midnight on Friday in New York is 9 PM on
/// Thursday in Los Angeles, so landing there turned "by Friday" into "by Thursday"
/// (found on the test phone, Dec 23). Now the date itself is saved, as noon in one fixed
/// time zone, with 12 seconds on it to tell it from a real time of day. No time zone is
/// off by part of a minute, so the 12 seconds survive any trip.
public enum DayStamp {
    static let mark = 12

    /// What to save: a plain day (its midnight) as its date; a real time as it is.
    public static func saved(_ due: Date, calendar: Calendar) -> Date {
        guard due == calendar.startOfDay(for: due) else { return due }
        var date = gregorian(calendar.timeZone).dateComponents([.year, .month, .day], from: due)
        date.hour = 12
        date.second = mark
        return gregorian(fixed).date(from: date) ?? due
    }

    /// The day again, at midnight wherever the phone is now.
    public static func read(_ saved: Date, calendar: Calendar) -> Date {
        let there = gregorian(fixed)
        let parts = there.dateComponents([.year, .month, .day, .hour, .minute, .second], from: saved)
        guard parts.hour == 12, parts.minute == 0, parts.second == mark else { return saved }
        let noon = DateComponents(year: parts.year, month: parts.month, day: parts.day, hour: 12)
        // From noon, not midnight: where clocks change at midnight, that day starts at 1 AM.
        return gregorian(calendar.timeZone).date(from: noon).map { calendar.startOfDay(for: $0) } ?? saved
    }

    private static let fixed = TimeZone(secondsFromGMT: 0)!

    private static func gregorian(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }
}
