import Foundation

/// The rules behind Week's planner, kept here so they can be tested: where events sit
/// in the By time grid, what time a tap means, where a to-do goes when you tap inside
/// a free stretch, and how By task groups your to-dos.
///
/// The planner shows what's on and what's free, nothing more: no scores, no colours for
/// how busy a day is (Runa stopped measuring days, Dec 15). It's a view you act on: tap
/// a free time, pick a to-do, done.
public enum Planner {

    // MARK: By time

    /// Where an event sits across its day's column: lane `index` of `count` side by side.
    /// Events that don't overlap anything get the whole width (0 of 1).
    public struct Lane: Equatable, Sendable {
        public let index: Int
        public let count: Int

        public init(index: Int, count: Int) {
            self.index = index
            self.count = count
        }
    }

    /// Lanes for a day's events, in the order given. Overlapping events share the column:
    /// each takes the first lane that's free by its start, and every event in a run of
    /// overlaps gets the same count, so they're all the same width (as Apple's Calendar
    /// does). An event that ends as another starts doesn't overlap it.
    public static func lanes(_ events: [DateInterval]) -> [Lane] {
        let order = events.indices.sorted {
            events[$0].start != events[$1].start ? events[$0].start < events[$1].start : events[$0].end > events[$1].end
        }
        var result = [Lane](repeating: Lane(index: 0, count: 1), count: events.count)
        var run: [(event: Int, lane: Int)] = []
        var laneEnds: [Date] = []
        var runEnd = Date.distantPast

        func close() {
            let count = max(laneEnds.count, 1)
            for item in run { result[item.event] = Lane(index: item.lane, count: count) }
            run = []
            laneEnds = []
        }

        for index in order {
            let event = events[index]
            if !run.isEmpty && event.start >= runEnd { close() }
            if let free = laneEnds.firstIndex(where: { $0 <= event.start }) {
                laneEnds[free] = event.end
                run.append((index, free))
            } else {
                laneEnds.append(event.end)
                run.append((index, laneEnds.count - 1))
            }
            runEnd = run.count == 1 ? event.end : max(runEnd, event.end)
        }
        close()
        return result
    }

    /// The hours the grid runs over: from the earliest start to the latest end of the
    /// days shown, in whole hours (offsets from each day's midnight, 0–24). So every
    /// column is on the same clock and a 7 AM start or 11 PM finish isn't cut off.
    public static func hours(from starts: [TimeInterval], to ends: [TimeInterval],
                             fallback: (first: Int, last: Int) = (8, 22)) -> (first: Int, last: Int) {
        guard let earliest = starts.min(), let latest = ends.max(), latest > earliest else { return fallback }
        let first = max(0, Int((earliest / 3600).rounded(.down)))
        let last = min(24, Int((latest / 3600).rounded(.up)))
        return last > first ? (first, last) : fallback
    }

    /// The time at `fraction` of the way down a column that runs from `start` to `end`,
    /// to the nearest quarter hour below it (a tap at 2:10 means 2:00; at 2:20, 2:15).
    public static func time(at fraction: Double, from start: Date, to end: Date,
                            step: TimeInterval = 15 * 60) -> Date {
        let span = max(end.timeIntervalSince(start), 0)
        let raw = start.timeIntervalSinceReferenceDate + min(max(fraction, 0), 1) * span
        let snapped = (raw / step).rounded(.down) * step
        return Date(timeIntervalSinceReferenceDate: min(max(snapped, start.timeIntervalSinceReferenceDate),
                                                        end.timeIntervalSinceReferenceDate))
    }

    /// Where a to-do's block goes when you tap at `time` inside a free stretch: starting
    /// where you tapped, pulled earlier if it would run past the stretch, and cut to the
    /// stretch if the stretch is shorter than the block.
    public static func block(at time: Date, minutes: Double, in stretch: DateInterval) -> DateInterval {
        let length = min(max(minutes, 15) * 60, stretch.duration)
        let latest = stretch.end.addingTimeInterval(-length)
        let start = min(max(time, stretch.start), latest)
        return DateInterval(start: start, duration: length)
    }

    // MARK: By task

    public enum Group: String, CaseIterable, Sendable {
        case today = "Today"
        case thisWeek = "This week"
        case later = "Later"
    }

    /// Open to-dos in three groups, by the sooner of when they're planned and when
    /// they're due:
    /// - Today: planned for today, due today, or overdue.
    /// - This week: the next 6 days.
    /// - Later: further off, or with no date and no time yet.
    /// Within a group, soonest first; with no date, bigger first, then by name. Empty
    /// groups are left out. Finished to-dos aren't shown.
    public static func groups(_ todos: [Todo], planned: [String: Date], now: Date,
                              calendar: Calendar) -> [(group: Group, todos: [Todo])] {
        let today = calendar.startOfDay(for: now)
        let week = calendar.date(byAdding: .day, value: 7, to: today) ?? today.addingTimeInterval(7 * 86_400)
        func when(_ todo: Todo) -> Date? {
            [planned[todo.name], todo.due].compactMap { $0 }.min()
        }
        func group(_ todo: Todo) -> Group {
            guard let date = when(todo) else { return .later }
            let day = calendar.startOfDay(for: date)
            if day <= today { return .today }
            return day < week ? .thisWeek : .later
        }
        let open = todos.filter { !$0.done }.sorted { a, b in
            switch (when(a), when(b)) {
            case let (x?, y?) where x != y: return x < y
            case (.some, nil): return true
            case (nil, .some): return false
            default:
                if a.plannedMinutes != b.plannedMinutes { return a.plannedMinutes > b.plannedMinutes }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        }
        return Group.allCases.compactMap { kind in
            let members = open.filter { group($0) == kind }
            return members.isEmpty ? nil : (kind, members)
        }
    }
}
