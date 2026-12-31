import Foundation

/// One calendar event, reduced to what Runa needs. The app builds these from
/// EventKit; keeping them plain makes the forecast testable without a calendar.
public struct CalendarItem: Equatable, Sendable {
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    /// Set when the on-device model read the title as personal or as a deadline. It can
    /// only add to what the word lists catch, never clear them: when in doubt, private.
    public var flaggedPrivate: Bool
    public var flaggedDeadline: Bool
    /// Set when the on-device model read the title as taking medicine (it catches drug
    /// names, which no word list can).
    public var flaggedMedicine: Bool
    /// Set when *you* said it isn't private or isn't a deadline. Your word beats the
    /// word lists and the model ("Doctor Who night" is not an appointment).
    public var notPrivate: Bool
    public var notDeadline: Bool

    public init(title: String, start: Date, end: Date, isAllDay: Bool = false,
                flaggedPrivate: Bool = false, flaggedDeadline: Bool = false, flaggedMedicine: Bool = false,
                notPrivate: Bool = false, notDeadline: Bool = false) {
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.flaggedPrivate = flaggedPrivate
        self.flaggedDeadline = flaggedDeadline
        self.flaggedMedicine = flaggedMedicine
        self.notPrivate = notPrivate
        self.notDeadline = notDeadline
    }

    /// Words that usually mark something you must hand in or perform.
    /// A plain word list for now; the on-device model can read messier titles later.
    static let deadlineWords: Set<String> = [
        "due", "deadline", "exam", "midterm", "final", "quiz", "test",
        "presentation", "submit", "submission",
    ]

    /// Whole words only, so "contest" or "latest" don't count as a test.
    /// Runa's own focus blocks never are: "Focus · Test Runa" is time you set aside,
    /// not a test (it was counted as one more thing due, Dec 12).
    public var looksLikeDeadline: Bool {
        !isPrivate && !notDeadline && !title.hasPrefix("Focus · ")
            && (flaggedDeadline || reading.deadline)
    }

    /// What to call the thing that has to be ready, in one word: "midterm", "exam". "deadline"
    /// when the title only says it's due, or the model caught it.
    var deadlineWord: String {
        let words = title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        return words.first { ["exam", "midterm", "final", "quiz", "test", "presentation"].contains($0) } ?? "deadline"
    }

    /// Words that mark health and other personal appointments.
    static let privateWords: Set<String> = [
        "doctor", "dr", "dentist", "dental", "orthodontist", "therapy", "therapist",
        "counseling", "counselling", "counselor", "counsellor", "psychiatrist", "psychologist",
        "medical", "clinic", "hospital", "physio", "physiotherapy", "chiropractor",
        "pharmacy", "prescription", "optometrist", "dermatologist", "gyno", "obgyn",
        "checkup", "surgery", "vaccine", "vaccination", "bloodwork",
    ]

    /// Words for taking medicine. Not "medicine" or "med" on their own: "Internal
    /// Medicine" and "Med-Surg lecture" are a rotation and a class, so "medicine" counts
    /// only as "take medicine" or "medicine time".
    static let medicineWords: Set<String> = [
        "meds", "medication", "medications", "pill", "pills", "insulin", "inhaler", "dose", "doses",
    ]

    /// Words for plainly everyday things. A title made only of these is never private on the
    /// model's word: on Dec 21 it read "Gym" as a personal appointment, and Today said
    /// "Private" where it should have said Gym.
    static let everydayWords: Set<String> = [
        "gym", "workout", "exercise", "training", "run", "running", "jog", "walk", "hike", "bike", "ride", "cycling",
        "swim", "swimming", "yoga", "pilates", "spin", "lift", "lifting", "weights", "cardio", "stretch", "climbing",
        "tennis", "basketball", "soccer", "football", "golf", "practice", "match", "game",
        "groceries", "grocery", "shopping", "errands", "laundry", "cleaning", "clean", "cooking", "cook", "meal", "prep",
        "breakfast", "brunch", "lunch", "dinner", "coffee", "commute", "haircut", "barber",
        "work", "shift", "class", "lecture", "lab", "study", "library", "meeting", "standup",
        "dog", "park", "movie", "party", "birthday", "flight", "church",
    ]

    /// Whether a title is only everyday words, up to "with" or "at" (so "Gym with Sam" and
    /// "Lunch at Joe's" count, and "Yoga for grief" doesn't). A health word anywhere in it
    /// still makes it private: the word lists are read first.
    public static func isEveryday(_ title: String) -> Bool {
        let words = title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        let named = words.prefix { !["with", "w", "at"].contains($0) }
        guard named.contains(where: { everydayWords.contains($0) }) else { return false }
        return named.allSatisfy { everydayWords.contains($0) || ["the", "a", "my", "and", "in", "morning", "evening", "early", "late", "day"].contains($0) }
    }

    /// Words for time you spend with people, or in a place. You turn up to these; there's
    /// nothing to hand in.
    static let meetingWords: Set<String> = [
        "meeting", "standup", "sync", "checkin", "catchup", "review", "retro", "huddle", "planning", "call", "chat",
        "class", "lecture", "seminar", "lab", "session", "sessions", "shift",
        "breakfast", "brunch", "lunch", "dinner", "coffee", "drinks", "party", "birthday",
    ]

    /// Whether a title is a meeting, a class or a meal, which is never a deadline on the model's
    /// word alone. On Dec 24 it read "Team standup" as one, and three ordinary days turned heavy.
    ///
    /// Goes by the last word before "with", "at" or "about", which is what the thing is: a
    /// "Stats class" is a class, and a "Class project" is a project. The word lists still catch
    /// "Class presentation" and "Lab report due", and so can you.
    public static func isMeeting(_ title: String) -> Bool {
        if isEveryday(title) || EventNeeds.isSwap(title) { return true }
        let low = title.lowercased()
            .replacingOccurrences(of: "stand-up", with: "standup").replacingOccurrences(of: "stand up", with: "standup")
            .replacingOccurrences(of: "check-in", with: "checkin").replacingOccurrences(of: "check in", with: "checkin")
            .replacingOccurrences(of: "catch-up", with: "catchup").replacingOccurrences(of: "catch up", with: "catchup")
        if low.hasPrefix("1:1") || low.hasSuffix("1:1") { return true }
        let first = low.split(whereSeparator: { ":(–—|".contains($0) }).first.map(String.init) ?? low
        let words = first.split(whereSeparator: { !$0.isLetter }).map(String.init)
        guard let last = words.prefix(while: { !["with", "w", "at", "about"].contains($0) }).last else { return false }
        return meetingWords.contains(last)
    }

    private var mentionsMedicine: Bool {
        flaggedMedicine || reading.medicine
    }

    /// Health and other personal appointments, anything about medicine, and what you marked.
    /// What it means: never sent off the phone, never asked about, never learned from. Its time
    /// counts as busy and it's shown by name like everything else. Runa used to write "Private"
    /// over the name, and on the model's guess: that hid a workout from the person whose workout
    /// it was, and kept nothing from anyone else (the owner, Dec 28).
    public var isPrivate: Bool {
        !notPrivate && (flaggedPrivate || mentionsMedicine || reading.personal)
    }

    /// Taking medicine ("Meds", "Take pills", "Insulin"): private, and it takes no time.
    /// It isn't counted as busy or as load and doesn't split free time, because a
    /// calendar's default hour-long event for a pill would otherwise take an hour of
    /// free time every day. Runa never moves it, suggests around it, reminds you of it
    /// or asks whether you took it: that's a medical job, and the Health app's.
    ///
    /// Only up to an hour, so a class or a shift with one of these words ("Medication
    /// lab", 2–5 PM) still counts as busy (and stays private); never when you've said
    /// the event isn't private.
    public var isMedicine: Bool {
        !notPrivate && !isAllDay && end.timeIntervalSince(start) <= 60 * 60 && mentionsMedicine
    }

    /// The title reduced to a stable key, so "Stats Lecture" each week is the same
    /// kind of event: lowercased letters only, numbers and punctuation dropped.
    public var kindKey: String {
        reading.key
    }

    private var reading: TitleWords { TitleWords.reading(title) }

    /// One copy of each event, in the order given. The same meeting often sits on two
    /// calendars (an invitation on a work account and a copy on iCloud, or a shared
    /// family calendar), and listed twice it reads as two things to go to: Home listed
    /// "Quarterly planning review" twice and counted it twice under Events, and Week drew
    /// it in two columns side by side. Same title (ignoring case and outer spaces), same
    /// start and end. Booked time was never doubled (overlaps are merged), only the lists.
    ///
    /// All day, it's the same days and the same name for them (`dayName`). Each account brings
    /// its own holiday calendar and spells the days its own way, so New Year's Day was there
    /// four times.
    public static func unique(_ items: [CalendarItem], calendar: Calendar = .current) -> [CalendarItem] {
        var found: [CalendarItem] = [], places: [String: Int] = [:]
        for item in items {
            let key: String
            if item.isAllDay {
                // It ends at the last second of its last day, or at the midnight after.
                let last = max(item.start, item.end.addingTimeInterval(-1))
                key = "\(dayName(item.title))|\(calendar.startOfDay(for: item.start).timeIntervalSinceReferenceDate)|\(calendar.startOfDay(for: last).timeIntervalSinceReferenceDate)"
            } else {
                let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                key = "\(title)|\(item.start.timeIntervalSinceReferenceDate)|\(item.end.timeIntervalSinceReferenceDate)"
            }
            if let place = places[key] {
                // "New Year's Day" reads better than "New Year's Day (Regional Holiday)".
                if item.isAllDay, found[place].title.contains("("), !item.title.contains("(") { found[place] = item }
            } else {
                places[key] = found.count
                found.append(item)
            }
        }
        return found
    }

    // MARK: The name of a day

    /// Whether you hid events with this name. A holiday is hidden however another calendar spells
    /// it: hiding one copy brought up the next one.
    /// - Parameter kinds: the `kindKey` of each event you hid.
    public func isHidden(by kinds: Set<String>) -> Bool {
        if kinds.isEmpty { return false }
        if kinds.contains(kindKey) { return true }
        guard isAllDay else { return false }
        let name = Self.dayName(title)
        return kinds.contains { Self.dayName($0) == name }
    }

    /// What an all-day event is called, without the ways calendars spell it differently:
    /// "New Year\u{2019}s Day", "New Years Day" and "New Year's Day (Regional Holiday)" are one day.
    /// Only for comparing two events on the same date.
    static func dayName(_ title: String) -> String {
        var text = title.lowercased()
        // "(observed)", "(Regional Holiday)": the kind of day off. "(at Mom's)" stays.
        while let open = text.firstIndex(of: "("), let close = text[open...].firstIndex(of: ")") {
            let inside = text[text.index(after: open)..<close]
            let isKind = inside.split { !$0.isLetter }.contains { dayKinds.contains(String($0)) }
            text.replaceSubrange(open...close, with: isKind ? " " : " \(inside) ")
        }
        text.removeAll { "'\u{2019}\u{2018}\u{02BC}`.".contains($0) }
        var words: [String] = []
        for word in text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init) {
            // "new year s day", from a `kindKey`.
            if word == "s", let last = words.popLast() { words.append(last + "s") } else { words.append(word) }
        }
        words = words.map { $0 == "st" ? "saint" : $0 }
        // "Maya's 30th birthday" and "Maya's birthday".
        if let birthday = words.firstIndex(of: "birthday"), birthday > 0, words[birthday - 1].first?.isNumber == true { words.remove(at: birthday - 1) }
        while words.count > 1, let last = words.last, last == "day" || dayKinds.contains(last) { words.removeLast() }
        guard !words.isEmpty else { return title.lowercased() }
        let name = words.joined(separator: " ")
        return otherNames[name] ?? name
    }

    private static let dayKinds: Set<String> = ["observed", "observance", "holiday", "substitute", "regional", "federal", "public", "bank", "national"]

    /// Days that calendars call by different names altogether.
    private static let otherNames = [
        "new year": "new years", "mlk": "martin luther king", "mlk jr": "martin luther king", "martin luther king jr": "martin luther king",
        "dr martin luther king jr": "martin luther king", "birthday of martin luther king jr": "martin luther king",
        "washingtons birthday": "presidents", "george washingtons birthday": "presidents", "president": "presidents",
        "saint valentines": "valentines", "easter sunday": "easter", "juneteenth national independence": "juneteenth",
        "fourth of july": "independence", "4th of july": "independence",
    ]
}

/// What the word lists make of a title, worked out once per title and kept. Every card
/// asks whether every event is private, medicine or a deadline, several times each, and
/// splitting the same titles into words again was most of the time a week took to read.
struct TitleWords: Sendable {
    let key: String
    let deadline: Bool
    let medicine: Bool
    let personal: Bool

    init(_ title: String) {
        let words = title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        key = words.joined(separator: " ")
        deadline = words.contains { CalendarItem.deadlineWords.contains($0) }
        medicine = words.contains { CalendarItem.medicineWords.contains($0) }
            || (words.contains("medicine") && words.contains { ["take", "taking", "time"].contains($0) })
        personal = words.contains { CalendarItem.privateWords.contains($0) }
    }

    static func reading(_ title: String) -> TitleWords { kept.reading(title) }

    private static let kept = Kept()

    /// Kept in memory only, and emptied if it ever grows past a few thousand titles.
    private final class Kept: @unchecked Sendable {
        private let lock = NSLock()
        private var known: [String: TitleWords] = [:]

        func reading(_ title: String) -> TitleWords {
            lock.lock()
            defer { lock.unlock() }
            if let words = known[title] { return words }
            let words = TitleWords(title)
            if known.count > 4000 { known.removeAll() }
            known[title] = words
            return words
        }
    }
}

/// How much longer your tasks take than you estimate, learned from your own log.
///
/// Starts from a general assumption (people tend to underestimate; Buehler, Griffin &
/// Ross, 1994) and moves toward your own numbers as rated tasks arrive. With few tasks,
/// one odd day can't swing it; by about 20 tasks it is mostly yours. Averaged on a log
/// scale so a task that ran 2× and one that ran 0.5× cancel out, and each ratio is capped
/// at 4× either way in case a timer was left running.
public struct TimeMultiplier: Equatable, Sendable {
    public static let generalAssumption = 1.25
    /// How many tasks the general assumption counts as.
    public static let priorWeight = 5.0

    public let value: Double
    public let sampleSize: Int

    public static func estimate(from records: [TaskRecord]) -> TimeMultiplier {
        let ratios = records.compactMap(\.timeRatio).filter { $0 > 0 }.map { min(max($0, 0.25), 4) }
        let logSum = ratios.reduce(0) { $0 + log($1) }
        let value = exp((logSum + priorWeight * log(generalAssumption)) / (Double(ratios.count) + priorWeight))
        return TimeMultiplier(value: value, sampleSize: ratios.count)
    }

    public var note: String {
        let x = sampleSize == 0 ? "1.25" : String(format: "%.1f", value)
        switch sampleSize {
        case 0:
            return "Until you've timed a few tasks, Runa assumes things take \(x)× your estimate. Most people underestimate."
        case 1..<Calibration.minimumSample:
            return "Your tasks run about \(x)× your estimates. That's from \(sampleSize) tasks, mixed with a general guess until there are more."
        default:
            return "Your tasks run about \(x)× your estimates, based on \(sampleSize) tasks."
        }
    }
}

public enum LoadLevel: String, Sendable, CaseIterable {
    case light, steady, heavy

    var raised: LoadLevel { self == .light ? .steady : .heavy }
}

/// A day's load as time required ÷ time available: the time-pressure view of workload
/// used in human factors (Hendy, Liao & Milgram, 1997). Here "required" is what's booked
/// inside your waking hours plus your to-dos' share of that day, and "available" is
/// those waking hours.
public struct DayForecast: Equatable, Sendable {
    /// Added to the score for each pair of events with no break between them (up to 5).
    /// Our weight, not a published number: switching has a real cost (Mark, Gudith &
    /// Klocke, 2008), but how much it adds to a day is something Runa learns per person.
    public static let switchCost = 0.03
    /// Added for each free gap under 30 minutes (up to 5): time too short for focus.
    public static let gapCost = 0.02
    /// Free time shorter than this isn't worth protecting.
    public static let minimumBlock: TimeInterval = 45 * 60
    public static let maximumBlock: TimeInterval = 120 * 60

    public let day: Date
    public let requiredMinutes: Int
    /// Calendar time only (merged, inside the window), without weights or to-dos.
    public let bookedMinutes: Int
    /// The to-dos' share of this day, weighted by difficulty (see `TodoLoad`).
    public let todoMinutes: Int
    public let availableMinutes: Int
    public let ratio: Double
    /// The ratio plus a small cost for switching: what levels and learning use.
    public let score: Double
    public let backToBack: Int
    public let shortGaps: Int
    public let level: LoadLevel
    /// Why a heavy day is heavy, when its booked hours alone don't say it: "midterm",
    /// "to-dos" or "no breaks". Nil when the hours do, or the day isn't heavy. A reading you
    /// can see the reason for is one you can judge for yourself ("make clear why the system
    /// did what it did", guideline 11 in Amershi et al., 2019).
    public let heavyBecause: String?
    public let eventCount: Int
    public let privateCount: Int
    public let deadlines: [CalendarItem]
    public let longestFree: DateInterval?
    /// Every free stretch of 30 minutes or more, in order.
    public let freeBlocks: [DateInterval]
    /// Your work hours that day, if you've set them: never counted, and not free unless
    /// you fit things in there.
    public let work: [DateInterval]
    /// The hours after a night up (`NightRest`): never free, never counted, never mentioned.
    public let rest: [DateInterval]
    public let suggestedBlock: DateInterval?
    public let multiplier: TimeMultiplier

    /// - Parameters:
    ///   - notBefore: for today's card, the current time, so only the rest of the day counts.
    public static func make(
        day: Date,
        items: [CalendarItem],
        records: [TaskRecord],
        dayStartHour: Int,
        dayEndHour: Int,
        notBefore: Date? = nil,
        profile: LoadProfile = .general,
        todoMinutes: Double = 0,
        work: [DateInterval] = [],
        fitsAtWork: Bool = false,
        rest: [DateInterval] = [],
        calendar: Calendar
    ) -> DayForecast {
        let midnight = calendar.startOfDay(for: day)
        var windowStart = calendar.date(byAdding: .hour, value: dayStartHour, to: midnight) ?? midnight
        var windowEnd = calendar.date(byAdding: .hour, value: dayEndHour, to: midnight) ?? midnight
        if windowEnd <= windowStart { windowEnd = windowStart.addingTimeInterval(16 * 3600) }
        if let notBefore { windowStart = min(max(windowStart, notBefore), windowEnd) }
        // Taking medicine takes no time (`CalendarItem.isMedicine`).
        let counted = items.filter { !$0.isMedicine }

        // Each event's time inside the window.
        let timed: [(item: CalendarItem, interval: DateInterval)] = counted.filter { !$0.isAllDay }.compactMap { item in
            let start = max(item.start, windowStart), end = min(item.end, windowEnd)
            return end > start ? (item: item, interval: DateInterval(start: start, end: end)) : nil
        }
        // Booked time, with overlapping events merged so nothing counts twice.
        let busy = merged(timed.map { $0.interval })
        // Events you've rated as heavy count for more, light ones for less.
        let adjustment = timed.reduce(0.0) { sum, entry in
            entry.item.isPrivate ? sum : sum + (profile.weight(for: entry.item.kindKey) - 1) * entry.interval.duration
        }
        let booked = busy.reduce(0) { $0 + $1.duration }
        let required = max(0, booked + adjustment + max(0, todoMinutes) * 60)
        let available = windowEnd.timeIntervalSince(windowStart)
        // Nothing left of the day (it's past its end): nothing left to carry. It used to
        // count as full, so late at night an empty today read heavy on Week.
        let ratio = available > 0 ? required / available : 0

        // Switching: events with no break between them, and free gaps too short to use.
        let sorted = timed.map { $0.interval }.sorted { $0.start < $1.start }
        let backToBack = zip(sorted, sorted.dropFirst()).filter { pair in
            let gap = pair.1.start.timeIntervalSince(pair.0.end)
            return gap >= 0 && gap <= 5 * 60
        }.count
        let shortGaps = zip(busy, busy.dropFirst()).filter { pair in
            let gap = pair.1.start.timeIntervalSince(pair.0.end)
            return gap > 0 && gap < 30 * 60
        }.count
        let score = ratio + switchCost * Double(min(backToBack, 5)) + gapCost * Double(min(shortGaps, 5))

        // The longest stretch of free time between commitments.
        var longest: DateInterval?
        var freeBlocks: [DateInterval] = []
        var cursor = windowStart
        func inside(_ times: [DateInterval]) -> [DateInterval] {
            times.compactMap { time in
                let start = max(time.start, windowStart), end = min(time.end, windowEnd)
                return end > start ? DateInterval(start: start, end: end) : nil
            }
        }
        let atWork = inside(work), resting = inside(rest)
        for interval in merged(busy + (fitsAtWork ? [] : atWork) + resting) + [DateInterval(start: windowEnd, duration: 0)] {
            if interval.start > cursor {
                let gap = DateInterval(start: cursor, end: interval.start)
                if gap.duration > (longest?.duration ?? 0) { longest = gap }
                if gap.duration >= 30 * 60 { freeBlocks.append(gap) }
            }
            cursor = max(cursor, interval.end)
        }

        let deadlines = counted.filter(\.looksLikeDeadline)
        var level = profile.level(for: score)
        if !deadlines.isEmpty { level = level.raised }

        // What has to be there for the day to read heavy, the first of these that does.
        var why: String?
        if level == .heavy {
            let hoursOnly = available > 0 ? max(0, booked + adjustment) / available : 0
            if profile.level(for: score) != .heavy {
                why = deadlines.first?.deadlineWord
            } else if profile.level(for: hoursOnly + score - ratio) != .heavy {
                why = "to-dos"
            } else if profile.level(for: hoursOnly) != .heavy {
                why = "no breaks"
            }
        }

        var block: DateInterval?
        if level != .light, let free = longest, free.duration >= minimumBlock {
            block = DateInterval(start: free.start, duration: min(free.duration, maximumBlock))
        }

        return DayForecast(
            day: midnight,
            requiredMinutes: Int(required / 60),
            bookedMinutes: Int(booked / 60),
            todoMinutes: Int(max(0, todoMinutes).rounded()),
            availableMinutes: Int(available / 60),
            ratio: ratio,
            score: score,
            backToBack: backToBack,
            shortGaps: shortGaps,
            level: level,
            heavyBecause: why,
            eventCount: counted.filter { !$0.isAllDay }.count,
            privateCount: counted.filter { !$0.isAllDay && $0.isPrivate }.count,
            deadlines: deadlines,
            longestFree: longest,
            freeBlocks: freeBlocks,
            work: atWork,
            rest: resting,
            suggestedBlock: block,
            multiplier: TimeMultiplier.estimate(from: records)
        )
    }

    static func merged(_ intervals: [DateInterval]) -> [DateInterval] {
        var result: [DateInterval] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = result.last, interval.start <= last.end {
                result[result.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                result.append(interval)
            }
        }
        return result
    }

    // MARK: Words for the card

    public func detail(calendar: Calendar) -> String {
        let percent = Int((ratio * 100).rounded())
        var parts: [String]
        if todoMinutes >= 15 {
            parts = ["\(Self.duration(bookedMinutes)) booked, plus about \(Self.duration(todoMinutes)) of to-dos, of \(Self.duration(availableMinutes)) awake (\(percent)%)."]
        } else {
            parts = ["\(Self.duration(requiredMinutes)) booked of \(Self.duration(availableMinutes)) awake (\(percent)%)."]
        }
        if let free = longestFree, free.duration >= 15 * 60 {
            parts.append("Longest free stretch: \(Self.duration(Int(free.duration / 60))) from \(Formats.time(free.start, calendar: calendar)).")
        } else {
            parts.append("No free stretch longer than 15 minutes.")
        }
        if backToBack >= 2 {
            parts.append("\(backToBack) back-to-back, so little time to reset.")
        }
        if let first = deadlines.first {
            let more = deadlines.count > 1 ? " and \(deadlines.count - 1) more" : ""
            parts.append("“\(first.title)”\(more) on this day.")
        }
        return parts.joined(separator: " ")
    }

    public func suggestion(calendar: Calendar) -> String? {
        guard let block = suggestedBlock else { return nil }
        return "Protect \(Formats.range(block.start, block.end, calendar: calendar)) for focused work?"
    }

    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m)m" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }
}
