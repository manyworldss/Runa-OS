import Foundation

/// The Week planner's layout rules: where events sit on an hour grid, and where a
/// block fits when you tap a time. Plain and testable, like the rest of the core; the
/// views only draw what these decide.
///
/// Why a grid as well as the lines: the lines compare days by position (Cleveland &
/// McGill, 1984); the grid lets you act on a day directly, tapping the time you want
/// rather than picking from a list. Both keep the rule that nothing goes on the
/// calendar without a tap (Parasuraman, Sheridan & Wickens, 2000).
public enum Planner {
    /// One event as the grid draws it: its time inside the day's window, the lane it
    /// sits in, and how many lanes its overlap cluster shares (so widths line up).
    public struct Block: Equatable, Sendable, Identifiable {
        public let item: CalendarItem
        public let interval: DateInterval
        public let lane: Int
        public let lanes: Int
        public var id: String { "\(item.title)|\(Int(interval.start.timeIntervalSince1970))|\(lane)" }
        public var isPrivate: Bool { item.isPrivate }
    }

    /// Overlapping events sit side by side, in lanes. Greedy interval partitioning by
    /// start time: each event takes the first lane whose last event has ended, else a
    /// new lane. Events that overlap transitively form a cluster and share its lane
    /// count, so a short event beside a long one still lines up. Medicine takes no time
    /// and is never drawn; all-day events aren't on the hour grid.
    public static func blocks(_ items: [CalendarItem], from: Date, to: Date) -> [Block] {
        let timed = items.filter { !$0.isAllDay && !$0.isMedicine }
            .compactMap { item -> (item: CalendarItem, interval: DateInterval)? in
                let start = max(item.start, from), end = min(item.end, to)
                return end > start ? (item, DateInterval(start: start, end: end)) : nil
            }
            .sorted { $0.interval.start < $1.interval.start }

        var laneEnds: [Date] = []
        var assigned: [(item: CalendarItem, interval: DateInterval, lane: Int)] = []
        for entry in timed {
            if let lane = laneEnds.firstIndex(where: { $0 <= entry.interval.start }) {
                laneEnds[lane] = entry.interval.end
                assigned.append((entry.item, entry.interval, lane))
            } else {
                laneEnds.append(entry.interval.end)
                assigned.append((entry.item, entry.interval, laneEnds.count - 1))
            }
        }

        var result: [Block] = []
        var cluster: [Int] = []
        var clusterEnd = Date.distantPast
        func flush() {
            let lanes = (cluster.map { assigned[$0].lane }.max() ?? 0) + 1
            for index in cluster {
                let entry = assigned[index]
                result.append(Block(item: entry.item, interval: entry.interval, lane: entry.lane, lanes: lanes))
            }
            cluster = []
        }
        for index in assigned.indices {
            if !cluster.isEmpty, assigned[index].interval.start >= clusterEnd {
                flush()
                clusterEnd = .distantPast
            }
            cluster.append(index)
            clusterEnd = max(clusterEnd, assigned[index].interval.end)
        }
        flush()
        return result
    }

    /// The hours the grid draws: the day's window, widened to whole hours that cover
    /// every event, so an early start or late finish isn't cut off. Clamped to a day.
    public static func hours(_ items: [CalendarItem], day: Date, dayStartHour: Int, dayEndHour: Int, calendar: Calendar) -> (start: Int, end: Int) {
        let midnight = calendar.startOfDay(for: day)
        var start = dayStartHour
        var end = max(dayEndHour, dayStartHour + 1)
        for item in items where !item.isAllDay && !item.isMedicine {
            start = min(start, Int(floor(item.start.timeIntervalSince(midnight) / 3600)))
            end = max(end, Int(ceil(item.end.timeIntervalSince(midnight) / 3600)))
        }
        return (max(0, start), min(24, end))
    }

    /// A tapped time, snapped to the nearest quarter hour (or whatever step you pass).
    public static func snap(_ date: Date, minutes: Int = 15) -> Date {
        let step = Double(minutes) * 60
        return Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded() * step)
    }

    /// A block dragged by `seconds`: its start snapped to the quarter hour and clamped so
    /// the whole block stays inside the window. The duration never changes. This is the
    /// drag-to-move rule; the view only follows the finger and draws the result.
    public static func moved(_ interval: DateInterval, by seconds: Double, from: Date, to: Date) -> DateInterval {
        let snapped = snap(interval.start.addingTimeInterval(seconds))
        let latestStart = max(from, to.addingTimeInterval(-interval.duration))
        let start = min(max(snapped, from), latestStart)
        return DateInterval(start: start, duration: interval.duration)
    }

    /// A block of the to-do's length at a tapped time: the free stretch around the tap,
    /// trimmed to the length wanted (30 minutes to 2 hours), after `notBefore` (now, for
    /// today), inside the window. Nil when there's no room. Runa says what the time runs
    /// into elsewhere (`OwnTime.clashNote`); here it only fits where it's free.
    public static func fit(minutes: Int, at tap: Date, items: [CalendarItem], from: Date, to: Date, notBefore: Date? = nil) -> DateInterval? {
        let wanted = Double(max(30, min(minutes, 120))) * 60
        let busy = DayForecast.merged(items.filter { !$0.isAllDay && !$0.isMedicine }
            .compactMap { item -> DateInterval? in
                let start = max(item.start, from), end = min(item.end, to)
                return end > start ? DateInterval(start: start, end: end) : nil
            })
        var gaps: [DateInterval] = []
        var cursor = from
        for interval in busy + [DateInterval(start: to, duration: 0)] {
            if interval.start > cursor { gaps.append(DateInterval(start: cursor, end: interval.start)) }
            cursor = max(cursor, interval.end)
        }
        let snapped = snap(tap)
        let gap = gaps.first { $0.start <= snapped && snapped < $0.end } ?? gaps.first { $0.start >= snapped }
        guard let gap else { return nil }
        var start = max(snapped, gap.start)
        if let notBefore {
            let step = 15.0 * 60
            let soon = Date(timeIntervalSinceReferenceDate: (notBefore.timeIntervalSinceReferenceDate / step).rounded(.up) * step)
            start = max(start, soon)
        }
        guard gap.end.timeIntervalSince(start) >= wanted else { return nil }
        return DateInterval(start: start, duration: wanted)
    }
}
