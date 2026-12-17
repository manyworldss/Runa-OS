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

    /// Something booked, with no name: enough to draw the day, nothing to read.
    struct Block: Codable, Equatable {
        var start: Date
        var end: Date
        /// You've said this kind of event is hard: drawn heavier, as in the app.
        var hard: Bool
        /// A to-do you've planned (Runa's focus block, not yet done): in the accent.
        var plan: Bool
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
        /// Your day start to your day end (stretched to fit an early or late event) and
        /// what's booked in it, for drawing the day. Nil in a snapshot from before
        /// build 17, until the app next opens.
        var window: Interval?
        var blocks: [Block]?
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

    /// Where a time sits on a 24-hour dial: 0 at midnight, 0.5 at noon, 1 at the next
    /// midnight. The widget's ring, like the app's, puts noon at the top.
    static func dial(_ time: Date, day: Date, calendar: Calendar = .current) -> Double {
        let midnight = calendar.startOfDay(for: day)
        return min(max(time.timeIntervalSince(midnight) / 86_400, 0), 1)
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
                let window = Interval(start: day.addingTimeInterval(8 * 3600), end: day.addingTimeInterval(22 * 3600))
                let blocks = sampleBlocks(on: day, offset: offset)
                return Day(
                    date: day,
                    level: minutes >= 400 ? "heavy" : minutes >= 240 ? "steady" : "light",
                    bookedMinutes: minutes,
                    todoMinutes: offset < 2 ? 45 : 0,
                    percent: minutes * 100 / 900,
                    eventCount: minutes / 60,
                    // Every gap the drawing shows as open, as the app would send, so the
                    // gallery's tint, words and "Free left" agree with its blocks.
                    free: sampleFree(blocks, in: window),
                    line: offset == 0 ? "3h with no break from 9 AM" : nil,
                    window: window,
                    blocks: blocks
                )
            },
            weekLine: "1.3× your usual week",
            topInsight: "A heavier week than usual",
            openTodos: 2
        )
    }

    /// A made-up day for the gallery: lecture, seminar, a hard lab, a planned to-do,
    /// the gym; lighter later in the week.
    private static func sampleBlocks(on day: Date, offset: Int) -> [Block] {
        func block(_ from: Double, _ to: Double, hard: Bool = false, plan: Bool = false) -> Block {
            Block(start: day.addingTimeInterval(from * 3600), end: day.addingTimeInterval(to * 3600), hard: hard, plan: plan)
        }
        let full = [block(9, 10.5), block(10.75, 12), block(13, 15, hard: true), block(16.5, 18, plan: true), block(18.5, 19.5)]
        let light = [block(10, 11.5), block(14, 15)]
        return offset == 5 ? [block(11, 12)] : offset == 6 ? [] : offset % 2 == 0 ? full : light
    }

    /// The gaps of 30 minutes or more between a made-up day's blocks.
    private static func sampleFree(_ blocks: [Block], in window: Interval) -> [Interval] {
        var free: [Interval] = []
        var cursor = window.start
        for block in blocks.sorted(by: { $0.start < $1.start }) {
            if block.start.timeIntervalSince(cursor) >= 30 * 60 { free.append(Interval(start: cursor, end: block.start)) }
            cursor = max(cursor, block.end)
        }
        if window.end.timeIntervalSince(cursor) >= 30 * 60 { free.append(Interval(start: cursor, end: window.end)) }
        return free
    }
}

extension RunaSnapshot.Day {
    /// The day window, or 8 AM to 10 PM if the snapshot is too old to have one.
    func window(calendar: Calendar = .current) -> RunaSnapshot.Interval {
        if let window, window.end > window.start { return window }
        let midnight = calendar.startOfDay(for: date)
        return RunaSnapshot.Interval(start: midnight.addingTimeInterval(8 * 3600), end: midnight.addingTimeInterval(22 * 3600))
    }

    /// Where a time falls across the day window: 0 at its start, 1 at its end.
    func position(of time: Date, calendar: Calendar = .current) -> Double {
        let window = window(calendar: calendar)
        let span = max(window.end.timeIntervalSince(window.start), 60)
        return min(max(time.timeIntervalSince(window.start) / span, 0), 1)
    }

    /// The open time still ahead of `date`: the rest of each free stretch, while half an
    /// hour or more of it remains (as the app counts it). The widget tints exactly these,
    /// so the drawing and the "Free left" number agree, as on the app's Arc.
    func openAhead(after date: Date) -> [RunaSnapshot.Interval] {
        free.compactMap { stretch in
            let start = max(stretch.start, date)
            return stretch.end.timeIntervalSince(start) >= 30 * 60 ? RunaSnapshot.Interval(start: start, end: stretch.end) : nil
        }
    }

    /// Free time left from `date`, in minutes: the open time ahead, added up.
    func freeMinutes(after date: Date) -> Int {
        Int(openAhead(after: date).reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) } / 60)
    }
}
