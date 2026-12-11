import Foundation

/// Today as one line: Runa's header, drawn like handwriting.
///
/// The line runs left to right from your day start to your day end. Each event is a
/// mark in the line at its real time (a loop, arc, pulse or spike, from your look);
/// free time is the line running flat. Longer events make wider marks, events you've
/// said are hard make taller ones, and each breathes slowly, a little out of step. What the
/// old field couldn't show, the line does: *when* things are, and where the open
/// stretches are.
///
/// Position along a common scale is the most accurately read visual encoding
/// (Cleveland & McGill, 1984), which is why time runs along a straight line here and
/// not round a circle.
public enum DayLine {
    public struct Event: Equatable, Sendable {
        public var start: Date
        public var end: Date
        /// 1 (easy) to 5 (hard); 3 when you haven't said.
        public var difficulty: Int
        public var title: String

        public init(start: Date, end: Date, difficulty: Int = 3, title: String) {
            self.start = start
            self.end = end
            self.difficulty = difficulty
            self.title = title
        }
    }

    public struct Point: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var time: Date
        /// Index into the sorted events when this point is part of a loop.
        public var event: Int?
    }

    /// Where the line sits, as a fraction of the height. Marks rise above it.
    public static let baseline = 0.74

    /// The shape each event takes on the line. Only the shape changes: position is
    /// time, width is how long, height is how hard, in every mark, so the line reads
    /// the same whichever one your look uses. Pulses and spikes show difficulty as
    /// plain height above a shared baseline, which people compare well (Cleveland &
    /// McGill, 1984); a loop's height is mixed with its curl.
    public enum Mark: String, CaseIterable, Sendable {
        /// Curls, like Runa's icon (Soft).
        case loops
        /// Smooth humps, no curl (Steel).
        case arcs
        /// Square, like an instrument trace (Graphite).
        case pulses
        /// Sharp peaks (Volt).
        case spikes
    }

    /// One mark's outline from `x` to `x + width` on a baseline at `base`, rising
    /// `height` (y grows downwards, as on screen). `u` runs 0 to 1 along the mark, for
    /// its time. Starts and ends on the baseline; only loops ever run backwards in x.
    public static func outline(_ mark: Mark, x: Double, width: Double, height: Double, base: Double,
                               samples: Int = 60) -> [(x: Double, y: Double, u: Double)] {
        let n = max(samples, 4)
        switch mark {
        case .loops:
            // How far the loop swings back on itself: enough to close it even for a
            // short event.
            let swing = max(width * 0.34, 9)
            return (0...n).map { k in
                let u = Double(k) / Double(n)
                return (x: x + width * u + swing * sin(2 * .pi * u), y: base - height * (1 - cos(2 * .pi * u)) / 2, u: u)
            }
        case .arcs:
            return (0...n).map { k in
                let u = Double(k) / Double(n)
                return (x: x + width * u, y: base - height * sin(.pi * u), u: u)
            }
        case .spikes:
            return (0...n).map { k in
                let u = Double(k) / Double(n)
                return (x: x + width * u, y: base - height * (1 - abs(2 * u - 1)), u: u)
            }
        case .pulses:
            // Straight up, along the top (sampled, so the line can be split at now
            // anywhere along it), straight down.
            let top: [(x: Double, y: Double, u: Double)] = (0...n).map { k in
                let u = Double(k) / Double(n)
                return (x: x + width * u, y: base - height, u: u)
            }
            return [(x: x, y: base, u: 0)] + top + [(x: x + width, y: base, u: 1)]
        }
    }

    /// The events inside the window, sorted, clipped to it, overlaps trimmed so the
    /// line never runs backwards in time.
    public static func arrange(_ events: [Event], from start: Date, to end: Date) -> [Event] {
        var cursor = start
        var result: [Event] = []
        for event in events.sorted(by: { $0.start < $1.start }) {
            let s = max(event.start, cursor), e = min(event.end, end)
            guard e.timeIntervalSince(s) >= 60 else { continue }
            var clipped = event
            clipped.start = s
            clipped.end = e
            result.append(clipped)
            cursor = e
        }
        return result
    }

    /// The whole line as points, in a box `width` × `height` (any unit).
    ///
    /// - Parameters:
    ///   - events: already arranged (`arrange`).
    ///   - phase: breathing phase in radians (0 with Reduce Motion).
    ///   - inset: space left and right, so the end loops aren't cut off.
    public static func points(
        _ events: [Event], from start: Date, to end: Date, phase: Double,
        width: Double, height: Double, inset: Double = 8, mark: Mark = .loops
    ) -> [Point] {
        let span = max(end.timeIntervalSince(start), 60)
        let usable = max(width - 2 * inset, 1)
        func x(_ time: Date) -> Double { inset + time.timeIntervalSince(start) / span * usable }
        let base = height * baseline
        var points: [Point] = []
        var cursor = start

        func flat(to time: Date) {
            guard time > cursor else { return }
            // A point every 10 minutes, so the line can be split exactly at now.
            var t = cursor
            while t < time {
                points.append(Point(x: x(t), y: base, time: t, event: nil))
                t = t.addingTimeInterval(600)
            }
            points.append(Point(x: x(time), y: base, time: time, event: nil))
        }

        for (index, event) in events.enumerated() {
            flat(to: event.start)
            let w = x(event.end) - x(event.start)
            let difficulty = Double(min(max(event.difficulty, 1), 5))
            let breath = 0.88 + 0.12 * sin(phase + Double(index) * 1.3)
            let h = height * (0.14 + difficulty * 0.07) * breath
            for point in outline(mark, x: x(event.start), width: w, height: h, base: base) {
                points.append(Point(
                    x: point.x, y: point.y,
                    time: event.start.addingTimeInterval(point.u * event.end.timeIntervalSince(event.start)),
                    event: index
                ))
            }
            cursor = event.end
        }
        flat(to: end)
        return points
    }

    /// The point the "now" bead sits on: the one closest in time.
    public static func bead(in points: [Point], at now: Date) -> Point? {
        points.min { abs($0.time.timeIntervalSince(now)) < abs($1.time.timeIntervalSince(now)) }
    }

    /// The time under a horizontal position, for scrubbing with a finger.
    public static func time(atX position: Double, from start: Date, to end: Date, width: Double, inset: Double = 8) -> Date {
        let fraction = min(max((position - inset) / max(width - 2 * inset, 1), 0), 1)
        return start.addingTimeInterval(fraction * end.timeIntervalSince(start))
    }

    /// What's at a time: an event, or the free stretch it falls in.
    public enum Stretch: Equatable, Sendable {
        case event(Event)
        case free(from: Date, to: Date)
    }

    public static func stretch(at time: Date, in events: [Event], from start: Date, to end: Date) -> Stretch {
        if let event = events.first(where: { $0.start <= time && time < $0.end }) { return .event(event) }
        let before = events.last(where: { $0.end <= time })?.end ?? start
        let after = events.first(where: { $0.start > time })?.start ?? end
        return .free(from: before, to: after)
    }

    /// "Lab · 1–3 PM" or "Free · 3–7 PM", for the label while scrubbing.
    public static func describe(_ stretch: Stretch, calendar: Calendar) -> String {
        switch stretch {
        case .event(let event): "\(event.title) · \(Formats.range(event.start, event.end, calendar: calendar))"
        case .free(let from, let to): "Free · \(Formats.range(from, to, calendar: calendar))"
        }
    }

    /// The line in words, for VoiceOver: what's now or next, and the longest free stretch.
    public static func summary(_ events: [Event], now: Date, from start: Date, to end: Date, calendar: Calendar) -> String {
        guard !events.isEmpty else { return "Today is open: nothing booked." }
        var parts = ["\(events.count) event\(events.count == 1 ? "" : "s") today."]
        if let current = events.first(where: { $0.start <= now && now < $0.end }) {
            parts.append("Now: \(current.title), until \(Formats.time(current.end, calendar: calendar)).")
        } else if let next = events.first(where: { $0.start > now }) {
            parts.append("Next: \(next.title) at \(Formats.time(next.start, calendar: calendar)).")
        } else {
            parts.append("Nothing else booked.")
        }
        if let open = longestFree(events, from: max(now, start), to: end), open.duration >= 3600 {
            parts.append("Longest free stretch ahead: \(Formats.range(open.start, open.end, calendar: calendar)).")
        }
        return parts.joined(separator: " ")
    }

    public static func longestFree(_ events: [Event], from start: Date, to end: Date) -> DateInterval? {
        guard end > start else { return nil }
        var best: DateInterval?
        var cursor = start
        for event in events where event.end > start {
            if event.start > cursor {
                let gap = DateInterval(start: cursor, end: min(event.start, end))
                if gap.duration > (best?.duration ?? 0) { best = gap }
            }
            cursor = max(cursor, event.end)
            if cursor >= end { break }
        }
        if cursor < end {
            let gap = DateInterval(start: cursor, end: end)
            if gap.duration > (best?.duration ?? 0) { best = gap }
        }
        return best
    }
}
