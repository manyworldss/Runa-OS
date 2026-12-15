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
            && (flaggedDeadline || words.contains { Self.deadlineWords.contains($0) })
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

    private var mentionsMedicine: Bool {
        flaggedMedicine || words.contains { Self.medicineWords.contains($0) }
            || (words.contains("medicine") && words.contains { ["take", "taking", "time"].contains($0) })
    }

    /// Health and other personal appointments, and anything about medicine. Their time
    /// still counts as busy (you can't be elsewhere), but Runa never names them, asks
    /// about them, or learns from them.
    public var isPrivate: Bool {
        !notPrivate && (flaggedPrivate || mentionsMedicine || words.contains { Self.privateWords.contains($0) })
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
        words.joined(separator: " ")
    }

    private var words: [String] {
        title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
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

/// A day as the calendar has it, inside your waking hours: how much is booked, where
/// the free time is, and what's due. There is no score or level: Runa stopped
/// measuring people's days (Dec 15). What's booked and what's free are the facts the
/// rest of Runa plans around.
public struct DayForecast: Equatable, Sendable {
    /// The longest focus block Runa suggests in one go.
    public static let maximumBlock: TimeInterval = 120 * 60

    public let day: Date
    /// Calendar time only (merged, inside the window).
    public let bookedMinutes: Int
    /// The waking window (for today's card, what's left of it).
    public let availableMinutes: Int
    public let eventCount: Int
    public let privateCount: Int
    public let deadlines: [CalendarItem]
    public let longestFree: DateInterval?
    /// Every free stretch of 30 minutes or more, in order.
    public let freeBlocks: [DateInterval]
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
        calendar: Calendar
    ) -> DayForecast {
        let midnight = calendar.startOfDay(for: day)
        var windowStart = calendar.date(byAdding: .hour, value: dayStartHour, to: midnight) ?? midnight
        var windowEnd = calendar.date(byAdding: .hour, value: dayEndHour, to: midnight) ?? midnight
        if windowEnd <= windowStart { windowEnd = windowStart.addingTimeInterval(16 * 3600) }
        if let notBefore { windowStart = min(max(windowStart, notBefore), windowEnd) }
        // Taking medicine takes no time (`CalendarItem.isMedicine`).
        let counted = items.filter { !$0.isMedicine }

        // Each event's time inside the window, with overlapping events merged so
        // nothing counts twice.
        let busy = merged(counted.filter { !$0.isAllDay }.compactMap { item in
            let start = max(item.start, windowStart), end = min(item.end, windowEnd)
            return end > start ? DateInterval(start: start, end: end) : nil
        })
        let booked = busy.reduce(0) { $0 + $1.duration }
        let available = windowEnd.timeIntervalSince(windowStart)

        // The free stretches between commitments, and the longest of them.
        var longest: DateInterval?
        var freeBlocks: [DateInterval] = []
        var cursor = windowStart
        for interval in busy + [DateInterval(start: windowEnd, duration: 0)] {
            if interval.start > cursor {
                let gap = DateInterval(start: cursor, end: interval.start)
                if gap.duration > (longest?.duration ?? 0) { longest = gap }
                if gap.duration >= 30 * 60 { freeBlocks.append(gap) }
            }
            cursor = max(cursor, interval.end)
        }

        return DayForecast(
            day: midnight,
            bookedMinutes: Int(booked / 60),
            availableMinutes: Int(available / 60),
            eventCount: counted.filter { !$0.isAllDay }.count,
            privateCount: counted.filter { !$0.isAllDay && $0.isPrivate }.count,
            deadlines: counted.filter(\.looksLikeDeadline),
            longestFree: longest,
            freeBlocks: freeBlocks,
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

    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m)m" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }
}
