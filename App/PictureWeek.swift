#if DEBUG && targetEnvironment(simulator)
import Foundation

/// `-RunaPictures YES`: a made-up week for the pictures on GitHub, kept in memory only. Its own
/// calendar, to-dos, clock and answers, so the test phone's stay as they are and every build's
/// pictures show the same week (Tools/Pictures). Nobody's real plans are in it.
///
/// `-RunaNow "2027-01-12 09:41"` says when it is; without it, a Tuesday morning.
/// Debug builds in the simulator only: none of this is in the app you install.
enum PictureWeek {
    static let isOn = UserDefaults.standard.bool(forKey: "RunaPictures")

    /// How far the pretend clock is from the real one.
    static let shift: TimeInterval = {
        guard isOn else { return 0 }
        let reader = DateFormatter()
        reader.locale = Locale(identifier: "en_US_POSIX")
        reader.dateFormat = "yyyy-MM-dd HH:mm"
        let start = UserDefaults.standard.string(forKey: "RunaNow").flatMap(reader.date) ?? reader.date(from: "2027-01-12 09:41")
        return start?.timeIntervalSince(Date(timeIntervalSinceNow: 0)) ?? 0
    }()

    /// The Monday the week starts on, whatever `-RunaNow` says.
    private static let monday = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 11)) ?? Date()

    private static func day(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: monday) ?? monday }

    /// Someone with a job, a class and people they care about.
    static let events: [(title: String, start: Date, end: Date, allDay: Bool)] = {
        let timed: [(Int, Double, Double, String)] = [
            (0, 9, 10, "Team standup"), (0, 13, 15, "Design review"), (0, 17.5, 19, "Stats class"),
            (1, 11, 12, "Team standup"), (1, 12.5, 13.5, "Lunch with Sam"), (1, 14, 15.5, "Design review"),
            (1, 17.5, 19, "Stats class"),
            (2, 10, 12, "Research sessions"), (2, 13, 14, "Team standup"), (2, 14.5, 16, "Planning"),
            (2, 18, 19.5, "Study group"),
            (3, 10, 11, "Team standup"), (3, 13, 14.5, "Project check-in"),
            (4, 9, 11, "Stats midterm"), (4, 12, 13, "Team lunch"), (4, 13.5, 17.5, "Release day"),
            (4, 19, 21, "Dinner with Priya"),
            (5, 11, 13, "Brunch with Maya"),
            (7, 9, 10, "Team standup"), (7, 11, 12, "Coffee with Priya"), (7, 14, 15, "Design review"),
            (8, 10, 11, "Team standup"), (8, 15, 16, "Project check-in"),
            (11, 18, 20.5, "Flight to Chicago"), (14, 15, 17.5, "Flight home"),
        ]
        return timed.filter { keeping == nil || $0.3 != "Stats midterm" }.map { entry in
            (title: entry.3, start: day(entry.0).addingTimeInterval(entry.1 * 3600), end: day(entry.0).addingTimeInterval(entry.2 * 3600), allDay: false)
        } + (isLight ? [] : [(title: "Maya's birthday", start: day(5), end: day(6), allDay: true)])
            // Far enough off that flights and a place to stay aren't booked yet.
            + [(title: "Design conference, Austin", start: day(37), end: day(40), allDay: true)] + holidays
    }()

    /// `-RunaHolidays YES`: one holiday, from four calendars that each spell it their own way.
    private static let holidays: [(title: String, start: Date, end: Date, allDay: Bool)] =
        UserDefaults.standard.bool(forKey: "RunaHolidays")
            ? ["Martin Luther King Jr. Day", "Martin Luther King, Jr. Day (Regional Holiday)", "MLK Day", "Martin Luther King Day"].enumerated().map { index, title in
                (title: title, start: day(7), end: index % 2 == 0 ? day(8) : day(8).addingTimeInterval(-1), allDay: true)
            } : []

    /// `-RunaKeeping room|went|asks|none`: painting, to make time for. Its evening is free, or it had a
    /// time on Wednesday that went by, or it hasn't fit in a long while. Nothing else is on the
    /// list, since anything with a day goes first. `none` is the full week without the midterm, to add it to.
    private static let keeping = UserDefaults.standard.string(forKey: "RunaKeeping")
    private static let isLight = keeping != nil && keeping != "none"

    @MainActor private static func keep(_ model: RunaModel, _ how: String) {
        var kept = MakeTime(since: day(-60), calendar: .current)
        for past in how == "asks" ? [-39, -46] : [-4, -11, -18] { kept.note(day(past), calendar: .current) }
        guard let todo = model.startMakingTime(QuickAdd(name: "Painting", makeTime: kept)), how == "went" else { return }
        _ = model.place(todo, at: DateInterval(start: day(2).addingTimeInterval(20 * 3600), duration: 3600))
    }

    @MainActor static func fill(_ model: RunaModel) {
        guard model.todos.isEmpty else { return }
        if let keeping, isLight {
            keep(model, keeping)
            model.recentTodo = nil
            return model.clearReceipt()
        }
        if keeping == nil { model.addTodo(name: "Study for the stats midterm", due: day(3)) }
        model.addTodo(name: "Groceries", due: day(2))
        model.addTodo(name: "Return the library books", due: day(4))
        model.addTodo(name: "Renew my passport", due: day(8))
        if let call = model.addTodo(name: "Call the bank", due: day(1)) {
            _ = model.place(call, at: DateInterval(start: day(1).addingTimeInterval(16 * 3600), duration: 1800))
        }
        model.recentTodo = nil
        model.clearReceipt()
    }
}

// What the clock says, for everything in Runa that asks. The same as always unless a picture
// is being taken.
extension Date {
    init() { self = Date(timeIntervalSinceNow: PictureWeek.shift) }
}

extension Calendar {
    func isDateInToday(_ date: Date) -> Bool { isDate(date, inSameDayAs: Date()) }

    func isDateInTomorrow(_ date: Date) -> Bool {
        self.date(byAdding: .day, value: 1, to: Date()).map { isDate(date, inSameDayAs: $0) } ?? false
    }
}
#endif
