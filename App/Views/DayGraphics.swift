import SwiftUI

/// A day to draw: its events (already `DayLine.arrange`d) between your day start and
/// your day end.
typealias DayWindow = (events: [DayLine.Event], start: Date, end: Date)

/// How Runa draws your day, picked in setup and Settings. All three read the same
/// way: events where they fall, free time left open, what's behind you darker, your
/// planned to-dos in the accent, and one accent dot or tick for now.
///
/// - Bar (the default): a timeline that fills in like a progress bar. Position along
///   one common axis is what the eye judges most accurately (Cleveland & McGill, 1984),
///   and it's the pattern every calendar already uses, so it needs no learning.
/// - Ring: the day on a 24-hour dial, noon at the top, with the free time you have left
///   in the middle. Angles read less accurately than positions, so it's a choice, not
///   the default.
/// - Line: Runa's original line, a loop for each event, taller when it's hard.
///
/// The home screen, the week and the day sheet follow the choice; tomorrow's card
/// always shows the bar, the one form with room for detail at that size.
enum DayGraphic: String, CaseIterable, Identifiable {
    case bar, ring, line

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    /// A few words for the picker.
    var summary: String {
        switch self {
        case .bar: "A timeline that fills in as the day goes"
        case .ring: "The day on a clock, with the free time you have left in the middle"
        case .line: "Runa's line: a loop for each event, taller when it's hard"
        }
    }

    /// Saved on this device. Bar until you pick another, including for anyone who set
    /// up before build 15 (who had the line).
    static var current: DayGraphic {
        get { UserDefaults.standard.string(forKey: "dayGraphic").flatMap(DayGraphic.init(rawValue:)) ?? .bar }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "dayGraphic") }
    }
}

/// The chosen form, observable so every view that draws the day redraws the moment it
/// changes (like `LookStore`).
@Observable
final class GraphicStore: @unchecked Sendable {
    static let shared = GraphicStore()
    var graphic: DayGraphic = DayGraphic.current { didSet { DayGraphic.current = graphic } }
}

extension Theme {
    /// How the day is drawn (see `DayGraphic`).
    static var graphic: DayGraphic { GraphicStore.shared.graphic }
}

/// The colours and shapes the day is drawn with. Read in a view's `body` and passed
/// into its Canvas: a Canvas's drawing closure isn't observed, so reading the theme
/// there wouldn't redraw when you pick another look.
struct DayInk {
    var text: Color
    var muted: Color
    var accent: Color
    var background: Color
    /// The bar's corners (rounded in every look).
    var corner: CGFloat
    var lineScale: CGFloat
    var label: Font

    /// The look and accent you've picked.
    static var current: DayInk {
        DayInk(text: Theme.text, muted: Theme.muted, accent: Theme.accent, background: Theme.background,
               corner: Theme.corner(9), lineScale: Theme.lineScale, label: Theme.mono(.caption2))
    }
}

extension DayInk {
    /// A look's own colours and corners, for its tile in the look picker.
    init(look: Look) {
        self.init(text: Color(look.text), muted: Color(look.muted), accent: Color(look.accent.shade),
                  background: Color(look.background), corner: (9 * look.cornerScale).rounded(),
                  lineScale: look.lineScale, label: Theme.mono(.caption2))
    }
}

/// The drawing itself, shared by every place the day appears.
enum DayDrawing {
    /// Events you've said are hard stand out: taller on the bar, thicker on the ring.
    static func isHard(_ event: DayLine.Event) -> Bool { event.difficulty >= 4 }

    /// An event's colour: a to-do you've planned in the accent (what you picked); the
    /// rest in ink, darkest once it's behind you, darker when it's hard.
    static func color(for event: DayLine.Event, past: Bool, done: Set<String>, ink: DayInk) -> Color {
        if LoopFieldView.isPlan(event.title, done: done) { return ink.accent }
        return ink.text.opacity(past ? 0.9 : isHard(event) ? 0.8 : 0.5)
    }

    // MARK: Bar

    /// The day as a timeline bar filling `track`, start at the left, end at the right.
    ///
    /// - The part of the day behind you is a darker band, and each event fills in as
    ///   it passes, so the one under way shows how far through it you are.
    /// - Hard events grow above and below the track.
    /// - Now is an accent tick with a dot on top; `marker` false leaves it out (a day
    ///   that's over, or one that isn't today).
    /// - `scrub`, while you're reading it with a finger, draws a thin rule.
    static func bar(_ line: DayWindow, in canvas: inout GraphicsContext, track: CGRect, now: Date?,
                    marker: Bool = true, done: Set<String>, ink: DayInk, compact: Bool = false, scrub: Date? = nil) {
        let span = max(line.end.timeIntervalSince(line.start), 60)
        func x(_ time: Date) -> CGFloat {
            track.minX + CGFloat(min(max(time.timeIntervalSince(line.start) / span, 0), 1)) * track.width
        }
        let radius = min(ink.corner, track.height / 2)
        canvas.fill(Path(roundedRect: track, cornerRadius: radius, style: .continuous), with: .color(ink.text.opacity(0.08)))
        let nowX = now.map { x($0) }
        if let nowX, nowX > track.minX + 1 {
            let behind = CGRect(x: track.minX, y: track.minY, width: nowX - track.minX, height: track.height)
            canvas.fill(Path(roundedRect: behind, cornerRadius: min(radius, behind.width / 2), style: .continuous),
                        with: .color(ink.text.opacity(0.14)))
        }
        for event in line.events {
            let grow: CGFloat = isHard(event) ? (compact ? 3 : 5) : 0
            let left = x(event.start), right = x(event.end)
            let rect = CGRect(x: left + 0.75, y: track.minY - grow, width: max(right - left - 1.5, 2), height: track.height + 2 * grow)
            let shape = Path(roundedRect: rect, cornerRadius: min(ink.corner, rect.height / 2, rect.width / 2), style: .continuous)
            canvas.fill(shape, with: .color(color(for: event, past: false, done: done, ink: ink)))
            if let nowX, nowX > rect.minX, !LoopFieldView.isPlan(event.title, done: done) {
                var gone = canvas
                gone.clip(to: Path(CGRect(x: rect.minX - 1, y: rect.minY - 1, width: nowX - rect.minX + 1, height: rect.height + 2)))
                gone.fill(shape, with: .color(color(for: event, past: true, done: done, ink: ink)))
            }
        }
        if marker, let nowX {
            let reach: CGFloat = compact ? 4 : 6
            let width: CGFloat = compact ? 1.5 : 2
            canvas.fill(Path(roundedRect: CGRect(x: nowX - width / 2, y: track.minY - reach, width: width, height: track.height + 2 * reach),
                             cornerRadius: width / 2), with: .color(ink.accent))
            let dot: CGFloat = compact ? 3 : 4
            let top = track.minY - reach - 2
            canvas.fill(Path(ellipseIn: CGRect(x: nowX - dot, y: top - dot, width: 2 * dot, height: 2 * dot)), with: .color(ink.accent))
        }
        if let scrub {
            let sx = x(scrub)
            var rule = Path()
            rule.move(to: CGPoint(x: sx, y: track.minY - 8))
            rule.addLine(to: CGPoint(x: sx, y: track.maxY + 8))
            canvas.stroke(rule, with: .color(ink.muted.opacity(0.8)), lineWidth: 1)
        }
    }

    /// Hour labels under a bar: its start and end, and every fourth hour between them
    /// where there's room.
    static func hours(_ line: DayWindow, in canvas: inout GraphicsContext, track: CGRect, y: CGFloat, ink: DayInk) {
        let calendar = Calendar.current
        let span = max(line.end.timeIntervalSince(line.start), 60)
        func x(_ time: Date) -> CGFloat {
            track.minX + CGFloat(min(max(time.timeIntervalSince(line.start) / span, 0), 1)) * track.width
        }
        var labels: [(time: Date, anchor: UnitPoint)] = [(line.start, .leading), (line.end, .trailing)]
        let room: CGFloat = 48
        for hour in stride(from: 4, to: 24, by: 4) {
            guard let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: line.start),
                  time > line.start, time < line.end,
                  x(time) - track.minX >= room, track.maxX - x(time) >= room else { continue }
            labels.append((time, .center))
        }
        for label in labels {
            let text = canvas.resolve(Text(Formats.time(label.time, calendar: calendar))
                .font(ink.label)
                .foregroundStyle(ink.muted))
            canvas.draw(text, at: CGPoint(x: x(label.time), y: y), anchor: label.anchor)
        }
    }

    // MARK: Ring

    /// Where things sit on the ring: a 24-hour dial with noon at the top, 6 PM on the
    /// right and midnight at the bottom, so the day runs clockwise like a clock.
    struct Ring {
        let center: CGPoint
        let radius: CGFloat
        let width: CGFloat
        let midnight: Date

        init(in rect: CGRect, day: Date) {
            let side = min(rect.width, rect.height)
            center = CGPoint(x: rect.midX, y: rect.midY)
            radius = side * 0.36
            width = max(side * 0.065, 4)
            midnight = Calendar.current.startOfDay(for: day)
        }

        /// The angle of a time, in radians from three o'clock, clockwise on screen.
        func angle(_ time: Date) -> Double {
            time.timeIntervalSince(midnight) / 86_400 * 2 * .pi + .pi / 2
        }

        func point(_ angle: Double, radius r: CGFloat? = nil) -> CGPoint {
            let length = Double(r ?? radius)
            return CGPoint(x: Double(center.x) + length * cos(angle), y: Double(center.y) + length * sin(angle))
        }

        /// An arc as short straight steps (two degrees each), which keeps the direction
        /// plain: SwiftUI's `addArc` takes "clockwise" in flipped coordinates.
        func arc(from start: Double, to end: Double, radius r: CGFloat? = nil) -> Path {
            var path = Path()
            let steps = max(Int((abs(end - start) / (.pi / 90)).rounded(.up)), 1)
            path.addLines((0...steps).map { point(start + (end - start) * Double($0) / Double(steps), radius: r) })
            return path
        }

        /// A slice of the dial from the centre, for clipping.
        func wedge(from start: Double, to end: Double) -> Path {
            var path = arc(from: start, to: end, radius: radius * 2)
            path.addLine(to: center)
            path.closeSubpath()
            return path
        }

        /// The time under a finger, kept to the day's window: a finger on the night
        /// part of the dial reads the nearer end of the day.
        func time(at location: CGPoint, from start: Date, to end: Date) -> Date {
            let turn = atan2(Double(location.y - center.y), Double(location.x - center.x)) - .pi / 2
            var hours = turn / (2 * .pi) * 24
            hours = hours.truncatingRemainder(dividingBy: 24)
            if hours < 0 { hours += 24 }
            let time = midnight.addingTimeInterval(hours * 3600)
            if time >= start && time <= end { return time }
            func apart(_ a: Date, _ b: Date) -> Double {
                let d = abs(a.timeIntervalSince(b) / 3600).truncatingRemainder(dividingBy: 24)
                return min(d, 24 - d)
            }
            return apart(time, start) < apart(time, end) ? start : end
        }
    }

    /// The day as a ring (see `Ring`). The whole dial is faint, your day's window a
    /// little darker, the part behind you darker again; events are arcs, thicker when
    /// hard. `reveal` below 1 sweeps it in clockwise from the start of your day.
    static func ring(_ line: DayWindow, in canvas: inout GraphicsContext, rect: CGRect, now: Date?,
                     marker: Bool = true, done: Set<String>, ink: DayInk, labels: Bool = true,
                     reveal: Double = 1, scrub: Date? = nil) {
        let ring = Ring(in: rect, day: line.start)
        let round = ink.corner > 6
        func style(_ width: CGFloat) -> StrokeStyle {
            StrokeStyle(lineWidth: width, lineCap: round ? .round : .butt, lineJoin: .round)
        }
        let dial = CGRect(x: ring.center.x - ring.radius, y: ring.center.y - ring.radius, width: 2 * ring.radius, height: 2 * ring.radius)
        canvas.stroke(Path(ellipseIn: dial), with: .color(ink.text.opacity(0.05)), lineWidth: ring.width)
        if labels {
            // "6 AM", "12 PM", "6 PM" (or 06:00, 12:00, 18:00): it said "6" on both
            // sides, which left you to work out which was morning. Each is anchored by
            // its edge nearest the ring, so a wider label grows away from it.
            let out = ring.radius + ring.width / 2 + 6
            for (hour, anchor) in [(6.0, UnitPoint.trailing), (12.0, .bottom), (18.0, .leading)] {
                let time = ring.midnight.addingTimeInterval(hour * 3600)
                let text = canvas.resolve(Text(Formats.time(time, calendar: .current)).font(ink.label).foregroundStyle(ink.muted))
                canvas.draw(text, at: ring.point(ring.angle(time), radius: out), anchor: anchor)
            }
        }

        var drawn = canvas
        if reveal < 1 {
            let from = ring.angle(line.start)
            drawn.clip(to: ring.wedge(from: from, to: from + 2 * .pi * max(reveal, 0.001)))
        }
        let start = ring.angle(line.start), end = ring.angle(line.end)
        drawn.stroke(ring.arc(from: start, to: end), with: .color(ink.text.opacity(0.1)), style: style(ring.width))
        if let now, now > line.start {
            drawn.stroke(ring.arc(from: start, to: ring.angle(min(now, line.end))), with: .color(ink.text.opacity(0.16)), style: style(ring.width))
        }
        for event in line.events {
            let width = isHard(event) ? ring.width * 1.6 : ring.width
            var from = ring.angle(event.start), to = ring.angle(event.end)
            // A hair of space between neighbours; round ends reach past an arc by half
            // its width, so they're pulled in by that too.
            let gap: Double = 0.04 / 24 * 2 * Double.pi
            let cap: Double = round ? Double(width / 2 / ring.radius) : 0
            let trim = min(gap + cap, (to - from) * 0.4)
            from += trim
            to -= trim
            let arc = ring.arc(from: from, to: to)
            drawn.stroke(arc, with: .color(color(for: event, past: false, done: done, ink: ink)), style: style(width))
            if let now, now > event.start, !LoopFieldView.isPlan(event.title, done: done) {
                var gone = drawn
                gone.clip(to: ring.wedge(from: from - 0.5, to: ring.angle(now)))
                gone.stroke(arc, with: .color(color(for: event, past: true, done: done, ink: ink)), style: style(width))
            }
        }
        if let scrub {
            let a = ring.angle(scrub)
            var tick = Path()
            tick.move(to: ring.point(a, radius: ring.radius - ring.width * 1.4))
            tick.addLine(to: ring.point(a, radius: ring.radius + ring.width * 1.4))
            drawn.stroke(tick, with: .color(ink.muted.opacity(0.8)), lineWidth: 1)
        }
        if marker, reveal >= 1, let now {
            let at = ring.point(ring.angle(now))
            let outer = max(ring.width * 0.68, 4), inner = max(ring.width * 0.45, 2.5)
            canvas.fill(Path(ellipseIn: CGRect(x: at.x - outer, y: at.y - outer, width: 2 * outer, height: 2 * outer)), with: .color(ink.background))
            canvas.fill(Path(ellipseIn: CGRect(x: at.x - inner, y: at.y - inner, width: 2 * inner, height: 2 * inner)), with: .color(ink.accent))
        }
    }

    // MARK: Line

    /// Runa's line, still (no breathing): a loop for each event, solid behind you and
    /// dotted ahead, the event under way a little heavier, planned to-dos in the
    /// accent, and a dot at now.
    static func line(_ line: DayWindow, in canvas: inout GraphicsContext, size: CGSize, now: Date?,
                     done: Set<String>, ink: DayInk, inset: Double = 8, thin: Bool = false) {
        let points = DayLine.points(line.events, from: line.start, to: line.end, phase: 0,
                                    width: size.width, height: size.height, inset: inset, mark: .loops)
        guard !points.isEmpty else { return }
        func path(_ slice: [DayLine.Point]) -> Path {
            var path = Path()
            path.addLines(slice.map { CGPoint(x: $0.x, y: $0.y) })
            return path
        }
        let scale = ink.lineScale * (thin ? 0.8 : 1)
        let split = now.map { now in points.firstIndex { $0.time > now } ?? points.count } ?? 0
        canvas.stroke(path(Array(points[max(split - 1, 0)...])), with: .color(ink.muted),
                      style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round, lineJoin: .round, dash: [3, 4]))
        if split > 0 {
            canvas.stroke(path(Array(points[..<split])), with: .color(ink.text.opacity(0.9)),
                          style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: .round))
        }
        if let now, let live = line.events.firstIndex(where: { $0.start <= now && now < $0.end }) {
            canvas.stroke(path(points.filter { $0.event == live && $0.time <= now }), with: .color(ink.text),
                          style: StrokeStyle(lineWidth: 2.8 * scale, lineCap: .round, lineJoin: .round))
        }
        for (index, event) in line.events.enumerated() where LoopFieldView.isPlan(event.title, done: done) {
            canvas.stroke(path(points.filter { $0.event == index }), with: .color(ink.accent),
                          style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: .round))
        }
        if let now, let bead = DayLine.bead(in: points, at: now) {
            let outer: Double = thin ? 5 : 7, inner: Double = thin ? 3.5 : 5
            canvas.fill(Path(ellipseIn: CGRect(x: bead.x - outer, y: bead.y - outer, width: 2 * outer, height: 2 * outer)), with: .color(ink.background))
            canvas.fill(Path(ellipseIn: CGRect(x: bead.x - inner, y: bead.y - inner, width: 2 * inner, height: 2 * inner)), with: .color(ink.accent))
        }
    }
}

/// A made-up day in any of the three forms: a lecture, a hard lab, a planned to-do and
/// an evening call, with now early in the afternoon. For the intro, the look tiles and
/// the form picker, so each shows exactly what you'd get.
struct SampleDay: View {
    var graphic: DayGraphic = Theme.graphic
    var ink: DayInk = .current
    /// Hour labels and the ring's numbers and free time: on in the intro, off in the
    /// small previews.
    var detailed = false

    static var day: (line: DayWindow, now: Date) {
        let start = Calendar.current.startOfDay(for: Date())
        let at = { (hour: Double) in start.addingTimeInterval(hour * 3600) }
        let events = DayLine.arrange([
            .init(start: at(9), end: at(10.5), difficulty: 3, title: "Lecture"),
            .init(start: at(13), end: at(15), difficulty: 5, title: "Lab"),
            .init(start: at(16), end: at(17.5), difficulty: 3, title: "Focus · Essay"),
            .init(start: at(19), end: at(20), difficulty: 2, title: "Call"),
        ], from: at(8), to: at(23))
        return (line: (events: events, start: at(8), end: at(23)), now: at(14))
    }

    var body: some View {
        let (line, now) = Self.day
        Canvas { canvas, size in
            switch graphic {
            case .bar:
                if detailed {
                    let track = CGRect(x: 8, y: 12, width: size.width - 16, height: 18)
                    DayDrawing.bar(line, in: &canvas, track: track, now: now, done: [], ink: ink)
                    DayDrawing.hours(line, in: &canvas, track: track, y: track.maxY + 15, ink: ink)
                } else {
                    let track = CGRect(x: 2, y: size.height / 2 - 4, width: size.width - 4, height: min(12, size.height * 0.4))
                    DayDrawing.bar(line, in: &canvas, track: track, now: now, done: [], ink: ink, compact: true)
                }
            case .ring:
                let side = size.height
                let rect = detailed ? CGRect(origin: .zero, size: size) : CGRect(x: 0, y: 0, width: side, height: side)
                DayDrawing.ring(line, in: &canvas, rect: rect, now: now, done: [], ink: ink, labels: detailed)
            case .line:
                DayDrawing.line(line, in: &canvas, size: size, now: now, done: [], ink: ink,
                                inset: detailed ? 8 : 4, thin: !detailed)
            }
        }
        .overlay {
            if detailed && graphic == .ring {
                let free = DayLine.freeStretches(line.events, from: now, to: line.end).reduce(0.0) { $0 + $1.duration }
                RingCentre(big: DayForecast.duration(Int(free / 60)), small: "FREE LEFT", note: "Lab until 3 PM")
            }
        }
        .accessibilityHidden(true)
    }
}

/// The words in the middle of the ring: one number, what it is, and a short note.
struct RingCentre: View {
    let big: String
    let small: String
    var note: String?

    var body: some View {
        VStack(spacing: 1) {
            Text(big)
                .font(Theme.sans(.title3, .semibold))
                .monospacedDigit()
            Text(small)
                .font(Theme.mono(.caption2))
                .foregroundStyle(Theme.muted)
            if let note {
                Text(note)
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .padding(.top, 3)
            }
        }
        .frame(maxWidth: 112)
        .accessibilityHidden(true)
    }
}

/// Bar, Ring or Line, each drawn in your look, so you see what you'd get.
struct DayGraphicPicker: View {
    let selection: DayGraphic
    let pick: (DayGraphic) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs + 2) {
            Theme.label("Your day, drawn as")
            HStack(spacing: Space.s) {
                ForEach(DayGraphic.allCases) { graphic in
                    tile(graphic, selected: graphic == selection)
                }
            }
            Text(selection.summary + ".")
                .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func tile(_ graphic: DayGraphic, selected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(14), style: .continuous)
        return Button {
            Haptic.choice.play()
            withAnimation(.easeInOut(duration: 0.25)) { pick(graphic) }
        } label: {
            VStack(alignment: .leading, spacing: Space.xs + 2) {
                SampleDay(graphic: graphic)
                    .frame(height: 30)
                Text(graphic.name)
                    .font(Theme.sans(.subheadline, .semibold))
            }
            .padding(Space.s + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(Theme.wash(0.04)))
            .overlay(shape.strokeBorder(selected ? Theme.text : Theme.muted.opacity(0.35), lineWidth: selected ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(graphic.name): \(graphic.summary)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
