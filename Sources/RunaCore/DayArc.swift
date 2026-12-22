import Foundation

/// The data the day graphics draw (Arc, Bar and Ring): what's booked, what's still open,
/// where now is, and the readout in the middle.
///
/// Since Dec 17 the graphics draw `blocks` (each event at its real length) and
/// `openStretches` (the open time ahead), not 30-minute ticks: a run of equal ticks had
/// to be counted, where a block's length can be seen (Cleveland & McGill, 1984). The
/// open stretches are the same ones `freeMinutesLeft` adds up, so the tinted part of the
/// drawing and the number in the middle always agree. `slots` stay for anything that
/// still wants the day in half hours.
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

    /// An event on the drawing, clipped to the day: busy, hard (you said 4 or 5) or a
    /// to-do you planned (focus). Never `.free`.
    public struct Block: Equatable, Sendable {
        public let start: Date
        public let end: Date
        public let kind: SlotKind
    }

    public let start: Date
    public let end: Date
    public let slots: [Slot]
    /// Every event still on the day, in time order (finished to-dos' blocks drop out).
    public let blocks: [Block]
    /// Open time still ahead, in stretches of half an hour or more: from the next
    /// quarter hour when it's today, the whole day otherwise. Adds up to `freeMinutesLeft`.
    public let openStretches: [DateInterval]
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
        closed: [DateInterval] = [],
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

        let stretches = openStretches(events, from: start, to: end, now: now, finishedNames: finishedNames, closed: closed)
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
            closed: closed,
            now: now,
            finished: finished,
            calendar: calendar
        )

        let blocks: [Block] = activeEvents.sorted { $0.start < $1.start }.compactMap { event in
            let s = max(event.start, start), e = min(event.end, end)
            guard e > s else { return nil }
            let kind: SlotKind = isActivePlan(event.title) ? .focus : event.difficulty >= 4 ? .hard : .busy
            return Block(start: s, end: e, kind: kind)
        }

        return DayArc(
            start: start,
            end: end,
            slots: slots,
            blocks: blocks,
            openStretches: stretches,
            nowFraction: nowFraction,
            focusedIndex: focusedIndex,
            freeMinutesLeft: freeMinutes,
            isFinished: finished,
            primaryFigure: primaryFigure,
            primaryLabel: primaryLabel,
            statusLine: statusLine
        )
    }

    /// Open time still ahead (see `openStretches`). Also used by the Bar and Ring,
    /// which draw from a `DayWindow`, so every form tints exactly the same time.
    /// `closed` is time that's empty and still not on offer: work, the sleep after a night
    /// up, outside your day. The arc said "Best gap 2–11 PM" over a list that began at
    /// 5:30, because only the list knew about work (Dec 22).
    public static func openStretches(
        _ events: [DayLine.Event],
        from start: Date,
        to end: Date,
        now: Date?,
        finishedNames: Set<String> = [],
        closed: [DateInterval] = []
    ) -> [DateInterval] {
        if let now, now >= end { return [] }
        let active = events.filter { event in
            guard event.title.hasPrefix("Focus · ") else { return true }
            return !finishedNames.contains(String(event.title.dropFirst("Focus · ".count)))
        }
        let freeStart: Date
        if let now {
            let quarter = 15.0 * 60
            let soon = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter)
            freeStart = max(start, min(soon, end))
        } else {
            freeStart = start
        }
        return WorkHours.outside(closed, DayLine.freeStretches(active, from: freeStart, to: end))
    }

    private static func status(
        events: [DayLine.Event],
        stretches: [DateInterval],
        closed: [DateInterval],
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
            let next = events.first { $0.start > now }
            if let next, next.start.timeIntervalSince(now) < 120 * 60 {
                let wait = Int(next.start.timeIntervalSince(now) / 60)
                return "\(cleanName(next.title)) in \(DayForecast.duration(max(wait, 1)))"
            }
            if closed.contains(where: { $0.start <= now && now < $0.end }) {
                return stretches.first.map { "Open from \(Formats.time($0.start, calendar: calendar))" } ?? "Booked through the day"
            }
            let until = ([next?.start].compactMap { $0 } + closed.map(\.start).filter { $0 > now }).min()
            return until.map { "Open until \(Formats.time($0, calendar: calendar))" } ?? "Open for the rest of the day"
        }
        if let best = stretches.max(by: { $0.duration < $1.duration }) {
            return "Best gap \(Formats.range(best.start, best.end, calendar: calendar))"
        }
        return events.isEmpty ? "Open all day" : "Booked through the day"
    }
}
