import Foundation

/// One calendar event, reduced to what Runa needs. The app builds these from
/// EventKit; keeping them plain makes the forecast testable without a calendar.
public struct CalendarItem: Equatable, Sendable {
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool

    public init(title: String, start: Date, end: Date, isAllDay: Bool = false) {
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
    }

    /// Words that usually mark something you must hand in or perform.
    /// A plain word list for now; the on-device model can read messier titles later.
    static let deadlineWords: Set<String> = [
        "due", "deadline", "exam", "midterm", "final", "quiz", "test",
        "presentation", "submit", "submission",
    ]

    /// Whole words only, so "contest" or "latest" don't count as a test.
    public var looksLikeDeadline: Bool {
        title.lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .contains { Self.deadlineWords.contains(String($0)) }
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
/// inside your waking hours, and "available" is those waking hours.
public struct DayForecast: Equatable, Sendable {
    public static let steadyFrom = 0.40
    public static let heavyFrom = 0.65
    /// Free time shorter than this isn't worth protecting.
    public static let minimumBlock: TimeInterval = 45 * 60
    public static let maximumBlock: TimeInterval = 120 * 60

    public let day: Date
    public let requiredMinutes: Int
    public let availableMinutes: Int
    public let ratio: Double
    public let level: LoadLevel
    public let eventCount: Int
    public let deadlines: [CalendarItem]
    public let longestFree: DateInterval?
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
        calendar: Calendar
    ) -> DayForecast {
        let midnight = calendar.startOfDay(for: day)
        var windowStart = calendar.date(byAdding: .hour, value: dayStartHour, to: midnight) ?? midnight
        var windowEnd = calendar.date(byAdding: .hour, value: dayEndHour, to: midnight) ?? midnight
        if windowEnd <= windowStart { windowEnd = windowStart.addingTimeInterval(16 * 3600) }
        if let notBefore { windowStart = min(max(windowStart, notBefore), windowEnd) }

        // Booked time inside the window, with overlapping events merged.
        let busy = merged(
            items.filter { !$0.isAllDay }.compactMap { item -> DateInterval? in
                let start = max(item.start, windowStart), end = min(item.end, windowEnd)
                return end > start ? DateInterval(start: start, end: end) : nil
            }
        )
        let required = busy.reduce(0) { $0 + $1.duration }
        let available = windowEnd.timeIntervalSince(windowStart)
        let ratio = available > 0 ? required / available : 1

        // The longest stretch of free time between commitments.
        var longest: DateInterval?
        var cursor = windowStart
        for interval in busy + [DateInterval(start: windowEnd, duration: 0)] {
            if interval.start > cursor, interval.start.timeIntervalSince(cursor) > (longest?.duration ?? 0) {
                longest = DateInterval(start: cursor, end: interval.start)
            }
            cursor = max(cursor, interval.end)
        }

        let deadlines = items.filter(\.looksLikeDeadline)
        var level: LoadLevel = ratio >= heavyFrom ? .heavy : ratio >= steadyFrom ? .steady : .light
        if !deadlines.isEmpty { level = level.raised }

        var block: DateInterval?
        if level != .light, let free = longest, free.duration >= minimumBlock {
            block = DateInterval(start: free.start, duration: min(free.duration, maximumBlock))
        }

        return DayForecast(
            day: midnight,
            requiredMinutes: Int(required / 60),
            availableMinutes: Int(available / 60),
            ratio: ratio,
            level: level,
            eventCount: items.filter { !$0.isAllDay }.count,
            deadlines: deadlines,
            longestFree: longest,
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
        var parts = ["\(Self.duration(requiredMinutes)) booked of \(Self.duration(availableMinutes)) awake (\(percent)%)."]
        if let free = longestFree, free.duration >= 15 * 60 {
            parts.append("Longest free stretch: \(Self.duration(Int(free.duration / 60))) from \(Formats.time(free.start, calendar: calendar)).")
        } else {
            parts.append("No free stretch longer than 15 minutes.")
        }
        if let first = deadlines.first {
            let more = deadlines.count > 1 ? " and \(deadlines.count - 1) more" : ""
            parts.append("“\(first.title)”\(more) on this day.")
        }
        return parts.joined(separator: " ")
    }

    public func suggestion(calendar: Calendar) -> String? {
        guard let block = suggestedBlock else { return nil }
        return "Protect \(Formats.time(block.start, calendar: calendar))–\(Formats.time(block.end, calendar: calendar)) for focused work?"
    }

    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m)m" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }
}
