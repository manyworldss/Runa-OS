import Foundation

/// Until Dec 26 this was Runway. The owner made that the run-up to one big thing
/// (`Runway`), and this stayed as "Find times for these" on your to-dos.
///
/// The week plan: Runa lays out your open to-dos across the next 7 days, as a draft you look
/// over before anything goes on your calendar (owner, Dec 18: "something like plans but
/// with a different name… our own spin… as a premium tier").
///
/// The spin, against planners that turn what you type into blocks (Structured AI) or
/// move what you missed (Replan): this starts from the calendar you already have and
/// from how hard you said each to-do is. Hard work goes on the lighter days, before it's
/// due, not two hard things on one day when there's another choice.
///
/// Why it's rules and not the language model: placing several things under several
/// constraints at once is where language models are weakest. In TravelPlanner (Xie et
/// al., 2024) GPT-4 met every constraint in 0.6% of its plans. These rules are plain,
/// tested and the same on every iPhone; the model has no part in where things go.
///
/// Why a draft: Runa suggests and you decide, the level of automation it keeps
/// everywhere (Parasuraman, Sheridan & Wickens, 2000). A plan that moves your calendar
/// on its own takes you out of the loop, and you stop knowing why your week looks the
/// way it does (Endsley & Kiris, 1995).
///
/// The weights below are our choices, not findings from a paper.
public enum WeekPlan {
    /// One to-do in the draft: where it would go.
    public struct Leg: Equatable, Sendable, Identifiable {
        public let todo: Todo
        public let slot: DateInterval
        /// When an earlier block for it started, if that block has ended and the to-do
        /// still isn't ticked off. Runa can't tell whether you did the work, only that
        /// it's still open, so that's all it says.
        public let stillOpenSince: Date?
        /// What it's for, when it isn't on your list yet: an hour to prepare before the
        /// interview, a bag to pack. Adding the draft writes it down.
        public let need: EventNeed?
        /// A big to-do has several, so its own id isn't enough.
        public var id: String { "\(todo.id)|\(Int(slot.start.timeIntervalSince1970))" }

        public init(todo: Todo, slot: DateInterval, stillOpenSince: Date? = nil, need: EventNeed? = nil) {
            self.todo = todo
            self.slot = slot
            self.stillOpenSince = stillOpenSince
            self.need = need
        }
    }

    public struct Draft: Equatable, Sendable {
        /// In time order.
        public var legs: [Leg]
        /// To-dos due this week with no free time left before they're due.
        public var noRoom: [Todo]
        /// Big ones due this week that got some time, and no more could be found.
        public var short: [Todo]

        public init(legs: [Leg] = [], noRoom: [Todo] = [], short: [Todo] = []) {
            self.legs = legs
            self.noRoom = noRoom
            self.short = short
        }

        public var isEmpty: Bool { legs.isEmpty && noRoom.isEmpty }

        /// The draft without one block, the others where they were.
        public func removing(_ id: Leg.ID) -> Draft {
            Draft(legs: legs.filter { $0.id != id }, noRoom: noRoom, short: short)
        }

        /// Which block of a big to-do this is, "2 of 3"; nil when it has just the one.
        public func part(_ leg: Leg) -> (number: Int, of: Int)? {
            let all = legs.filter { $0.todo.id == leg.todo.id }
            guard all.count > 1, let index = all.firstIndex(where: { $0.id == leg.id }) else { return nil }
            return (index + 1, all.count)
        }
    }

    /// More to-dos than this on one day only when nothing else fits before they're due:
    /// a full day beats a missed due date.
    public static let perDay = 3
    /// To-dos with no due date fill a day only up to this many, never past it, so they
    /// never crowd out one that's due. One that doesn't fit waits for another week.
    public static let undatedPerDay = 2
    /// Added for each to-do a day already has past `perDay`.
    static let crowdedDayCost = 300.0
    /// Added to a heavy day's cost, in weighted minutes: it takes a to-do only when
    /// every other day is about as full.
    static let heavyDayCost = 240.0
    /// Added for a second hard to-do on the same day.
    static let secondHardCost = 180.0
    /// Added per day from today: sooner wins a tie, which leaves slack before the due
    /// date (the planning fallacy; Buehler, Griffin & Ross, 1994).
    static let laterDayCost = 30.0
    /// Times the share of planned blocks you *don't* get done in that part of the day
    /// (`Scorecard.Hours`), once there are enough of them: a part of the day where
    /// planned work rarely happens costs up to two hours' worth of load.
    static let missedHoursCost = 120.0
    /// How much of a work day counts as load. Nothing did until Dec 22, so with work hours
    /// set, a Wednesday after nine hours at work looked as light as a free Saturday. Not
    /// all of it: then everything would land on the weekend.
    static let workShare = 0.25
    /// After a day at work, this many minutes is an evening; past it, another day is better
    /// unless there isn't one. The first try at a week with a full-time job, six assignments
    /// and two interviews (the owner's, Dec 22) had four hours on a Tuesday night.
    static let eveningMinutes = 150.0
    static let fullEveningCost = 200.0
    /// The longest one sitting. A bigger to-do gets several.
    static let sitting = 120.0

    /// The draft for these to-dos over `week`.
    /// - Parameters:
    ///   - planned: names of to-dos that already have a block ahead; they're left alone.
    ///   - needs: what's coming up calls for and isn't written down (`EventNeeds`). Placed
    ///     first: an hour before Thursday's interview has fewer places to go.
    ///   - ready: open to-dos that get you ready for something (`Runway`), and what it calls
    ///     for. Packing goes the evening before the trip, not on the first free day.
    ///   - stillOpen: names of open to-dos whose last block has passed, and when it started
    ///     (`stillOpen(todos:earlier:planned:now:calendar:)`).
    ///   - hours: when your planned blocks tend to get done (`Scorecard.hours`). Used only
    ///     once it has enough blocks behind it.
    public static func draft(
        week: Insights.Week,
        todos: [Todo],
        planned: Set<String>,
        needs: [EventNeed] = [],
        ready: [UUID: EventNeed] = [:],
        stillOpen: [String: Date] = [:],
        hours: Scorecard.Hours? = nil,
        now: Date,
        calendar: Calendar
    ) -> Draft {
        let learned = hours.flatMap { $0.isMeaningful ? $0 : nil }
        guard let lastDay = week.days.last?.day else { return Draft() }
        let afterWeek = calendar.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay
        // Due soonest first (no date last); then the ones still open from an earlier
        // block, then hard before easy, big before small, so the hardest pick first.
        // One of each name: a time on the calendar is known by its name, so two would be one.
        var names = Set<String>()
        let open = todos.filter { $0.comesUp && !planned.contains($0.name) && names.insert($0.name).inserted }
            .sorted { a, b in
                let aDue = a.due.map { calendar.startOfDay(for: $0) } ?? .distantFuture
                let bDue = b.due.map { calendar.startOfDay(for: $0) } ?? .distantFuture
                if aDue != bDue { return aDue < bDue }
                let aOpen = stillOpen[a.name] != nil, bOpen = stillOpen[b.name] != nil
                if aOpen != bOpen { return aOpen }
                if a.difficulty != b.difficulty { return a.difficulty.rawValue > b.difficulty.rawValue }
                if a.blockMinutes != b.blockMinutes { return a.blockMinutes > b.blockMinutes }
                return a.name < b.name
            }

        // Each day's calendar load (weighted by how hard its events are) and a share of
        // work, without the to-dos' even spread: this is what replaces that guess.
        var load = week.days.map(dayLoad)
        var count = Array(repeating: 0, count: week.days.count)
        var hasHard = Array(repeating: false, count: week.days.count)
        var given = Array(repeating: 0.0, count: week.days.count)
        var taken: [DateInterval] = []
        var legs: [Leg] = []
        var noRoom: [Todo] = []
        var short: [Todo] = []

        func add(_ leg: Leg, on index: Int) {
            legs.append(leg)
            taken.append(leg.slot)
            load[index] += leg.slot.duration / 60 * leg.todo.difficulty.weight
            count[index] += 1
            given[index] += leg.slot.duration / 60
            if leg.todo.difficulty == .hard { hasHard[index] = true }
        }

        /// The best place for one sitting, kept off days it already has one on if it can be.
        /// `early`: only before the day it's due. The rest of a five-hour paper isn't left for
        /// that day; something that fits in one sitting can be, when nothing before is free.
        func best(for todo: Todo, minutes: Double, early: Bool = false) -> (slot: DateInterval, index: Int)? {
            var options = Insights.slots(for: todo, in: week, now: now, calendar: calendar,
                                         avoiding: taken, limit: 21, minutes: minutes)
            if early, let due = todo.due.map({ calendar.startOfDay(for: $0) }), due > calendar.startOfDay(for: now) {
                options.removeAll { $0.start >= due }
            }
            // Its day has gone by: today if there's room for it, or else the days after.
            let today = calendar.startOfDay(for: now)
            if let due = todo.due, calendar.startOfDay(for: due) < today, count[0] < perDay {
                let soon = options.filter { calendar.startOfDay(for: $0.start) == today }
                if !soon.isEmpty { options = soon }
            }
            // With hours learned, also try the start of each part of the day inside free
            // stretches, so an afternoon can win even where a stretch starts at 8 AM.
            if learned != nil {
                options += partStarts(for: todo, minutes: minutes, in: week, now: now, calendar: calendar, avoiding: taken)
                    .filter { start in !options.contains { $0.start == start.start } }
            }
            let itsDays = Set(legs.filter { $0.todo.id == todo.id }.map { calendar.startOfDay(for: $0.slot.start) })
            var best: (slot: DateInterval, index: Int, cost: Double)?
            // Options come day by day, and within a day in the order `slots` prefers for
            // the difficulty (roomiest stretch for hard work), so the first of equal cost wins.
            for slot in options {
                guard let index = week.days.firstIndex(where: { calendar.isDate($0.day, inSameDayAs: slot.start) }) else { continue }
                if todo.due == nil && count[index] >= undatedPerDay { continue }
                // What slipped is late already, so the soonest day counts for more (Dec 28: a bank
                // call missed on Tuesday was offered the Wednesday after, as the emptiest day).
                let isLate = todo.due.map { calendar.startOfDay(for: $0) < today } ?? false
                var cost = load[index] + Double(index) * laterDayCost * (isLate ? 3 : 1)
                cost += Double(max(0, count[index] - perDay + 1)) * crowdedDayCost
                if week.days[index].level == .heavy { cost += heavyDayCost }
                if !week.days[index].work.isEmpty, given[index] + minutes > eveningMinutes { cost += fullEveningCost }
                if itsDays.contains(calendar.startOfDay(for: slot.start)) || (todo.difficulty == .hard && hasHard[index]) { cost += secondHardCost }
                if let learned {
                    let part = Scorecard.Part(hour: calendar.component(.hour, from: slot.start))
                    cost += (1 - learned.expected(part)) * missedHoursCost
                }
                if best == nil || cost < best!.cost { best = (slot, index, cost) }
            }
            return best.map { ($0.slot, $0.index) }
        }

        func own(_ need: EventNeed) -> (slot: DateInterval, index: Int)? {
            let slot = EventNeeds.slot(for: need, free: { date in
                week.days.first { calendar.isDate($0.day, inSameDayAs: date) }.map { WorkHours.outside(taken, $0.freeBlocks) } ?? []
            }, now: now, calendar: calendar)
            guard let slot, let index = week.days.firstIndex(where: { calendar.isDate($0.day, inSameDayAs: slot.start) }) else { return nil }
            return (slot, index)
        }
        for need in needs.filter({ $0.kind != .idea }).sorted(by: { $0.event < $1.event }) {
            guard let place = own(need) else { continue }
            add(Leg(todo: need.todo(calendar: calendar), slot: place.slot, need: need), on: place.index)
        }
        for todo in open {
            if let need = ready[todo.id] {
                if let place = own(need) {
                    add(Leg(todo: todo, slot: place.slot, stillOpenSince: stillOpen[todo.name]), on: place.index)
                    continue
                }
                // Its day is past this week, so a time this week would be too soon.
                if need.days.allSatisfy({ $0 >= afterWeek }) { continue }
            }
            guard let place = best(for: todo, minutes: min(todo.blockMinutes, sitting)) else {
                // Only worth saying for something due this week; an undated or later
                // to-do simply waits.
                if let due = todo.due, due < afterWeek { noRoom.append(todo) }
                continue
            }
            add(Leg(todo: todo, slot: place.slot, stillOpenSince: stillOpen[todo.name]), on: place.index)
        }
        // What an AI noticed takes what's left. It may be done already, so it never moves something
        // you wrote down.
        for need in needs.filter({ $0.kind == .idea }).sorted(by: { $0.event < $1.event }) {
            guard let place = own(need) else { continue }
            add(Leg(todo: need.todo(calendar: calendar), slot: place.slot, need: need), on: place.index)
        }
        // Then the rest of the big ones due this week, once everything has a first sitting.
        // Until Dec 22 a paper worth half a day got two hours, and nothing said so.
        for todo in open where todo.due.map({ $0 < afterWeek }) ?? false && legs.contains(where: { $0.todo.id == todo.id }) {
            var left = todo.blockMinutes - sitting
            while left >= 30 {
                let minutes = min(left, sitting)
                guard let place = best(for: todo, minutes: minutes, early: true) else { short.append(todo); break }
                add(Leg(todo: todo, slot: place.slot), on: place.index)
                left -= minutes
            }
        }
        return Draft(legs: legs.sorted { $0.slot.start < $1.slot.start }, noRoom: noRoom, short: short)
    }

    /// What a day already carries, in weighted minutes: its events, and a share of work.
    static func dayLoad(_ day: DayForecast) -> Double {
        Double(max(0, day.requiredMinutes - day.todoMinutes)) + day.work.reduce(0) { $0 + $1.duration / 60 } * workShare
    }

    /// The one time Runa has for each open to-do: where the week plan would put it, or, for one
    /// The week plan leaves for another week, the first free time that isn't taken. No entry when
    /// nothing fits.
    ///
    /// Every screen reads this (Dec 22). Before, Today, Week's to-dos and the week plan each
    /// worked a time out on their own, so the same to-do was "Thu 7:30 PM" in one place and
    /// "Sat 9 AM" in the next: two answers to one question, and no reason to believe either
    /// (consistency; Nielsen, 1994).
    public static func times(week: Insights.Week, todos: [Todo], planned: Set<String>, needs: [EventNeed] = [],
                             ready: [UUID: EventNeed] = [:], stillOpen: [String: Date] = [:], hours: Scorecard.Hours? = nil,
                             now: Date, calendar: Calendar) -> [UUID: DateInterval] {
        held(week: week, todos: todos, planned: planned, needs: needs, ready: ready, stillOpen: stillOpen, hours: hours, now: now, calendar: calendar).todos
    }

    /// Every time Runa has in mind, for to-dos and for what's coming up, so nothing is offered
    /// one that's meant for something else.
    ///
    /// Until Dec 28 each to-do had its one time, but the choices around it (its page, Push to…,
    /// Worth knowing) were any free time, and another to-do's was one of them. The owner: "it's
    /// recommending me to do 2 things at the same time."
    public struct Held: Equatable, Sendable {
        /// By to-do.
        public var todos: [UUID: DateInterval]
        /// By what it's for (`EventNeed.id`).
        public var needs: [String: DateInterval]

        public init(todos: [UUID: DateInterval] = [:], needs: [String: DateInterval] = [:]) {
            self.todos = todos
            self.needs = needs
        }

        /// What's held for everything but this one.
        public func except(_ todo: UUID?) -> [DateInterval] {
            todos.filter { $0.key != todo }.map(\.value) + needs.values
        }
    }

    public static func held(week: Insights.Week, todos: [Todo], planned: Set<String>, needs: [EventNeed] = [],
                            ready: [UUID: EventNeed] = [:], stillOpen: [String: Date] = [:], hours: Scorecard.Hours? = nil,
                            now: Date, calendar: Calendar) -> Held {
        let draft = draft(week: week, todos: todos, planned: planned, needs: needs, ready: ready, stillOpen: stillOpen, hours: hours,
                          now: now, calendar: calendar)
        var times = Dictionary(draft.legs.map { ($0.todo.id, $0.slot) }, uniquingKeysWith: { first, _ in first })
        var taken = draft.legs.map(\.slot)
        for todo in todos where todo.comesUp && !planned.contains(todo.name) && times[todo.id] == nil {
            if let need = ready[todo.id], let last = week.days.last?.day, need.days.allSatisfy({ $0 > last }) { continue }
            guard let slot = Insights.slots(for: todo, in: week, now: now, calendar: calendar, avoiding: taken).first else { continue }
            times[todo.id] = slot
            taken.append(slot)
        }
        // What you're making time for comes last: it goes where nothing else does.
        for todo in todos where todo.isKept && !planned.contains(todo.name) {
            guard let slot = MakeTime.slot(for: todo, in: week, avoiding: taken, now: now, calendar: calendar) else { continue }
            times[todo.id] = slot
            taken.append(slot)
        }
        let coming = Dictionary(draft.legs.compactMap { leg in leg.need.map { ($0.id, leg.slot) } }, uniquingKeysWith: { first, _ in first })
        // What's coming up has a to-do of its own only once you say yes.
        let own = Set(todos.map(\.id))
        return Held(todos: times.filter { own.contains($0.key) }, needs: coming)
    }

    /// The times to choose from for one to-do: its own, and others nothing else is meant for.
    /// When that leaves none, any that are free: it's your time, and what was meant for
    /// it moves.
    public static func offers(for todo: Todo, in week: Insights.Week, held: Held, avoiding: [DateInterval] = [], limit: Int = 3,
                              now: Date, calendar: Calendar) -> [DateInterval] {
        func free(_ taken: [DateInterval]) -> [DateInterval] {
            Insights.slots(for: todo, in: week, now: now, calendar: calendar, avoiding: taken, limit: limit)
        }
        let own = held.todos[todo.id].flatMap { time in
            time.start < now.addingTimeInterval(-5 * 60) || avoiding.contains { $0.start < time.end && $0.end > time.start } ? nil : time
        }
        let offers = including(own, in: free(avoiding + held.except(todo.id)), limit: limit, calendar: calendar)
        return offers.isEmpty ? free(avoiding) : offers
    }

    /// A list of times to choose from with Runa's own time in it: in place of the other one
    /// that day, or of the last, so the time on the row is always one of the choices.
    public static func including(_ time: DateInterval?, in options: [DateInterval], limit: Int, calendar: Calendar) -> [DateInterval] {
        guard let time, !options.contains(where: { $0.start == time.start }) else { return options }
        var result = options
        if let sameDay = result.firstIndex(where: { calendar.isDate($0.start, inSameDayAs: time.start) }) {
            result[sameDay] = time
            return result
        }
        if result.count >= limit { result.removeLast() }
        let place = result.firstIndex { $0.start > time.start } ?? result.count
        result.insert(time, at: place)
        return result
    }

    /// Blocks starting at noon, 5 PM and 9 PM (the parts of the day after the morning)
    /// wherever one fits in a free stretch before the to-do is due, not before now and
    /// not on anything already taken. The same length and due-day rule as `Insights.slots`.
    static func partStarts(for todo: Todo, minutes: Double? = nil, in week: Insights.Week, now: Date, calendar: Calendar,
                           avoiding: [DateInterval]) -> [DateInterval] {
        let today = calendar.startOfDay(for: now)
        let dueDay = todo.due.map { calendar.startOfDay(for: $0) }
        let wanted = max(30, min(minutes ?? todo.blockMinutes, sitting)) * 60
        return week.days
            .filter { day in
                guard let dueDay else { return true }
                return dueDay <= today ? calendar.isDate(day.day, inSameDayAs: today) : day.day < dueDay
            }
            .flatMap { day -> [DateInterval] in
                let open = Insights.worthOffering(day, for: todo, in: week, now: now, calendar: calendar, minimum: wanted)
                return [12, 17, 21].compactMap { hour -> DateInterval? in
                    guard let start = calendar.date(byAdding: .hour, value: hour, to: calendar.startOfDay(for: day.day)),
                          start >= now else { return nil }
                    let slot = DateInterval(start: start, duration: wanted)
                    guard open.contains(where: { $0.start <= slot.start && $0.end >= slot.end }),
                          !avoiding.contains(where: { $0.start < slot.end && $0.end > slot.start }) else { return nil }
                    return slot
                }
            }
    }

    /// Open to-dos whose latest block has already ended (in the last 7 days) and that have
    /// nothing ahead, by name, with when that block started.
    public static func stillOpen(todos: [Todo], earlier: [CalendarItem], planned: Set<String>,
                                 now: Date, calendar: Calendar) -> [String: Date] {
        let since = calendar.date(byAdding: .day, value: -7, to: calendar.startOfDay(for: now)) ?? now
        var result: [String: Date] = [:]
        for todo in todos where todo.comesUp && !planned.contains(todo.name) {
            let title = Todo.blockTitle(for: todo.name)
            let last = earlier
                .filter { $0.title == title && $0.end <= now && $0.start >= since }
                .map(\.start)
                .max()
            if let last { result[todo.name] = last }
        }
        return result
    }

    /// The week plan as it is on your calendar: every time ahead this week that one of your open
    /// to-dos has. Read from the calendar each time and never kept, so moving one, finishing
    /// it or taking it off shows here too (the owner, Dec 23: "when we get done with it, where
    /// is it going?").
    public static func laidOut(week: Insights.Week, todos: [Todo], now: Date) -> [Leg] {
        let open = Dictionary(todos.filter { !$0.done }.map { (Todo.blockTitle(for: $0.name), $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<Leg.ID>()
        return week.itemsByDay.flatMap { $0 }
            .filter { !$0.isAllDay && $0.end > now }
            .sorted { $0.start < $1.start }
            .compactMap { item in
                guard let todo = open[item.title] else { return nil }
                let leg = Leg(todo: todo, slot: DateInterval(start: item.start, end: max(item.start, item.end)))
                return seen.insert(leg.id).inserted ? leg : nil
            }
    }

    /// What "Add all" did, in one line.
    /// - Parameters:
    ///   - placed: to-dos that got a time.
    ///   - left: to-dos that got none, because every time in the draft had gone.
    ///   - lost: times that had gone, those of `left` included.
    public static func receipt(placed: Int, left: Int, lost: Int) -> String {
        if placed == 0 {
            return lost == 1 ? "That time isn't free any more, so nothing was added."
                : "Those times aren't free any more, so nothing was added."
        }
        let have = placed == 1 ? "1 has a time now." : "\(placed) have a time now."
        if left > 0 { return have + (left == 1 ? " 1 didn't fit any more. It's still in To-dos." : " \(left) didn't fit any more. They're still in To-dos.") }
        let all = placed == 1 ? "That one has a time now." : "All \(placed) have a time now."
        return lost == 0 ? all : all + (lost == 1 ? " One of the times wasn't free any more." : " \(lost) of the times weren't free any more.")
    }

    /// The draft in one line, for the top of the card: "5 to-dos over 4 days. The hard
    /// ones are on Thu and Sat, lighter days." It only says "lighter" when it's true:
    /// each of those days carries no more than the middle day of the week.
    public static func sentence(_ draft: Draft, week: Insights.Week, now: Date, calendar: Calendar) -> String {
        func day(_ date: Date) -> String { TodoLoad.dayText(date, now: now, calendar: calendar) }
        func days(_ dates: [Date]) -> String {
            let names = dates.map(day)
            guard names.count > 1 else { return names.first ?? "" }
            return names.dropLast().joined(separator: ", ") + " and " + names.last!
        }
        var parts: [String] = []
        let legDays = unique(draft.legs.map { calendar.startOfDay(for: $0.slot.start) })
        let todos = Set(draft.legs.map(\.todo.id)).count
        switch (todos, legDays.count) {
        case (0, _): break
        case (1, 1): parts.append("1 to-do, \(day(legDays[0])).")
        case (1, let d): parts.append("1 to-do over \(d) days.")
        case (let n, 1): parts.append("\(n) to-dos, all \(day(legDays[0])).")
        case (let n, let d): parts.append("\(n) to-dos over \(d) days.")
        }

        let hardDays = unique(draft.legs.filter { $0.todo.difficulty == .hard }.map { calendar.startOfDay(for: $0.slot.start) })
        if !hardDays.isEmpty, todos > 1 {
            let loads = week.days.map(dayLoad).sorted()
            let middle = loads.isEmpty ? 0 : loads[loads.count / 2]
            let lighter = hardDays.allSatisfy { hardDay in
                guard let forecast = week.days.first(where: { calendar.isDate($0.day, inSameDayAs: hardDay) }) else { return false }
                return dayLoad(forecast) <= middle
            }
            if lighter {
                let hardCount = Set(draft.legs.filter { $0.todo.difficulty == .hard }.map(\.todo.id)).count
                parts.append(hardCount == 1 && hardDays.count == 1
                    ? "The hard one is \(onDay(hardDays[0], day(hardDays[0]))), a lighter day."
                    : "\(hardCount == 1 ? "The hard one is" : "The hard ones are") \(hardDays.count == 1 ? onDay(hardDays[0], day(hardDays[0])) : "on " + days(hardDays)), \(hardDays.count == 1 ? "a lighter day" : "lighter days").")
            }
        }

        // Nothing placed and nothing pressing: say so, rather than a card with no words
        // (seen in the Dec 18 UX pass).
        if draft.legs.isEmpty && draft.noRoom.isEmpty {
            return "Nothing to lay out: none of your open to-dos fits the free time this week."
        }
        if !draft.noRoom.isEmpty {
            let names = draft.noRoom.prefix(2).map { "“\($0.name)”" }
            let list = draft.noRoom.count > 2
                ? names.joined(separator: ", ") + " and \(draft.noRoom.count - 2) more"
                : names.joined(separator: " and ")
            if draft.noRoom.count == 1, let due = draft.noRoom[0].due {
                parts.append(calendar.startOfDay(for: due) <= calendar.startOfDay(for: now)
                    ? "No time left today for \(list)."
                    : "No room for \(list) by \(day(due)).")
            } else {
                parts.append("No room for \(list) in time.")
            }
        }
        // Not "you're an hour short": how long it takes you is a guess until it's done.
        if let todo = draft.short.first {
            parts.append("“\(todo.name)” may need more time than there is before it's due.")
        }
        return parts.joined(separator: " ")
    }

    /// "today" and "tomorrow" read on their own; weekdays take "on".
    private static func onDay(_ date: Date, _ text: String) -> String {
        text == "today" || text == "tomorrow" ? text : "on " + text
    }

    private static func unique(_ dates: [Date]) -> [Date] {
        var seen: [Date] = []
        for date in dates where !seen.contains(date) { seen.append(date) }
        return seen
    }
}
