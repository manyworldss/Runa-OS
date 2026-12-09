import Foundation

/// Today as one line: Runa's header, drawn like handwriting.
///
/// The line runs left to right from your day start to your day end. Each event is a
/// loop in the line at its real time; free time is the line running flat. The loops
/// keep the old loop field's code: longer events make wider loops, events you've said
/// are hard make taller ones, and each breathes slowly, a little out of step. What the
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

    /// Where the line sits, as a fraction of the height. Loops rise above it.
    public static let baseline = 0.74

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
        width: Double, height: Double, inset: Double = 8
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
            // How far the loop swings back on itself: enough to close it even for a
            // short event.
            let swing = max(w * 0.34, 9)
            let samples = 60
            for k in 0...samples {
                let u = Double(k) / Double(samples)
                points.append(Point(
                    x: x(event.start) + w * u + swing * sin(2 * .pi * u),
                    y: base - h * (1 - cos(2 * .pi * u)) / 2,
                    time: event.start.addingTimeInterval(u * event.end.timeIntervalSince(event.start)),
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
