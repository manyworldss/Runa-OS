import Foundation

/// What the widgets show, written by the app and read by the widget extension.
///
/// Widgets can't run Runa's load maths or read its database, so each time the app
/// works out the week it saves this small summary to the shared App Group, and the
/// widget only displays it. Plain values only, no RunaCore types, so this one file
/// can be compiled into both targets.
///
/// Nothing private goes in here: private appointments are never named in Runa, so
/// they can't be named on the Lock Screen either. Event and to-do names can appear
/// in `line`, which is why the widget marks that text as privacy-sensitive.
struct RunaSnapshot: Codable, Equatable {
    struct Interval: Codable, Equatable {
        var start: Date
        var end: Date
    }

    struct Day: Codable, Equatable {
        /// Start of the day.
        var date: Date
        /// light, steady or heavy.
        var level: String
        /// The whole day, not just what's left of it, so the widget stays right all day.
        var bookedMinutes: Int
        var todoMinutes: Int
        /// Time required ÷ time available, as a percentage.
        var percent: Int
        var eventCount: Int
        /// Free stretches of 30 minutes or more; the widget shows the next one.
        var free: [Interval]
        /// The one thing worth knowing about this day, if anything.
        var line: String?
    }

    var generatedAt: Date
    /// From this hour the widget shows tomorrow, like the card in the app.
    var eveningHour: Int
    /// Today and the next 6 days.
    var days: [Day]
    /// "1.3× your usual week" or "18h booked over 7 days".
    var weekLine: String
    /// The top insight of the week, if any.
    var topInsight: String?
    var openTodos: Int

    static let appGroup = "group.com.runaOS.Runa"
    static let key = "runaSnapshot"
    static let widgetKind = "RunaDay"

    static func load() -> RunaSnapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(RunaSnapshot.self, from: data)
    }

    /// Saves it. Returns true if it changed, so the app only asks the widget to
    /// reload when there's something new to show.
    @discardableResult
    func save() -> Bool {
        guard let defaults = UserDefaults(suiteName: Self.appGroup) else { return false }
        // Unchanged apart from the time: skip, but still refresh the time hourly so
        // the widget's "updated" note stays honest.
        if var old = Self.load(), generatedAt.timeIntervalSince(old.generatedAt) < 3600 {
            old.generatedAt = generatedAt
            if old == self { return false }
        }
        guard let data = try? JSONEncoder().encode(self) else { return false }
        defaults.set(data, forKey: Self.key)
        return true
    }

    /// The day the widget should show at `date`: today, or tomorrow from the evening hour.
    func focusDay(at date: Date, calendar: Calendar = .current) -> (title: String, day: Day)? {
        let evening = calendar.component(.hour, from: date) >= eveningHour
        let target = evening ? (calendar.date(byAdding: .day, value: 1, to: date) ?? date) : date
        guard let day = days.first(where: { calendar.isDate($0.date, inSameDayAs: target) }) else { return nil }
        return (evening ? "Tomorrow" : "Today", day)
    }

    /// The next free stretch of 30 minutes or more on that day, from `date` on.
    func nextFree(on day: Day, after date: Date) -> Interval? {
        day.free
            .map { Interval(start: max($0.start, date), end: $0.end) }
            .first { $0.end.timeIntervalSince($0.start) >= 30 * 60 }
    }

    /// For the widget gallery and previews. Clearly made up.
    static var sample: RunaSnapshot {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let booked = [330, 240, 420, 180, 300, 60, 0]
        return RunaSnapshot(
            generatedAt: Date(),
            eveningHour: 19,
            days: (0..<7).map { offset in
                let day = calendar.date(byAdding: .day, value: offset, to: today) ?? today
                let minutes = booked[offset]
                return Day(
                    date: day,
                    level: minutes >= 400 ? "heavy" : minutes >= 240 ? "steady" : "light",
                    bookedMinutes: minutes,
                    todoMinutes: offset < 2 ? 45 : 0,
                    percent: minutes * 100 / 900,
                    eventCount: minutes / 60,
                    free: [Interval(start: day.addingTimeInterval(14 * 3600), end: day.addingTimeInterval(16 * 3600))],
                    line: offset == 0 ? "3h with no break from 10:00" : nil
                )
            },
            weekLine: "1.3× your usual week",
            topInsight: "A heavier week than usual",
            openTodos: 2
        )
    }
}
