import Foundation

/// Pure data model for the Precision Horizon Arc and Radial-Tick Ring graphics.
///
/// Divides the waking day into equal time slots (30-minute ticks by default, bounded for
/// crisp architectural spacing), classifies each slot strictly from real calendar events
/// and planned focus blocks, computes the exact fractional `now` position, and produces
/// the single clearest center readout (open time remaining + live status).
public struct DayArc: Equatable, Sendable {
    public enum SlotKind: String, Equatable, Sendable {
        case free
        case busy
        case hard
        case focus
    }

    public struct Slot: Equatable, Identifiable, Sendable {
        public let index: Int
        public let start: Date
        public let end: Date
        public let kind: SlotKind
        public let isPast: Bool
        public let isNow: Bool

        public var id: Int { index }
    }

    public let start: Date
    public let end: Date
    public let slots: [Slot]
    /// Fractional progress across the day window (`0...1`), nil when `now` is nil or finished.
    public let nowFraction: Double?
    /// Index of the slot containing `now`, if within the day window.
    public let focusedIndex: Int?
    /// Total remaining free minutes in usable stretches (>= 30m).
    public let freeMinutesLeft: Int
    public let isFinished: Bool
    /// Primary center figure ("2h 30m", "0m", "Done").
    public let primaryFigure: String
    /// Short uppercase eyebrow under the figure ("OPEN LEFT", "OPEN", "TODAY").
    public let primaryLabel: String
    /// Single concise live insight line ("Lab · 35m left", "Free until 3 PM", "Best gap 4:30–7 PM").
    public let statusLine: String

    /// Builds a precision slot breakdown for `[start, end]`.
    public static func make(
        events: [DayLine.Event],
        from start: Date,
        to end: Date,
        now: Date?,
        finishedNames: Set<String> = [],
        calendar: Calendar
    ) -> DayArc {
        let span = max(end.timeIntervalSince(start), 30 * 60)
        let rawCount = Int((span / (30 * 60)).rounded())
        let count = min(max(rawCount, 12), 36)
        let step = span / Double(count)

        let finished = now.map { $0 >= end } ?? false

        func isActivePlan(_ title: String) -> Bool {
            guard title.hasPrefix("Focus · ") else { return false }
            let name = String(title.dropFirst("Focus · ".count))
            return !finishedNames.contains(name)
        }

        func isFinishedPlan(_ title: String) -> Bool {
            guard title.hasPrefix("Focus · ") else { return false }
            let name = String(title.dropFirst("Focus · ".count))
            return finishedNames.contains(name)
        }

        let activeEvents = events.filter { !isFinishedPlan($0.title) }

        var slots: [Slot] = []
        slots.reserveCapacity(count)
        var focusedIndex: Int?

        for i in 0..<count {
            let slotStart = start.addingTimeInterval(Double(i) * step)
            let slotEnd = start.addingTimeInterval(Double(i + 1) * step)

            // Find events that meaningfully overlap this slot (>= 25% of the slot).
            let overlapping = activeEvents.filter { event in
                let overlap = min(event.end, slotEnd).timeIntervalSince(max(event.start, slotStart))
                return overlap >= step * 0.25
            }

            let kind: SlotKind
            if overlapping.contains(where: { isActivePlan($0.title) }) {
                kind = .focus
            } else if overlapping.contains(where: { $0.difficulty >= 4 }) {
                kind = .hard
            } else if !overlapping.isEmpty {
                kind = .busy
            } else {
                kind = .free
            }

            let isPast = now.map { finished || slotEnd <= $0 } ?? false
            let isNow: Bool
            if let now, !finished, now >= start {
                let contains = now >= slotStart && (i == count - 1 ? now <= slotEnd : now < slotEnd)
                isNow = contains
                if contains { focusedIndex = i }
            } else {
                isNow = false
            }

            slots.append(Slot(index: i, start: slotStart, end: slotEnd, kind: kind, isPast: isPast, isNow: isNow))
        }

        let nowFraction: Double?
        if let now, !finished {
            nowFraction = min(max(now.timeIntervalSince(start) / span, 0), 1)
        } else {
            nowFraction = nil
        }

        let freeStart: Date
        if let now {
            let quarter = 15.0 * 60
            let soon = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter)
            freeStart = max(start, min(soon, end))
        } else {
            freeStart = start
        }

        let stretches = finished ? [] : DayLine.freeStretches(activeEvents, from: freeStart, to: end)
        let freeMinutes = Int((stretches.reduce(0.0) { $0 + $1.duration } / 60).rounded())

        let primaryFigure: String
        let primaryLabel: String
        if finished {
            primaryFigure = "Done"
            primaryLabel = "TODAY"
        } else {
            primaryFigure = freeMinutes == 0 ? "0m" : DayForecast.duration(freeMinutes)
            primaryLabel = now == nil ? "OPEN" : "OPEN LEFT"
        }

        let statusLine = Self.status(
            events: activeEvents,
            stretches: stretches,
            now: now,
            finished: finished,
            calendar: calendar
        )

        return DayArc(
            start: start,
            end: end,
            slots: slots,
            nowFraction: nowFraction,
            focusedIndex: focusedIndex,
            freeMinutesLeft: freeMinutes,
            isFinished: finished,
            primaryFigure: primaryFigure,
            primaryLabel: primaryLabel,
            statusLine: statusLine
        )
    }

    private static func status(
        events: [DayLine.Event],
        stretches: [DateInterval],
        now: Date?,
        finished: Bool,
        calendar: Calendar
    ) -> String {
        if finished { return "Day wrapped up" }
        func cleanName(_ title: String) -> String {
            title.hasPrefix("Focus · ") ? Todo.shownName(String(title.dropFirst("Focus · ".count))) : title
        }
        if let now {
            if let current = events.first(where: { $0.start <= now && now < $0.end }) {
                let left = max(1, Int(current.end.timeIntervalSince(now) / 60))
                return "\(cleanName(current.title)) · \(DayForecast.duration(left)) left"
            }
            if let next = events.first(where: { $0.start > now }) {
                let wait = Int(next.start.timeIntervalSince(now) / 60)
                if wait < 120 {
                    return "\(cleanName(next.title)) in \(DayForecast.duration(max(wait, 1)))"
                }
                return "Open until \(Formats.time(next.start, calendar: calendar))"
            }
            return "Open for the rest of the day"
        }
        if let best = stretches.max(by: { $0.duration < $1.duration }) {
            return "Best gap \(Formats.range(best.start, best.end, calendar: calendar))"
        }
        return events.isEmpty ? "Open all day" : "Booked through the day"
    }
}
