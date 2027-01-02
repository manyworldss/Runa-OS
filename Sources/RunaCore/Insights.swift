import Foundation

/// One thing worth knowing about the days ahead, with the numbers behind it.
public struct Insight: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable {
        case heavierWeek, lighterWeek, deadlineNoTime, deadlineBestTime
        case heavyStreak, noBreak, noFocusTime, shortNight, busiestDay
        case todoCrunch, todoBestTime

        /// The Setup group that switches this kind on or off.
        public var group: String {
            switch self {
            case .heavierWeek, .lighterWeek: return "week"
            case .deadlineNoTime, .deadlineBestTime: return "deadlines"
            case .heavyStreak: return "streaks"
            case .noBreak, .noFocusTime: return "breaks"
            case .shortNight: return "nights"
            case .busiestDay: return "busiest"
            case .todoCrunch, .todoBestTime: return "todos"
            }
        }
    }

    public let kind: Kind
    /// The day it's about, if it's about one day.
    public let day: Date?
    /// One short line, the point first.
    public let title: String
    /// The numbers behind it, so it can be checked.
    public let detail: String
    /// 0–1: how much it matters. Only the top few are shown.
    public let priority: Double
    /// Free stretches Runa suggests blocking for this, best first (up to 3, on
    /// different days where possible), and what to call the block. You pick one:
    /// Runa does the legwork, the decision stays yours.
    public let options: [DateInterval]
    public let blockTitle: String?
    /// The first suggestion, if any.
    public var block: DateInterval? { options.first }

    public init(kind: Kind, day: Date?, title: String, detail: String, priority: Double,
                options: [DateInterval] = [], blockTitle: String? = nil) {
        self.kind = kind
        self.day = day
        self.title = title
        self.detail = detail
        self.priority = priority
        self.options = options
        self.blockTitle = blockTitle
    }

    /// What people can switch off in Setup, in plain words.
    public static let groups: [(id: String, title: String)] = [
        ("week", "Your week vs. your usual"),
        ("todos", "Your to-dos"),
        ("deadlines", "Deadlines"),
        ("streaks", "Heavy days in a row"),
        ("breaks", "No breaks"),
        ("nights", "Short nights"),
        ("busiest", "Busiest day"),
        ("pack", "Packing for trips"),
        ("gift", "Gifts for birthdays"),
        ("prepare", "Getting ready for interviews"),
        ("idea", "Things you might not have thought of"),
    ]

    /// Stable across refreshes (the wording can change, "tomorrow" becomes "today"),
    /// and distinct for two deadlines on one day: what "Got it" remembers.
    public var id: String { "\(kind.rawValue)|\(day.map { Int($0.timeIntervalSince1970) } ?? 0)|\(blockTitle ?? "")" }
}

/// Finds patterns in the calendar that a person would want to know about ahead of time.
///
/// Every rule is plain and testable, and every insight carries its numbers. Rules, not a
/// language model: an insight about someone's week has to be true, and a rule can't
/// invent a meeting. Comparisons are against the person's own past weeks, read from the
/// same calendar, so Runa has a baseline on day one without anything logged.
///
/// Grounding (see Docs/Reference.md for full references):
/// - Heavier week than your own usual: personal baselines beat general norms because
///   people adapt to their typical load.
/// - Heavy days in a row: recovery between demanding periods matters (effort–recovery
///   model; Meijman & Mulder, 1998).
/// - Long stretches with no break: switching and sustained demand build up strain
///   (Mark, Gudith & Klocke, 2008). Breaks between meetings reduce it.
/// - No time for focus before a deadline: the planning fallacy (Buehler, Griffin & Ross,
///   1994); anticipating the crunch is the point of Runa.
/// The thresholds (25% heavier, 3 hours without a break, …) are our choices.
public enum Insights {
    public struct Window: Equatable, Sendable {
        public var dayStartHour: Int
        public var dayEndHour: Int
        /// Your work hours, if you've set them: Runa offers nothing in them, unless you
        /// fit things in there.
        public var work: WorkHours?
        /// The hours after each night up (`NightRest`), which it never offers.
        public var rest: [DateInterval]
        public init(dayStartHour: Int, dayEndHour: Int, work: WorkHours? = nil, rest: [DateInterval] = []) {
            self.dayStartHour = dayStartHour
            self.dayEndHour = dayEndHour
            self.work = work
            self.rest = rest
        }
    }

    /// The next 7 days at a glance, and how they compare with the person's usual week.
    public struct Week: Equatable, Sendable {
        public let days: [DayForecast]
        public let itemsByDay: [[CalendarItem]]
        /// Booked hours over the next 7 days (from now).
        public let upcomingHours: Double
        /// Your usual week: the middle of your last 4 weeks' booked hours, once at least 3
        /// of them had time booked (`usualWeek`). Nil until then: no claim without history.
        public let usualHours: Double?
        /// Booked hours in each of the last 4 weeks, oldest first: the numbers behind
        /// "usual", shown when Runa compares.
        public var pastWeeks: [Double] = []
        /// How much of a full week the next 7 days still hold: 1 before your day starts,
        /// about 0.86 late in the evening (the rest of today plus 6 days). The comparison
        /// scales your usual by it, so a week isn't "lighter" just because today is over.
        public var coverage: Double = 1
        /// Booked hours on days 4 to 7 (the far end of the week).
        public var laterHours: Double = 0
        /// The hours of your day it was read with, for which times are worth offering
        /// (`PlanTime`).
        public var window: Window? = nil

        /// Whether the far end of the week looks planned yet: at least a third of what
        /// those 4 days usually hold. Calendars fill in as days come closer, so an empty
        /// end of the week usually means "not planned yet", not "free"; a week isn't
        /// called lighter on that alone. (Recurring classes and shifts are on the
        /// calendar weeks ahead, so a real lighter week still shows.)
        public var laterLooksPlanned: Bool {
            guard let usual = usualHours else { return false }
            return laterHours >= usual * 4 / 7 / 3
        }
        /// Free stretches of an hour or more, one per day at most (the longest).
        public let focusDays: Int
        /// Open to-dos, as passed in.
        public let todos: [Todo]
        /// Hours of to-do work landing in the next 7 days, weighted by difficulty.
        public var todoHours: Double { days.reduce(0) { $0 + Double($1.todoMinutes) } / 60 }

        /// Upcoming ÷ usual (for the part of the week still ahead), e.g. 1.3 for a week
        /// 30% heavier than usual.
        public var change: Double? {
            guard let usual = usualHours, usual > 0 else { return nil }
            return upcomingHours / (usual * max(coverage, 0.5))
        }
    }

    /// A week is "heavier" from 25% over your usual and "lighter" from 30% under: our
    /// choices, used by every screen that compares.
    public static let heavierFrom = 1.25
    public static let lighterFrom = 0.7

    /// Your usual week from the last 4: each week's booked hours, oldest first, and the
    /// middle of them (the median, so one exam week or one holiday doesn't move it).
    /// Nil unless at least 3 of the 4 weeks had 2 hours or more booked, and the usual is
    /// 3 hours or more: a calendar you only started using, or barely use, isn't a baseline.
    public static func usualWeek(_ past: [CalendarItem], today: Date, window: Window, calendar: Calendar) -> (weeks: [Double], usual: Double?) {
        let weeks: [Double] = (1...4).reversed().map { back in
            guard let start = calendar.date(byAdding: .day, value: -7 * back, to: today),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return 0 }
            return bookedHours(past.filter { !$0.isAllDay && $0.start >= start && $0.start < end }, window: window, calendar: calendar)
        }
        guard weeks.filter({ $0 >= 2 }).count >= 3 else { return (weeks, nil) }
        let sorted = weeks.sorted()
        let median = (sorted[1] + sorted[2]) / 2
        return (weeks, median >= 3 ? median : nil)
    }

    /// The share of a full week from now to the end of the 7th day: the rest of today's
    /// waking hours plus 6 whole days, over 7 whole days.
    static func coverage(now: Date, window: Window, calendar: Calendar) -> Double {
        let today = calendar.startOfDay(for: now)
        let length = Double(max(1, window.dayEndHour - window.dayStartHour)) * 3600
        guard let start = calendar.date(byAdding: .hour, value: window.dayStartHour, to: today) else { return 1 }
        let left = min(length, max(0, start.addingTimeInterval(length).timeIntervalSince(max(now, start))))
        return (left + 6 * length) / (7 * length)
    }

    /// - Parameters:
    ///   - upcoming: events from now through the next 7 days.
    ///   - past: events from the previous 28 days, for the person's usual week.
    ///   - planned: to-dos that already have a time, further ahead than this week too.
    public static func week(
        upcoming: [CalendarItem],
        past: [CalendarItem],
        now: Date,
        window: Window,
        profile: LoadProfile = .general,
        todos: [Todo] = [],
        planned later: Set<String> = [],
        calendar: Calendar
    ) -> Week {
        let today = calendar.startOfDay(for: now)
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        // With a day that ends after midnight (up to 2 AM), an event at 12:30 AM belongs
        // to the evening before, not to the next morning.
        let lateShift = TimeInterval(max(0, window.dayEndHour - 24) * 3600)
        let byDay = days.map { day in
            upcoming.filter { calendar.isDate($0.start.addingTimeInterval(-lateShift), inSameDayAs: day) && !$0.isAllDay }
        }
        let planned = Todo.planned(in: upcoming).union(later)
        let forecasts = zip(days, byDay).map { day, items in
            DayForecast.make(
                day: day, items: items, records: [],
                dayStartHour: window.dayStartHour, dayEndHour: window.dayEndHour,
                notBefore: calendar.isDate(day, inSameDayAs: now) ? now : nil,
                profile: profile,
                todoMinutes: TodoLoad.minutes(on: day, todos: todos, planned: planned, now: now, calendar: calendar),
                work: window.work?.times(on: day, calendar: calendar) ?? [],
                fitsAtWork: window.work?.fitsThingsIn ?? false,
                rest: window.rest,
                calendar: calendar
            )
        }
        // Calendar time only, so it compares fairly with past weeks (which have no to-dos).
        let upcomingHours = forecasts.reduce(0) { $0 + Double($1.bookedMinutes) } / 60
        let usual = usualWeek(past, today: today, window: window, calendar: calendar)
        return Week(
            days: forecasts,
            itemsByDay: byDay,
            upcomingHours: upcomingHours,
            usualHours: usual.usual,
            pastWeeks: usual.weeks,
            coverage: coverage(now: now, window: window, calendar: calendar),
            laterHours: forecasts.dropFirst(3).reduce(0) { $0 + Double($1.bookedMinutes) } / 60,
            window: window,
            focusDays: forecasts.filter { ($0.longestFree?.duration ?? 0) >= 3600 }.count,
            todos: todos.filter { !$0.done }
        )
    }

    public static func find(
        upcoming: [CalendarItem],
        past: [CalendarItem],
        now: Date,
        window: Window,
        profile: LoadProfile = .general,
        todos: [Todo] = [],
        calendar: Calendar,
        limit: Int = 3
    ) -> [Insight] {
        let week = week(upcoming: upcoming, past: past, now: now, window: window, profile: profile, todos: todos, calendar: calendar)
        return find(in: week, upcoming: upcoming, now: now, calendar: calendar, limit: limit)
    }

    public static func find(
        in week: Week,
        upcoming: [CalendarItem],
        now: Date,
        calendar: Calendar,
        limit: Int = 3,
        hidden: Set<String> = [],
        dismissed: Set<String> = [],
        finished: [Todo] = [],
        held: WeekPlan.Held = .init()
    ) -> [Insight] {
        let forecasts = week.days
        let byDay = week.itemsByDay
        let days = forecasts.map(\.day)
        func name(_ day: Date) -> String { dayName(day, now: now, calendar: calendar) }

        var found: [Insight] = []

        // 1. This week against your usual week.
        let upcomingHours = week.upcomingHours
        // Only with weeks of history behind it, and with the weeks it's based on in
        // the detail, so the claim can be checked (a tester, Dec 15: "lighter than
        // usual" with nothing to back it up felt made up). Calendars fill in as days
        // come closer, so the lighter one says "so far".
        if let change = week.change {
            let basis = "Your last 4 weeks: " + week.pastWeeks.map { hours($0) }.joined(separator: ", ") + "."
            if change >= heavierFrom {
                found.append(Insight(
                    kind: .heavierWeek, day: nil,
                    title: "A heavier week than usual",
                    detail: "\(hours(upcomingHours)) booked over the next 7 days. \(basis)",
                    priority: min(0.9, 0.55 + (change - heavierFrom) * 0.5)
                ))
            } else if change <= lighterFrom, week.laterLooksPlanned {
                found.append(Insight(
                    kind: .lighterWeek, day: nil,
                    title: "A lighter week than usual",
                    detail: "\(hours(upcomingHours)) booked so far over the next 7 days. \(basis)",
                    priority: 0.3
                ))
            }
        }

        // 2. Deadlines: is there time before them? Each one stops being worth knowing
        // once you've acted on it: a to-do for it (finished, or open and covered by
        // the to-do rules below), or time already blocked for it.
        let booked = Set(upcoming.map(\.title))
        let deadlines = upcoming
            .filter { $0.looksLikeDeadline && $0.start > now }
            .filter { deadline in
                // Finished: done. Open with a due date: the to-do rules speak for it.
                !finished.contains { covers($0, deadline: deadline, calendar: calendar) }
                    && !week.todos.contains { $0.due != nil && covers($0, deadline: deadline, calendar: calendar) }
            }
            .filter { !booked.contains(Todo.blockTitle(for: deadlineName($0.title))) }
        for deadline in deadlines.prefix(2) {
            let before = forecasts.filter { $0.day < calendar.startOfDay(for: deadline.start) || calendar.isDate($0.day, inSameDayAs: deadline.start) }
            // Each day's longest free stretch, cut off at the deadline. Uncut, a day free
            // 10 AM–11 PM with "Problem set due" at 5 PM had "no free hour before it".
            func longest(_ free: (DayForecast) -> [DateInterval]) -> [DateInterval] {
                before.compactMap { day -> DateInterval? in
                    free(day).compactMap { block -> DateInterval? in
                        let end = min(block.end, deadline.start)
                        return end.timeIntervalSince(block.start) >= 60 * 60 ? DateInterval(start: block.start, end: end) : nil
                    }.max { $0.duration < $1.duration }
                }
            }
            let blocks = longest(\.freeBlocks)
            // The times to pick from keep off what's meant for something else, if that leaves any.
            let clear = longest { WorkHours.outside(held.except(nil), $0.freeBlocks) }
            let dayText = name(calendar.startOfDay(for: deadline.start))
            // "“Lab report” by Thursday", not "“Lab report due” Thursday"; an exam keeps its name.
            let named = deadlineName(deadline.title)
            let heading = named == deadline.title || dayText == "today" ? "“\(named)” \(dayText)" : "“\(named)” by \(dayText)"
            if let best = blocks.max(by: { $0.duration < $1.duration }) {
                // Up to three times to work on it, longest first, two hours at most each.
                let options = (clear.isEmpty ? blocks : clear).sorted { $0.duration > $1.duration }.prefix(3)
                    .map { DateInterval(start: $0.start, duration: min($0.duration, 2 * 3600)) }
                found.append(Insight(
                    kind: .deadlineBestTime, day: calendar.startOfDay(for: deadline.start),
                    title: heading,
                    // "Your best open time: Wednesday 8 AM–11 PM" read as a 15-hour block.
                    detail: "Most free time before it: \(name(calendar.startOfDay(for: best.start))), \(Formats.range(best.start, best.end, calendar: calendar)).",
                    priority: 0.6,
                    options: Array(options),
                    blockTitle: deadlineName(deadline.title)
                ))
            } else {
                found.append(Insight(
                    kind: .deadlineNoTime, day: calendar.startOfDay(for: deadline.start),
                    title: "\(heading), and no free hour before it",
                    detail: "The gaps until then are all under an hour.",
                    priority: 0.85,
                    blockTitle: deadlineName(deadline.title)
                ))
            }
        }

        // 3. Heavy days in a row.
        var run: [DayForecast] = []
        var longestRun: [DayForecast] = []
        for forecast in forecasts {
            if forecast.level == .heavy { run.append(forecast) } else { run = [] }
            if run.count > longestRun.count { longestRun = run }
        }
        if longestRun.count >= 3, let first = longestRun.first, let last = longestRun.last {
            let after = forecasts.first { $0.day > last.day && $0.level == .light }
            let recovery = after.map { "\(name($0.day).capitalizedFirst) looks light: a good day to recover." } ?? ""
            found.append(Insight(
                kind: .heavyStreak, day: first.day,
                title: "\(longestRun.count) heavy days in a row, \(name(first.day)) to \(name(last.day))",
                detail: recovery,
                priority: 0.7
            ))
        }

        // 4. Long stretches with no break (next 3 days).
        for (index, items) in byDay.prefix(3).enumerated() {
            guard let stretch = longestUnbroken(items, notBefore: index == 0 ? now : nil), stretch.duration >= 3 * 3600 else { continue }
            found.append(Insight(
                kind: .noBreak, day: days[index],
                title: "\(name(days[index]).capitalizedFirst): \(hours(stretch.duration / 3600)) with no break",
                detail: "Booked straight through \(Formats.range(stretch.start, stretch.end, calendar: calendar)).",
                priority: index == 0 ? 0.65 : 0.55
            ))
            break
        }

        // 5. No hour free for focus in the next 3 days.
        let nextThree = forecasts.prefix(3)
        if nextThree.allSatisfy({ ($0.longestFree?.duration ?? 0) < 60 * 60 }), nextThree.contains(where: { $0.eventCount > 0 }) {
            let open = forecasts.dropFirst(3).first { ($0.longestFree?.duration ?? 0) >= 60 * 60 }
            let when = open.map { " The next open hour is \(name($0.day))." } ?? ""
            found.append(Insight(
                kind: .noFocusTime, day: nil,
                title: "No free hour in the next 3 days",
                detail: "Every gap is under an hour.\(when)",
                priority: 0.6
            ))
        }

        // 6. A short night: late finish, early start.
        for index in 0..<(days.count - 1) {
            guard let lastEnd = byDay[index].map(\.end).max(),
                  let firstStart = byDay[index + 1].map(\.start).min() else { continue }
            let gap = firstStart.timeIntervalSince(lastEnd)
            if gap > 0, gap < 10 * 3600, calendar.component(.hour, from: lastEnd) >= 21 || calendar.isDate(lastEnd, inSameDayAs: days[index + 1]) {
                found.append(Insight(
                    kind: .shortNight, day: days[index],
                    title: "Short turnaround \(index == 0 ? "tonight" : "\(name(days[index])) night")",
                    detail: "Last thing ends \(Formats.time(lastEnd, calendar: calendar)), first thing starts \(Formats.time(firstStart, calendar: calendar)) \(name(days[index + 1])).",
                    priority: 0.5
                ))
                break
            }
        }

        // 7. The busiest day this week, if it's notably busy.
        if let busiest = forecasts.max(by: { $0.eventCount < $1.eventCount }), busiest.eventCount >= 6 {
            found.append(Insight(
                kind: .busiestDay, day: busiest.day,
                title: "\(name(busiest.day).capitalizedFirst) is your busiest day this week",
                detail: "\(busiest.eventCount) events, \(FormatsDuration.string(busiest.requiredMinutes)) booked.",
                priority: 0.4
            ))
        }

        // 8. To-dos: enough time before they're due, and when to do them.
        found += todoInsights(week: week, now: now, calendar: calendar, held: held)

        return Array(found
            .filter { !hidden.contains($0.kind.group) && !dismissed.contains($0.id) }
            .sorted { $0.priority > $1.priority }
            .prefix(limit))
    }

    // MARK: To-dos

    /// Two kinds: "not enough free time before these are due" (the crunch, found early),
    /// and "here's a good free stretch for this one" with a block to protect it.
    /// Only to-dos due within the week Runa can see. Free time counts stretches of 30
    /// minutes or more; anything shorter is hard to use for real work.
    /// Up to `limit` free stretches for a to-do (three by default), days in order, on
    /// different days where possible. With a higher limit (scheduling or moving
    /// something, Dec 17: "it should offer more open times"), a long free stretch also
    /// offers later starts on the hour, up to three per stretch, so a free afternoon
    /// reads as 1, 2 and 3 PM rather than just 1. Before its due day if it has one (on the day itself if it's due today);
    /// any day this week if it doesn't, or if its day has gone by: today first, then the
    /// days after. Until Dec 23 one whose day had gone by was only ever offered today, so
    /// with a few of those Runa said there was no room with the whole week open. Each is as long as the to-do needs, from
    /// 30 minutes up to 2 hours (a first session for anything bigger), starts after now,
    /// and doesn't overlap anything in `avoiding` (slots already picked).
    ///
    /// `minutes` asks for another length: half an hour when that's all there is, or what's
    /// left of a big one.
    ///
    /// The early and late hours `PlanTime` keeps clear are offered only when nothing else
    /// is left before it's due, and the day itself after that. Until Dec 22 they weren't, and Runa said "Not enough free
    /// time before it's due" with Thursday evening free.
    public static func slots(for todo: Todo, in week: Week, now: Date, calendar: Calendar,
                             avoiding: [DateInterval] = [], limit: Int = 3, minutes: Double? = nil) -> [DateInterval] {
        func found(onItsDay: Bool, anyTime: Bool) -> [DateInterval] {
            slots(for: todo, in: week, now: now, calendar: calendar, avoiding: avoiding, limit: limit, minutes: minutes,
                  onItsDay: onItsDay, anyTime: anyTime)
        }
        let today = calendar.startOfDay(for: now)
        if let due = todo.due, calendar.startOfDay(for: due) < today {
            let soonest = found(onItsDay: false, anyTime: false)
            var undated = todo
            undated.due = nil
            let after = slots(for: undated, in: week, now: now, calendar: calendar, avoiding: avoiding, limit: limit, minutes: minutes,
                              onItsDay: false, anyTime: false).filter { calendar.startOfDay(for: $0.start) > today }
            return Array((soonest + after).prefix(limit))
        }
        let good = found(onItsDay: false, anyTime: false)
        guard good.isEmpty, let due = todo.due else { return good }
        let early = found(onItsDay: false, anyTime: true)
        // "By tomorrow" can be done tomorrow. Before it is safer, so that comes first, but with
        // nothing before it the day itself counts (Dec 23: Runa said "no free time" with the
        // whole of the next day open).
        guard early.isEmpty, calendar.startOfDay(for: due) > calendar.startOfDay(for: now) else { return early }
        let that = found(onItsDay: true, anyTime: false)
        return that.isEmpty ? found(onItsDay: true, anyTime: true) : that
    }

    private static func slots(for todo: Todo, in week: Week, now: Date, calendar: Calendar,
                              avoiding: [DateInterval], limit: Int, minutes: Double?, onItsDay: Bool, anyTime: Bool) -> [DateInterval] {
        let today = calendar.startOfDay(for: now)
        let dueDay = todo.due.map { calendar.startOfDay(for: $0) }
        let wanted = max(30, min(minutes ?? todo.blockMinutes, 120)) * 60
        // Within each day, difficulty decides which stretch comes first: a hard to-do
        // gets the roomiest one (room to run over, and not squeezed between things),
        // an easy one the tightest gap that fits, saving long stretches for harder
        // work. Days stay in order. Our rule of thumb, not a finding from a paper.
        let candidates = week.days
            .filter { day in
                guard let dueDay else { return true }
                if onItsDay { return calendar.isDate(day.day, inSameDayAs: dueDay) }
                return dueDay <= today ? calendar.isDate(day.day, inSameDayAs: today) : day.day < dueDay
            }
            .flatMap { day -> [DateInterval] in
                let fitting = worthOffering(day, for: todo, in: week, now: now, calendar: calendar, minimum: wanted, anyTime: anyTime).compactMap { block -> (slot: DateInterval, room: Double)? in
                    // After any time already offered for another to-do, instead of giving
                    // up on the whole stretch: a free day isn't used up by 45 minutes.
                    var start = block.start
                    while let taken = avoiding.first(where: { $0.start < start + wanted && $0.end > start }) {
                        start = max(taken.end, PlanTime.roundedUp(taken.end, to: PlanTime.half))
                    }
                    let room = block.end.timeIntervalSince(start) - wanted
                    guard room >= 0 else { return nil }
                    return (DateInterval(start: start, duration: wanted), room)
                }
                // More starts in the same stretch, only when more times were asked for,
                // so the three-time suggestions stay exactly as they were.
                let later: [(slot: DateInterval, room: Double)] = limit <= 3 ? [] : fitting.flatMap { first in
                    var extra: [(slot: DateInterval, room: Double)] = []
                    let hour = 3600.0
                    var next = (first.slot.start.timeIntervalSinceReferenceDate / hour).rounded(.down) * hour + hour
                    let end = first.slot.start.addingTimeInterval(first.room + wanted)
                    while extra.count < 2 {
                        let start = Date(timeIntervalSinceReferenceDate: next)
                        let slot = DateInterval(start: start, duration: wanted)
                        guard slot.end <= end else { break }
                        if !avoiding.contains(where: { $0.start < slot.end && $0.end > slot.start }) {
                            extra.append((slot, end.timeIntervalSince(slot.end)))
                        }
                        next += hour
                    }
                    return extra
                }
                let ordered: [DateInterval]
                switch todo.difficulty {
                case .hard: ordered = fitting.sorted { $0.room > $1.room }.map(\.slot)
                case .easy: ordered = fitting.sorted { $0.room < $1.room }.map(\.slot)
                case .medium: ordered = fitting.map(\.slot)
                }
                return ordered + later.map(\.slot)
            }
        var options: [DateInterval] = []
        for slot in candidates where options.count < limit {
            guard !options.contains(where: { calendar.isDate($0.start, inSameDayAs: slot.start) }) else { continue }
            options.append(slot)
        }
        // Fewer days free than times wanted: fill up with other stretches on the same days.
        for slot in candidates where options.count < limit && !options.contains(where: { $0.start == slot.start }) {
            options.append(slot)
        }
        // Days in order; within a day keep the difficulty order above (a plain sort by
        // start time would undo it and hand a hard to-do the short gap).
        let dayIndex = { (slot: DateInterval) in calendar.startOfDay(for: slot.start) }
        return options.enumerated()
            .sorted { dayIndex($0.element) != dayIndex($1.element) ? dayIndex($0.element) < dayIndex($1.element) : $0.offset < $1.offset }
            .map(\.element)
    }

    /// The free stretches of a day worth offering for a to-do (`PlanTime`).
    /// `anyTime`: the early and late hours too (see `slots`).
    static func worthOffering(_ day: DayForecast, for todo: Todo, in week: Week, now: Date, calendar: Calendar,
                              minimum: TimeInterval, anyTime: Bool = false) -> [DateInterval] {
        let start = calendar.date(byAdding: .hour, value: week.window?.dayStartHour ?? 0, to: day.day) ?? day.day
        let end = calendar.date(byAdding: .hour, value: week.window?.dayEndHour ?? 24, to: day.day) ?? day.day
        var free = OpenHours.needed(for: todo.name)?.within(day.freeBlocks, on: day.day, calendar: calendar) ?? day.freeBlocks
        if todo.isKept, let kept = todo.makeTime { free = kept.within(free, on: day.day, calendar: calendar) }
        return PlanTime.stretches(free, dayStart: start, dayEnd: end, now: now, hard: todo.difficulty == .hard,
                                  urgent: anyTime || week.window == nil || PlanTime.isUrgent(todo, now: now, calendar: calendar),
                                  minimum: minimum)
    }

    static func todoInsights(week: Week, now: Date, calendar: Calendar, held: WeekPlan.Held = .init()) -> [Insight] {
        let days = week.days.map(\.day)
        guard let lastDay = days.last else { return [] }
        func name(_ day: Date) -> String { dayName(day, now: now, calendar: calendar) }
        // The day itself counts: "not enough" has to be true, and by Friday can be on Friday.
        func freeMinutes(by dueDay: Date) -> Double {
            let today = calendar.startOfDay(for: now)
            return week.days
                .filter { calendar.startOfDay(for: $0.day) <= max(dueDay, today) }
                .flatMap(\.freeBlocks)
                .reduce(0) { $0 + $1.duration / 60 }
        }

        // Spelled out with types: as one chained expression the compiler could give up
        // type-checking it ("unable to type-check this expression in reasonable time").
        typealias Dated = (todo: Todo, dueDay: Date)
        let withDue: [Dated] = week.todos.compactMap { todo -> Dated? in
            guard let due = todo.due else { return nil }
            return (todo: todo, dueDay: calendar.startOfDay(for: due))
        }
        let dated: [Dated] = withDue
            .filter { $0.dueDay <= lastDay }
            .sorted { a, b in
                if a.dueDay != b.dueDay { return a.dueDay < b.dueDay }
                return a.todo.difficulty.rawValue > b.todo.difficulty.rawValue
            }
        var found: [Insight] = []

        // The crunch: the first due day where what's due by then needs more than the free time before it.
        // Time it already has ahead on your calendar is taken off what it needs. It's gone from
        // the free time too, so until Dec 23 it counted twice, and planning three things left
        // "not enough free time" where it was (the owner: "it's not updating").
        let ahead = week.itemsByDay.joined().filter { $0.end > now && $0.title.hasPrefix("Focus · ") }
        func stillNeeds(_ todo: Todo) -> Double {
            let title = Todo.blockTitle(for: todo.name)
            let has = ahead.filter { $0.title == title }.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) / 60 }
            return max(0, todo.leastMinutes - has)
        }
        let today = calendar.startOfDay(for: now)
        var crunched: Set<UUID> = []
        for dueDay in Array(Set(dated.map(\.dueDay))).sorted() {
            // One whose day has gone by isn't needed by any day now, so it can't be what there
            // isn't time for (Dec 23).
            let dueBy = dated.filter { $0.dueDay >= today && $0.dueDay <= dueDay && stillNeeds($0.todo) > 0 }
            // What's due needs more than there is. Runa says the free time, not how long the
            // work will take you: that, it doesn't know (the owner, Dec 22).
            let need = dueBy.reduce(0) { $0 + stillNeeds($1.todo) }
            let free = freeMinutes(by: dueDay)
            guard need > free else { continue }
            let count = dueBy.count
            let what = count == 1 ? "“\(dueBy[0].todo.name)”" : "\(count) to-dos"
            let isToday = calendar.isDate(dueDay, inSameDayAs: now)
            let left = free < 15 ? "There's no free time" : "You have \(hours(free / 60)) free"
            found.append(Insight(
                kind: .todoCrunch, day: dueDay,
                title: isToday ? "Not enough free time for today's to-dos" : "Not enough free time to finish by \(name(dueDay))",
                detail: "\(left) \(isToday ? "today" : "by then") for \(what).",
                priority: 0.85
            ))
            crunched = Set(dueBy.map(\.todo.id))
            break
        }

        // When to do it: free stretches long enough, before it's due, offered as up to
        // three choices on different days (earliest first). Two to-dos at most.
        var used: [DateInterval] = []
        let booked = Set(week.itemsByDay.joined().map(\.title))
        func fits(_ dueDay: Date, on slotDay: Date, choices: Int) -> String {
            let isToday = calendar.isDate(dueDay, inSameDayAs: now)
            let day = isToday ? "today" : slotDay == dueDay ? "that day" : "before \(TodoLoad.dayText(dueDay, now: now, calendar: calendar))"
            if TodoLoad.isPastDue(dueDay, now: now, calendar: calendar) { return TodoLoad.dueLabel(dueDay, now: now, calendar: calendar) + "." }
            return choices > 1 ? "Free times \(day)." : "It fits \(day)."
        }
        for entry in dated where !crunched.contains(entry.todo.id) {
            // Already blocked from an earlier suggestion: nothing more to say.
            if booked.contains(Todo.blockTitle(for: entry.todo.name)) { continue }
            guard found.filter({ $0.kind == .todoBestTime }).count < 2 else { break }
            let wanted = max(30, min(entry.todo.blockMinutes, 120)) * 60
            let options = WeekPlan.offers(for: entry.todo, in: week, held: held, avoiding: used, now: now, calendar: calendar)
            guard let block = options.first else { continue }
            used += options
            let slotDay = calendar.startOfDay(for: block.start)
            // The time it sets aside, not how long it'll take you: that, Runa doesn't know
            // (the owner, Dec 22: "careful saying, oh, this will take you 4 hours").
            let part = entry.todo.blockMinutes > 120 ? "\(hours(wanted / 3600)) to start with." : "\(hours(wanted / 3600)), or as long as you like."
            found.append(Insight(
                kind: .todoBestTime, day: slotDay,
                title: options.count == 1
                    ? "Time for “\(entry.todo.name)”: \(name(slotDay)) \(Formats.range(block.start, block.end, calendar: calendar))"
                    : "When to do “\(entry.todo.name)”",
                // Not "your only free stretch": one option often means one long free
                // stretch, or the rest offered for another to-do.
                detail: "\(fits(entry.dueDay, on: slotDay, choices: options.count)) \(part)",
                priority: entry.todo.difficulty == .hard ? 0.66 : 0.6,
                options: options,
                blockTitle: entry.todo.name
            ))
        }
        return found
    }

    // MARK: Helpers

    /// Booked hours inside the waking window, overlaps merged, summed over the events' days.
    static func bookedHours(_ items: [CalendarItem], window: Window, calendar: Calendar) -> Double {
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: $0.start) }
        var total = 0.0
        for (day, dayItems) in grouped {
            let start = calendar.date(byAdding: .hour, value: window.dayStartHour, to: day) ?? day
            let end = calendar.date(byAdding: .hour, value: window.dayEndHour, to: day) ?? day
            let clipped = dayItems.compactMap { item -> DateInterval? in
                let s = max(item.start, start), e = min(item.end, end)
                return e > s ? DateInterval(start: s, end: e) : nil
            }
            total += DayForecast.merged(clipped).reduce(0) { $0 + $1.duration }
        }
        return total / 3600
    }

    /// The longest run of two or more events with gaps of 10 minutes or less between
    /// them. One long event isn't "no break": a 9-hour wedding read as "9h with no
    /// break. Even 10 minutes between meetings helps."
    static func longestUnbroken(_ items: [CalendarItem], notBefore: Date?) -> DateInterval? {
        let intervals = items.compactMap { item -> DateInterval? in
            let start = max(item.start, notBefore ?? item.start)
            return item.end > start ? DateInterval(start: start, end: item.end) : nil
        }.sorted { $0.start < $1.start }
        var runs: [(interval: DateInterval, count: Int)] = []
        for interval in intervals {
            if let last = runs.last, interval.start.timeIntervalSince(last.interval.end) <= 10 * 60 {
                runs[runs.count - 1] = (DateInterval(start: last.interval.start, end: max(last.interval.end, interval.end)), last.count + 1)
            } else {
                runs.append((interval, 1))
            }
        }
        return runs.filter { $0.count >= 2 }.map(\.interval).max { $0.duration < $1.duration }
    }

    static func dayName(_ day: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(day, inSameDayAs: tomorrow) {
            return "tomorrow"
        }
        let weekday = calendar.component(.weekday, from: day)
        return calendar.weekdaySymbols[weekday - 1]
    }

    static func hours(_ value: Double) -> String {
        let rounded = (value * 2).rounded() / 2
        return rounded == rounded.rounded() ? "\(Int(rounded))h" : String(format: "%.1fh", rounded)
    }
}

enum FormatsDuration {
    static func string(_ minutes: Int) -> String { DayForecast.duration(minutes) }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }

    /// "NEXT OPEN" → "Next open", "TO-DOS" → "To-dos", "DUE 3 PM" → "Due 3 PM". Only
    /// for text that arrives in capitals (labels from RunaCore); anything with lowercase
    /// letters is already written the way it should read and comes back unchanged.
    var sentenceCased: String {
        guard self == uppercased(), contains(where: \.isLetter) else { return self }
        let words = lowercased().split(separator: " ", omittingEmptySubsequences: false).map { word in
            ["am", "pm"].contains(word) ? word.uppercased() : String(word)
        }
        return words.joined(separator: " ").capitalizedFirst
    }
}
