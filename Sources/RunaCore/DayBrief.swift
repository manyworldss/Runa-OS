import Foundation

/// The day card's content: what a day will ask of you, in plain facts, and the one
/// thing worth deciding about it.
///
/// Built to replace the old card's abstractions ("37% of waking hours", "Steady. Some
/// room, not much slack.") with things a person can picture: the shape of the day,
/// when it starts and ends, where the free time is, what's due. And instead of asking
/// "was this useful?", it offers a plan: put a specific to-do in a specific free
/// stretch. Deciding when and where you'll do something makes it much more likely to
/// happen (implementation intentions; Gollwitzer, 1999), and making a plan for an
/// unfinished task also stops it nagging at you (Masicampo & Baumeister, 2011).
///
/// Everything here is rules and the calendar. An on-device language model may reword
/// the headline in the app, but only from `modelFacts`, and only if the result passes
/// `BriefCheck`.
public struct DayBrief: Equatable, Sendable {
    public enum SegmentKind: String, Sendable {
        /// An ordinary event.
        case event
        /// An event you've said is hard, or a deadline.
        case hard
        /// A health or personal appointment: drawn, never named.
        case personal
        /// A free stretch of 45 minutes or more, still ahead.
        case free
    }

    /// A piece of the day's timeline strip, as fractions of the waking window (0…1).
    public struct Segment: Equatable, Sendable {
        public let kind: SegmentKind
        public let from: Double
        public let to: Double
    }

    /// One labelled line: "STARTS  9 AM Stats lecture".
    public struct Fact: Equatable, Sendable {
        public let label: String
        public let text: String
    }

    /// "Put “Essay” in 2–3:50 PM?" A to-do (or plain focus time) in a free stretch.
    public struct Plan: Equatable, Sendable {
        public let slot: DateInterval
        /// The to-do suggested for it, or nil for plain focus time.
        public let todo: Todo?
        /// Other to-dos that could go there instead, for "Something else".
        public let alternatives: [Todo]
        public let question: String
    }

    public let day: Date
    /// "Packed morning, then free from 12 PM." The shape of the day and, where part
    /// of it is packed or busy, the way through it (see `headline(ahead:…)`).
    public let headline: String
    /// The headline's first sentence, for a notification's title.
    public let gist: String
    /// The rest of the headline, if any: "First break 10:30 AM, 15 min."
    public let relief: String?
    public let facts: [Fact]
    public let segments: [Segment]
    /// Where "now" sits on the strip, for today.
    public let nowFraction: Double?
    public let windowStart: Date
    public let windowEnd: Date
    public let plan: Plan?
    /// Plain statements about the day, for the language model to reword. Nothing else
    /// is given to it, and anything it writes must be backed by these.
    public let modelFacts: [String]

    /// Free stretches shorter than this aren't worth planning.
    public static let minimumPlan: TimeInterval = 45 * 60

    /// - Parameters:
    ///   - forecast: the day's forecast (for today, the rest of the day).
    ///   - items: the whole day's events.
    ///   - planned: names of to-dos that already have a focus block somewhere.
    ///   - times: the time Runa has for each to-do (`Runway.times`). With it, the plan is
    ///     the first of those that falls on this day, and there's none when there isn't one:
    ///     Runa has it down for another day.
    public static func make(
        forecast: DayForecast,
        items: [CalendarItem],
        todos: [Todo],
        planned: Set<String> = [],
        times: [UUID: DateInterval]? = nil,
        profile: LoadProfile = .general,
        now: Date,
        dayStartHour: Int,
        dayEndHour: Int,
        calendar: Calendar
    ) -> DayBrief {
        let midnight = calendar.startOfDay(for: forecast.day)
        let dayStart = calendar.date(byAdding: .hour, value: dayStartHour, to: midnight) ?? midnight
        var dayEnd = calendar.date(byAdding: .hour, value: dayEndHour, to: midnight) ?? midnight
        if dayEnd <= dayStart { dayEnd = dayStart.addingTimeInterval(16 * 3600) }
        let isToday = calendar.isDate(midnight, inSameDayAs: now)
        let from = isToday ? min(max(dayStart, now), dayEnd) : dayStart
        // Taking medicine takes no time and never starts the day (`CalendarItem.isMedicine`).
        let timed = items.filter { !$0.isAllDay && !$0.isMedicine && $0.end > dayStart && $0.start < dayEnd }.sorted { $0.start < $1.start }
        let ahead = timed.filter { $0.end > from }
        func time(_ date: Date) -> String { Formats.time(date, calendar: calendar) }
        func name(_ item: CalendarItem) -> String { item.isPrivate ? "a private appointment" : "“\(item.title)”" }
        func isHard(_ item: CalendarItem) -> Bool {
            !item.isPrivate && (item.looksLikeDeadline || profile.weight(for: item.kindKey) > 1.1)
        }

        // The strip: every event, then the free stretches still ahead.
        let span = dayEnd.timeIntervalSince(dayStart)
        func fraction(_ date: Date) -> Double { min(1, max(0, date.timeIntervalSince(dayStart) / span)) }
        var segments = timed.map { item in
            Segment(kind: item.isPrivate ? .personal : isHard(item) ? .hard : .event,
                    from: fraction(item.start), to: fraction(item.end))
        }
        let free = forecast.freeBlocks.filter { $0.duration >= minimumPlan && $0.end > from }
        segments += free.map { Segment(kind: .free, from: fraction(max($0.start, from)), to: fraction($0.end)) }

        // The headline: the shape of the day, part by part, and the way through.
        var (gist, relief, bookedUntil) = Self.headline(ahead: ahead, from: from, dayStart: dayStart, dayEnd: dayEnd, rest: forecast.rest,
                                                        isToday: isToday, bookedEarlier: !timed.isEmpty, calendar: calendar)
        // On a work day the sentence is about the time around work, which is the part
        // Runa plans; the meetings are in the list.
        if let line = Self.aroundWork(forecast.work, ahead: ahead, from: from, dayStart: dayStart, dayEnd: dayEnd, calendar: calendar) {
            (gist, relief, bookedUntil) = (line, nil, nil)
        }
        // The sentence is about the calendar. It used to add the to-dos up ("…, plus 9.5h
        // of to-dos"), to explain a level they made heavy; the owner, Dec 22: "please get
        // rid of that… It just makes the person have to think even more". The line under it
        // says the level counts to-dos, and what to do about them is the card below. Only
        // "a free day" has to go: not beside a day the to-dos make heavy, nor after a night up.
        if forecast.level != .light || !forecast.rest.isEmpty {
            gist = gist.replacingOccurrences(of: "Nothing booked. A free day.", with: "Nothing booked.")
        }
        let headline = relief.map { gist + " " + $0 } ?? gist
        // When the headline already says "Booked until 10:52 PM", a NO BREAK row, an
        // ENDS row or "no free stretch" says it again. A tester's card said the same
        // thing three times (headline, model sentence, NO BREAK), Dec 12.
        func saidInHeadline(_ end: Date) -> Bool { bookedUntil.map { time($0) == time(end) } ?? false }

        // The facts, at most four, most useful first.
        var facts: [Fact] = []
        var modelFacts: [String] = [headline]
        var freeStart: Date?
        if let first = ahead.first {
            let label = isToday ? (first.start <= now ? "NOW" : "NEXT") : "STARTS"
            let text = first.start <= now ? "\(first.isPrivate ? "Private" : first.title) until \(time(first.end))" : "\(time(first.start)) \(first.isPrivate ? "Private" : first.title)"
            facts.append(Fact(label: label, text: text))
            modelFacts.append(first.start <= now ? "Right now: \(name(first)), until \(time(first.end))." : "First thing: \(name(first)) at \(time(first.start)).")
        }
        if let stretch = Insights.longestUnbroken(ahead, notBefore: isToday ? now : nil), stretch.duration >= 3 * 3600,
           !saidInHeadline(stretch.end) {
            let length = Insights.hours(stretch.duration / 3600)
            facts.append(Fact(label: "NO BREAK", text: "\(Formats.range(stretch.start, stretch.end, calendar: calendar)) · \(length)"))
            // Already under way: "from now", with no length. The model's facts are also
            // the key its sentence is saved under, so a start of "now" and a length that
            // shrinks every minute asked the on-device model for a new sentence every
            // minute (build 30 felt laggy on the owner's iPhone, Dec 18).
            modelFacts.append(isToday && stretch.start <= now
                ? "No break from now until \(time(stretch.end))."
                : "\(length) with no break, \(time(stretch.start)) to \(time(stretch.end)).")
        }
        if let longest = free.max(by: { $0.duration < $1.duration }) {
            let start = max(longest.start, from)
            let length = DayForecast.duration(Int(longest.end.timeIntervalSince(start) / 60))
            facts.append(Fact(label: "FREE", text: "\(Formats.range(start, longest.end, calendar: calendar)) · \(length)"))
            freeStart = start
            // Already free: "from now", with no length, for the same reason as above.
            modelFacts.append(isToday && longest.start <= now
                ? "Free from now until \(time(longest.end)), the longest free stretch left."
                : "Longest free stretch: \(time(start)) to \(time(longest.end)), \(length).")
        } else if !ahead.isEmpty, bookedUntil == nil {
            // "Nothing longer than 45 minutes" read as if there were a 45-minute gap.
            facts.append(Fact(label: "FREE", text: isToday ? "No stretch of 45 min or more left" : "No stretch of 45 min or more"))
            modelFacts.append("No free stretch of 45 minutes or more.")
        }
        let dueSoon = todos.filter { todo in
            guard !todo.done, let due = todo.due else { return false }
            let gap = calendar.dateComponents([.day], from: midnight, to: calendar.startOfDay(for: due)).day ?? 99
            return gap <= 1
        }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let deadlines = ahead.filter(\.looksLikeDeadline)
        if let todo = dueSoon.first {
            // "+3 more" didn't say more of what.
            let more = dueSoon.count + deadlines.count > 1 ? " · \(dueSoon.count + deadlines.count - 1) more due" : ""
            // Said from where you are, not from the card's day: on tomorrow's card a to-do
            // due the day after reads "Sun", not "tomorrow", and today's reads "today".
            let dueDate = todo.due ?? midnight
            let when = TodoLoad.isPastDue(dueDate, now: now, calendar: calendar)
                ? TodoLoad.duePhrase(dueDate, now: now, calendar: calendar)
                : TodoLoad.dayText(dueDate, now: now, calendar: calendar)
            facts.append(Fact(label: "DUE", text: "\(todo.name) · \(when)\(more)"))
            let gap = calendar.dateComponents([.day], from: midnight, to: calendar.startOfDay(for: todo.due ?? midnight)).day ?? 0
            let status = gap < 0 ? TodoLoad.duePhrase(dueDate, now: now, calendar: calendar) : gap == 0 ? "is due that day" : "is due the day after"
            modelFacts.append("To-do “\(todo.name)” (\(todo.difficulty.label)) \(status).")
        } else if let deadline = deadlines.first {
            // "Problem set 4 · 5 PM" beside DUE, not "Problem set 4 due · 5 PM".
            facts.append(Fact(label: "DUE", text: "\(Insights.deadlineName(deadline.title)) · \(time(deadline.start))"))
            modelFacts.append("Calendar deadline: “\(deadline.title)” at \(time(deadline.start)).")
        }
        // When the last thing ends. Not a deadline (a 5 PM "Problem set due" doesn't end
        // the day), and not when the FREE row or the headline already starts there:
        // "then free from 4 PM", "FREE 4–11 PM" and "ENDS 4 PM" said it three times.
        if let lastEnd = ahead.filter({ !$0.looksLikeDeadline }).map(\.end).max(), facts.count < 4,
           !saidInHeadline(lastEnd), freeStart.map({ time($0) != time(lastEnd) }) ?? true {
            facts.append(Fact(label: "ENDS", text: "\(time(lastEnd))"))
            modelFacts.append("Last thing ends at \(time(lastEnd)).")
        }

        // The plan: the most pressing open to-do, at a time worth offering (`PlanTime`).
        // The first one that has such a time before it's due wins; the others wait in
        // "Something else".
        var plan: Plan?
        func offering(hard: Bool, urgent: Bool) -> [DateInterval] {
            PlanTime.stretches(free, dayStart: dayStart, dayEnd: dayEnd, now: isToday ? now : dayStart.addingTimeInterval(-3600),
                               hard: hard, urgent: urgent, minimum: minimumPlan)
        }
        if !free.isEmpty {
            let pressing = todos.filter { !$0.done && !planned.contains($0.name) }.sorted { a, b in
                switch (a.due, b.due) {
                case let (x?, y?): return x != y ? x < y : a.difficulty.rawValue > b.difficulty.rawValue
                case (.some, nil): return true
                case (nil, .some): return false
                case (nil, nil): return a.difficulty.rawValue > b.difficulty.rawValue
                }
            }
            let options = pressing.compactMap { todo -> (todo: Todo, block: DateInterval)? in
                let stretches = offering(hard: todo.difficulty == .hard, urgent: PlanTime.isUrgent(todo, now: now, calendar: calendar))
                guard let block = PlanTime.block(for: todo, in: stretches, minimum: minimumPlan) else { return nil }
                guard let due = todo.due else { return (todo, block) }
                // A date with no time is due by the end of that day.
                let by = due == calendar.startOfDay(for: due) ? (calendar.date(byAdding: .day, value: 1, to: due) ?? due) : due
                // Past its date: still worth doing today, the most pressing of all (it used
                // to be left out, so the card offered "Clean room" over overdue taxes).
                if by <= now { return isToday ? (todo, block) : nil }
                // Otherwise only before it's due: tomorrow's card offered "Study for exam"
                // at 9 PM, after the 9 AM exam.
                return by >= block.end ? (todo, block) : nil
            }
            var chosen = options.first
            if let times {
                chosen = pressing.compactMap { todo -> (todo: Todo, block: DateInterval)? in
                    guard let time = times[todo.id], calendar.isDate(time.start, inSameDayAs: midnight),
                          !isToday || time.end > now else { return nil }
                    return (todo, time)
                }.min { $0.block.start < $1.block.start }
            }
            if let (todo, block) = chosen {
                // Said from where you are, like the DUE row: on tomorrow's card a to-do due
                // tomorrow is "due tomorrow" (it said "due today" beside DUE "tomorrow").
                // "It was due Tue.", not "It's overdue." (owner's call, Dec 18).
                let due = todo.due.map { due -> String in
                    TodoLoad.isPastDue(due, now: now, calendar: calendar)
                        ? " It \(TodoLoad.duePhrase(due, now: now, calendar: calendar))."
                        : " It's due \(TodoLoad.dayText(due, now: now, calendar: calendar))."
                } ?? ""
                plan = Plan(slot: block, todo: todo, alternatives: Array(options.map(\.todo).filter { $0.id != todo.id }.prefix(4)),
                            question: "Put “\(todo.name)” in \(Formats.range(block.start, block.end, calendar: calendar))?\(due)")
                // Already free: the time offered moves on every half hour, so leave it out
                // here (these facts are also the key the model's sentence is saved under).
                let already = isToday && free.contains { $0.start <= now && $0.end >= block.end }
                modelFacts.append(already
                    ? "Suggested: work on “\(todo.name)” in that time."
                    : "Suggested: work on “\(todo.name)” from \(time(block.start)) to \(time(block.end)).")
            } else if forecast.level != .light, let slot = offering(hard: false, urgent: false).max(by: { $0.duration < $1.duration }) {
                let block = DateInterval(start: slot.start, duration: min(slot.duration, DayForecast.maximumBlock))
                plan = Plan(slot: block, todo: nil, alternatives: [],
                            question: "Keep \(Formats.range(block.start, block.end, calendar: calendar)) for focused work?")
            }
        }

        return DayBrief(
            day: midnight,
            headline: headline,
            gist: gist,
            relief: relief,
            facts: Array(facts.prefix(4)),
            segments: segments,
            nowFraction: isToday ? fraction(now) : nil,
            windowStart: dayStart,
            windowEnd: dayEnd,
            plan: plan,
            modelFacts: modelFacts,
        )
    }

    /// The shape of the day, then the way through its packed or busy part. Saying
    /// "packed" alone tells you nothing you don't know; what helps is where it gives.
    /// So the headline always goes on to the first break of 15 minutes or more, or to
    /// when the day opens up:
    ///
    /// - "Packed morning, then free from 12 PM." (nothing booked after)
    /// - "Packed morning, busy afternoon." + "First break 10:30 AM, 15 min."
    /// - "Busy all day." + "First break 1–2:30 PM."
    /// - "Packed from here on." + "Booked until 9 PM."
    ///
    /// Returns the first sentence and, when there is one, the second; and, when the
    /// second is "Booked until…", that time, so the facts don't repeat it.
    static func headline(ahead: [CalendarItem], from: Date, dayStart: Date, dayEnd: Date, rest: [DateInterval] = [], isToday: Bool,
                         bookedEarlier: Bool = true, calendar: Calendar) -> (gist: String, relief: String?, until: Date?) {
        let gist = shape(ahead: ahead, from: from, dayStart: dayStart, dayEnd: dayEnd, rest: rest, isToday: isToday,
                         bookedEarlier: bookedEarlier, calendar: calendar)
        let words = partWords(ahead: ahead, from: from, dayStart: dayStart, dayEnd: dayEnd, rest: rest, calendar: calendar)
        guard let heavy = words.first(where: { $0.word == "packed" || $0.word == "busy" }) else { return (gist, nil, nil) }
        let busy = Self.booked(ahead, from: from, until: dayEnd).filter { $0.end > heavy.start }
        guard var end = busy.first?.end else { return (gist, nil, nil) }
        func time(_ date: Date) -> String { Formats.time(date, calendar: calendar) }
        let shortest: TimeInterval = 15 * 60  // anything shorter isn't a break
        for next in busy.dropFirst() {
            let gap = next.start.timeIntervalSince(end)
            // "First break", not "Free": the card's FREE row is the longest stretch,
            // often a different one, and "Free 12–1 PM" over "FREE 4:30–7 PM" read
            // as a contradiction.
            if gap >= minimumPlan { return (gist, "First break \(Formats.range(end, next.start, calendar: calendar)).", nil) }
            if gap >= shortest { return (gist, "First break \(time(end)), \(Int(gap / 60)) min.", nil) }
            end = max(end, next.end)
        }
        // Nothing booked after `end`.
        let left = dayEnd.timeIntervalSince(end)
        if left >= minimumPlan {
            // "Busy until 9 PM" starts now; after a night up, the evening is still hours off.
            if Set(words.map(\.word)).count == 1, rest.isEmpty || words[0].start <= from { return ("\(words[0].word.capitalizedFirst) until \(time(end)), then free.", nil, nil) }
            var kept = words
            while kept.last?.word == "open" { kept.removeLast() }
            return (phrase(kept).capitalizedFirst + ", then free from \(time(end)).", nil, nil)
        }
        if left >= shortest { return (gist, "First break \(time(end)), \(Int(left / 60)) min.", nil) }
        // Booked to (nearly) the end of the day. "No break before 10:52 PM" read as if a
        // break came at 10:52, eight minutes before the day ended. Said to when the last
        // thing really ends, past the day's end too: a 6 PM–2 AM shift said "Booked
        // until 11 PM" beside NO BREAK "6 PM–2 AM".
        let last = max(end, ahead.filter { $0.start < end }.map(\.end).max() ?? end)
        return (gist, "Booked until \(time(last)).", last)
    }

    /// "Packed morning, open afternoon." Each part of the day that's still ahead gets a
    /// word for how much of it is booked: packed (70%+), busy (40%+), light (10%+),
    /// open. The cut-offs are our choice.
    static func shape(ahead: [CalendarItem], from: Date, dayStart: Date, dayEnd: Date, rest: [DateInterval] = [], isToday: Bool,
                      bookedEarlier: Bool = true, calendar: Calendar) -> String {
        // "else" only if something was booked earlier today.
        if ahead.isEmpty { return isToday ? (bookedEarlier ? "Nothing else booked today." : "Nothing booked today.") : "Nothing booked. A free day." }
        let words = partWords(ahead: ahead, from: from, dayStart: dayStart, dayEnd: dayEnd, rest: rest, calendar: calendar)
        guard !words.isEmpty else { return isToday ? "Almost done for today." : "Nothing booked. A free day." }
        if Set(words.map(\.word)).count == 1, words.count > 1 {
            let word = words[0].word
            // Today it describes what's left, so not "all day": a busy morning may
            // already be behind you.
            if isToday { return "\(word.capitalizedFirst) from here on." }
            return word == "open" ? "Mostly open." : "\(word.capitalizedFirst) all day."
        }
        return phrase(words).capitalizedFirst + "."
    }

    /// Morning, afternoon and evening, the part of each still ahead (an hour or more),
    /// with a word for how booked it is. A part you'd mostly sleep through after a night
    /// up is left out, unless something starts in it: "open morning" isn't true of it.
    static func partWords(ahead: [CalendarItem], from: Date, dayStart: Date, dayEnd: Date, rest: [DateInterval] = [],
                          calendar: Calendar) -> [(part: String, word: String, start: Date)] {
        let midnight = calendar.startOfDay(for: dayStart)
        func at(_ hour: Int) -> Date { calendar.date(byAdding: .hour, value: hour, to: midnight) ?? midnight }
        let parts: [(name: String, start: Date, end: Date)] = [
            ("morning", dayStart, max(dayStart, at(12))),
            ("afternoon", max(dayStart, at(12)), min(dayEnd, at(17))),
            ("evening", min(dayEnd, at(17)), dayEnd),
        ]
        let busy = Self.booked(ahead, from: from, until: nil)
        var words: [(part: String, word: String, start: Date)] = []
        for part in parts {
            let start = max(part.start, from)
            guard part.end.timeIntervalSince(start) >= 3600 else { continue }
            func time(in intervals: [DateInterval]) -> TimeInterval {
                intervals.reduce(0.0) { sum, interval in
                    let s = max(interval.start, start), e = min(interval.end, part.end)
                    return e > s ? sum + e.timeIntervalSince(s) : sum
                }
            }
            if time(in: rest) >= part.end.timeIntervalSince(start) / 2,
               !ahead.contains(where: { $0.start >= start && $0.start < part.end }) { continue }
            let taken = time(in: busy)
            let share = taken / part.end.timeIntervalSince(start)
            let word = share >= 0.7 ? "packed" : share >= 0.4 ? "busy" : share >= 0.1 ? "light" : "open"
            words.append((part.name, word, start))
        }
        return words
    }

    /// The booked time from `from` on, overlapping events merged.
    static func booked(_ items: [CalendarItem], from: Date, until end: Date?) -> [DateInterval] {
        DayForecast.merged(items.compactMap { item in
            let start = max(item.start, from), stop = min(item.end, end ?? item.end)
            return stop > start ? DateInterval(start: start, end: stop) : nil
        })
    }

    /// "packed morning, open afternoon and evening": neighbouring parts with the same
    /// word share it.
    /// "Work 9 AM–5 PM, then free." "Work until 5 PM, then a light evening." "Open morning, then work from 3 PM." Nil when there's
    /// no work left in the day.
    static func aroundWork(_ work: [DateInterval], ahead: [CalendarItem], from: Date, dayStart: Date, dayEnd: Date,
                           calendar: Calendar) -> String? {
        guard let shift = work.first(where: { $0.end > from }) else { return nil }
        func time(_ date: Date) -> String { Formats.time(date, calendar: calendar) }
        // A late shift, still two hours off or more: the time before it is the part of the
        // day to say. Before a morning start it's getting ready.
        if calendar.component(.hour, from: shift.start) >= 12, shift.start.timeIntervalSince(from) >= 2 * 3600 {
            let before = partWords(ahead: ahead, from: from, dayStart: dayStart, dayEnd: shift.start, calendar: calendar)
            let words = before.isEmpty ? "Free" : phrase(before).capitalizedFirst
            return "\(words), then work from \(time(shift.start))."
        }
        let hours = shift.start > from ? "Work \(Formats.range(shift.start, shift.end, calendar: calendar))" : "Work until \(time(shift.end))"
        let later = ahead.filter { $0.end > shift.end }
        let after = partWords(ahead: later, from: shift.end, dayStart: dayStart, dayEnd: dayEnd, calendar: calendar)
        guard !after.isEmpty else { return hours + "." }
        guard !after.allSatisfy({ $0.word == "open" }) else { return hours + ", then free." }
        let rest = phrase(after)
        return hours + ", then \(rest.hasPrefix("open") ? "an" : "a") \(rest)."
    }

    static func phrase(_ words: [(part: String, word: String, start: Date)]) -> String {
        var runs: [(word: String, parts: [String])] = []
        for entry in words {
            if let last = runs.last, last.word == entry.word {
                runs[runs.count - 1].parts.append(entry.part)
            } else {
                runs.append((entry.word, [entry.part]))
            }
        }
        return runs.map { "\($0.word) \($0.parts.joined(separator: " and "))" }.joined(separator: ", ")
    }
}

/// Checks a sentence a language model wrote about someone's day before it's shown.
///
/// The model may only reword facts it was given. So every time, duration and quoted
/// name in what it wrote must appear in those facts, it must be short, and it must not
/// drift into health or feelings (Runa makes no such claims). Anything that fails is
/// thrown away and the rule-written headline is shown instead.
public enum BriefCheck {
    public static let maximumLength = 160

    static let bannedWords: Set<String> = [
        "stress", "stressful", "stressed", "anxiety", "anxious", "burnout", "burn", "exhausted",
        "exhausting", "exhaustion", "tired", "fatigue", "health", "healthy", "sleep", "rest",
        "overwhelm", "overwhelmed", "overwhelming", "wellbeing", "self-care", "mental", "therapy",
        "doctor", "medical",
    ]

    static let firstPersonWords: Set<String> = [
        "i", "i'm", "i've", "i'd", "i'll", "me", "my", "mine", "we", "we're", "we've", "our",
    ]

    /// Strips wrapping quotes, stray bullets, and extra whitespace from a model sentence.
    public static func clean(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while let first = result.first, ["-", "•", "*"].contains(first),
              result.dropFirst().first == " " {
            result = result.dropFirst(2).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let quotePairs: [(Character, Character)] = [("\"", "\""), ("\u{201C}", "\u{201D}")]
        for (open, close) in quotePairs {
            if result.count >= 2, result.first == open, result.last == close {
                result = String(result.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return result.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// True if `token` is in `source` and not just the tail of a longer number
    /// ("2pm" mustn't match inside "12pm").
    static func appears(_ token: String, in source: String) -> Bool {
        var searchStart = source.startIndex
        while let found = source.range(of: token, range: searchStart..<source.endIndex) {
            if found.lowerBound == source.startIndex || !source[source.index(before: found.lowerBound)].isNumber {
                return true
            }
            searchStart = source.index(after: found.lowerBound)
        }
        return false
    }

    /// Removes quoted spans (`“...”` and `"..."`) so voice checks don't reject a user's
    /// own event title like `“My review”` or `“Go team!”`.
    static func withoutQuotes(_ text: String) -> String {
        var result = text
        for pattern in ["\u{201C}[^\u{201D}]*\u{201D}", "\"[^\"]*\""] {
            result = result.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        return result
    }

    public static func isGrounded(_ text: String, facts: [String]) -> Bool {
        let trimmed = clean(text)
        guard !trimmed.isEmpty, trimmed.count <= maximumLength else { return false }
        let source = facts.joined(separator: " ")
        let unquoted = withoutQuotes(trimmed)
        // Runa's voice: no exclamation marks, no em dashes, and no first person outside quotes.
        guard !unquoted.contains("!"), !unquoted.contains("\u{2014}") else { return false }
        let lower = trimmed.lowercased()
        let words = Set(lower.split(whereSeparator: { !$0.isLetter && $0 != "-" }).map(String.init))
        guard words.isDisjoint(with: bannedWords) else { return false }
        let voiceWords = Set(unquoted.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            .split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init))
        guard voiceWords.isDisjoint(with: firstPersonWords) else { return false }
        // Times (9 AM, 2:30 PM, 14:30) and durations (2h, 45m) must come from the facts.
        // Compared without spaces, dots or case, so "9am" matches "9 AM".
        func normal(_ text: some StringProtocol) -> String {
            text.lowercased().filter { !$0.isWhitespace && $0 != "." }
        }
        let normalSource = normal(source)
        let pattern = #"\d{1,2}(:\d{2})?\s?[aApP]\.?[mM]\.?|\d{1,2}:\d{2}|\d+(\.\d+)?h|\d+m"#
        guard let regex = Patterns.regex(pattern) else { return false }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        for match in regex.matches(in: trimmed, range: range) {
            guard let r = Range(match.range, in: trimmed), appears(normal(trimmed[r]), in: normalSource) else { return false }
        }
        // Quoted names (curly or straight), too.
        for quoted in trimmed.components(separatedBy: "\u{201C}").dropFirst() {
            guard let name = quoted.components(separatedBy: "\u{201D}").first, source.contains(name) else { return false }
        }
        let straightParts = trimmed.components(separatedBy: "\"")
        if straightParts.count >= 3 {
            for index in stride(from: 1, to: straightParts.count - 1, by: 2) {
                let name = straightParts[index]
                guard !name.isEmpty, source.contains(name) else { return false }
            }
        }
        // And the times have to make sense together. Each one above can be real while
        // the sentence still isn't: "Work Out, 5 PM to 5 PM. Then 6 hours, 4:51 PM to
        // 10:52 PM, packed." (a tester's phone, Dec 12; the model was told only that
        // Work Out runs until 5 PM).
        return timesGoForward(in: trimmed, matches: regex.matches(in: trimmed, range: range))
    }

    /// A day read out loud goes forward in time, and a range ends after it starts. So
    /// the times in a sentence may never go back, and "5 PM to 5 PM" is out.
    static func timesGoForward(in text: String, matches: [NSTextCheckingResult]) -> Bool {
        var last: (minutes: Int, end: String.Index)?
        for match in matches {
            guard let r = Range(match.range, in: text), let time = clock(text[r]) else { continue }
            var minutes = time.minutes
            if let previous = last {
                // A bare "4:30" (as in "4:30–6 PM") has no AM or PM: read it forward.
                if time.bare, minutes < 12 * 60, minutes < previous.minutes, minutes + 12 * 60 >= previous.minutes {
                    minutes += 12 * 60
                }
                // Past midnight: "10 PM to 12 AM".
                if minutes < previous.minutes, minutes < 5 * 60, previous.minutes >= 18 * 60 { minutes += 24 * 60 }
                if minutes < previous.minutes { return false }
                if minutes == previous.minutes {
                    let between = text[previous.end..<r.lowerBound].trimmingCharacters(in: .whitespaces).lowercased()
                    if ["to", "–", "-", "until", "till"].contains(between) { return false }
                }
            }
            last = (minutes, r.upperBound)
        }
        return true
    }

    /// Minutes after midnight for a time like "9am", "2:30 PM" or "14:30", and whether
    /// it had no AM or PM. Nil for a duration ("2h", "45m").
    static func clock(_ token: some StringProtocol) -> (minutes: Int, bare: Bool)? {
        let text = token.lowercased().filter { !$0.isWhitespace && $0 != "." }
        let pm = text.hasSuffix("pm"), am = text.hasSuffix("am")
        let digits = pm || am ? String(text.dropLast(2)) : text
        guard pm || am || digits.contains(":") else { return nil }
        let parts = digits.split(separator: ":")
        guard let first = parts.first, let hour = Int(first), hour <= 23 else { return nil }
        let minute = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
        let hour24 = pm ? hour % 12 + 12 : am ? hour % 12 : hour
        return (hour24 * 60 + minute, !(pm || am))
    }
}
