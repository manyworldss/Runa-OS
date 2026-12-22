import Foundation

/// The hours after a night up, which Runa leaves alone so you can sleep.
///
/// Dec 21, from the audit of whole weeks: off a night shift at 7 AM, a shift worker was
/// offered a to-do at 9. The calendar showed an open morning, and nobody writes down
/// that they'll be asleep.
///
/// Eight hours from when the night ends: about one to get home and to bed, and the seven
/// or more adults are advised to get (Watson et al., 2015). Night work already cuts sleep
/// short (Pilcher, Lambert & Huffcutt, 2000), and a to-do offered in the middle of it
/// won't help. The eight hours, and what counts as a night below, are our choices.
///
/// It's time Runa never offers, and nothing else: it isn't load, no sentence says you
/// were asleep, and any time you pick yourself is yours to use.
public enum NightRest {
    public static let length: TimeInterval = 8 * 3600
    /// A night: at least this much of 10 PM to 6 AM taken up.
    static let shortest: TimeInterval = 4 * 3600
    /// Longer than this is a trip or a visit, not a night up.
    static let longest: TimeInterval = 14 * 3600

    /// Overnight, and you're likely asleep in it, or it only keeps other people out.
    static let restful: Set<String> = [
        "sleep", "sleeping", "asleep", "bed", "bedtime", "nap", "rest", "resting", "quiet", "downtime",
        "off", "oncall", "standby", "hotel", "airbnb", "stay", "sleepover", "camping", "camp",
        "busy", "blocked", "block", "hold", "unavailable", "dnd", "ooo",
    ]
    static let restfulPhrases = ["on call", "do not disturb", "not available", "no meetings", "out of office", "wind down"]

    /// The time to leave alone after each night in `items`, and after each overnight shift
    /// in your work hours on `days`. In order, overlaps merged.
    public static func times(after items: [CalendarItem], work: WorkHours? = nil, days: [Date] = [], calendar: Calendar) -> [DateInterval] {
        let nights = items.filter { isNight($0, calendar: calendar) }
        // The same thing every night, with never a night off (Runa looks at eight), is how
        // somebody sleeps, or a block that keeps meetings out. Seven nights on is a real rota.
        let often = Dictionary(grouping: nights, by: \.kindKey)
            .filter { Set($0.value.map { calendar.startOfDay(for: $0.start) }).count >= 8 }
        let ends = nights.filter { often[$0.kindKey] == nil }.map(\.end)
        let shifts = days.flatMap { work?.shift(from: $0, calendar: calendar).map { [$0] } ?? [] }
            .filter { covers($0, calendar: calendar) }.map(\.end)
        return DayForecast.merged((ends + shifts).map { DateInterval(start: $0, duration: length) })
    }

    static func isNight(_ item: CalendarItem, calendar: Calendar) -> Bool {
        guard !item.isAllDay, !item.isMedicine, item.end > item.start,
              item.end.timeIntervalSince(item.start) <= longest,
              covers(DateInterval(start: item.start, end: item.end), calendar: calendar) else { return false }
        let words = item.kindKey.split(separator: " ").map(String.init)
        let title = words.joined(separator: " ")
        return !words.contains { restful.contains($0) } && !restfulPhrases.contains { title.contains($0) }
    }

    /// Whether it takes up four hours or more of a night, 10 PM to 6 AM.
    static func covers(_ time: DateInterval, calendar: Calendar) -> Bool {
        [-1, 0].contains { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: time.start)),
                  let from = WorkHours.clock(22 * 60, on: day, calendar: calendar),
                  let to = WorkHours.clock(30 * 60, on: day, calendar: calendar) else { return false }
            return min(time.end, to).timeIntervalSince(max(time.start, from)) >= shortest
        }
    }
}
