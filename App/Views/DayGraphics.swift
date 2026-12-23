import SwiftUI

/// A day to draw: its events (already `DayLine.arrange`d) between your day start and
/// your day end.
/// `closed`: empty time that isn't on offer (`RunaModel.closedTimes`).
typealias DayWindow = (events: [DayLine.Event], start: Date, end: Date, closed: [DateInterval])

/// How Runa draws your day, picked in setup and Settings. Arc, Bar and Ring draw the
/// same marks (see `DayDrawing`): events at their real length, hard ones thicker, planned
/// to-dos in your accent, open time ahead in a light wash of it, and a thumb at now.
///
/// - Arc (the default): the waking day over the top of a circle, open time left inside.
/// - Bar: the same, laid flat.
/// - Ring: the same around a 24-hour dial, open time left in the middle.
/// - Line: Runa's original breathing handwriting line, a loop for each event.
enum DayGraphic: String, CaseIterable, Identifiable {
    case arc, bar, ring, line

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    /// A few words for the picker.
    var summary: String {
        switch self {
        case .arc: "Your waking day over an arc, with the open time you have left inside"
        case .bar: "Your waking day laid flat, filling in as the day goes"
        case .ring: "All 24 hours around a dial, with your open time in the middle"
        case .line: "Runa's line: a loop for each event, taller when it's hard"
        }
    }

    /// Saved on this device. Arc is the flagship default unless you choose another.
    static var current: DayGraphic {
        get { UserDefaults.standard.string(forKey: "dayGraphic").flatMap(DayGraphic.init(rawValue:)) ?? .arc }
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
    /// Open time ahead (see `Accent.wash`).
    var openWash: Color
    var background: Color
    /// The bar's corners (rounded in every look).
    var corner: CGFloat
    var lineScale: CGFloat
    var label: Font

    /// The look and accent you've picked.
    static var current: DayInk {
        DayInk(text: Theme.text, muted: Theme.muted, accent: Theme.accent,
               openWash: Self.wash(AccentStore.shared.accent),
               background: Theme.look.usesGlass ? Theme.cardBackground : Theme.background,
               corner: Theme.corner(9), lineScale: Theme.lineScale, label: Theme.mono(.caption2))
    }
}

extension DayInk {
    /// An accent's wash for open time, at its own strength by day and by night.
    static func wash(_ accent: Accent) -> Color {
        let wash = accent.wash
        return Color(light: wash.shade.light, lightAlpha: wash.day, dark: wash.shade.dark, darkAlpha: wash.night)
    }
}

/// The drawing shared by every place the day appears (Dec 17 redesign).
///
/// Arc, Bar and Ring draw the same marks, so switching form never means learning a
/// new picture:
/// - one quiet track for the waking day, a shade darker for the part already gone;
/// - each event at its real length (Cleveland & McGill, 1984: length is read far more
///   accurately than a count of ticks), hard ones thicker and darker, a to-do you
///   planned in your accent;
/// - the open time still ahead in a light wash of the accent. It's the same time the
///   number in the middle adds up (`DayArc.openStretches`), so the picture and the
///   number say one thing. This stretches the accent's meaning from "now and what you
///   picked" to "your time"; it stays a light wash so solid accent still means those;
/// - a thumb at now, shaped like a slider's, so the drawing looks like something you
///   can hold and slide (a signifier, Norman 2013). While you inspect, it follows your
///   finger and a small accent dot stays at now.
enum DayDrawing {
    /// A focus block for a to-do that's still open: drawn in the accent.
    static func isPlan(_ title: String, done: Set<String>) -> Bool {
        title.hasPrefix("Focus · ") && !isFinishedBlock(title, done: done)
    }

    /// A focus block whose to-do you've ticked off.
    static func isFinishedBlock(_ title: String, done: Set<String>) -> Bool {
        title.hasPrefix("Focus · ") && done.contains(String(title.dropFirst("Focus · ".count)))
    }

    /// Events you've said are hard stand out: thicker and darker.
    static func isHard(_ event: DayLine.Event) -> Bool { event.difficulty >= 4 }

    /// How strong each mark is, as a share of the text colour (the accent for open time).
    enum Weight {
        static let track = 0.05
        static let trackPast = 0.075
        static let busy = 0.55
        static let busyPast = 0.26
        static let hard = 0.9
        static let hardPast = 0.32
        /// A planned to-do already behind you.
        static let planPast = 0.5
    }

    /// An event's colour: a to-do you've planned in the accent; the rest in ink,
    /// darkest when hard, quieter once behind you.
    static func color(_ kind: DayArc.SlotKind, past: Bool, ink: DayInk) -> Color {
        switch kind {
        case .focus: ink.accent.opacity(past ? Weight.planPast : 1)
        case .hard: ink.text.opacity(past ? Weight.hardPast : Weight.hard)
        case .busy, .free: ink.text.opacity(past ? Weight.busyPast : Weight.busy)
        }
    }

    /// Drawn in this order, so hard events and planned to-dos sit on top.
    private static func layer(_ kind: DayArc.SlotKind) -> Int {
        switch kind {
        case .free: 0
        case .busy: 1
        case .hard: 2
        case .focus: 3
        }
    }

    /// The thumb at now: white, lifted, ringed in `ring` (the accent at now, the text
    /// colour while you inspect). Like the thumb of a system slider, which is what
    /// tells you that you can hold and move it.
    static func thumb(at point: CGPoint, radius r: CGFloat, ring: Color, in canvas: inout GraphicsContext) {
        var lifted = canvas
        lifted.addFilter(.shadow(color: .black.opacity(0.24), radius: r * 0.3, x: 0, y: r * 0.15))
        lifted.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r)), with: .color(.white))
        let width = max(r * 0.35, 1.5)
        let inner = r - width / 2 - r * 0.08
        canvas.stroke(Path(ellipseIn: CGRect(x: point.x - inner, y: point.y - inner, width: 2 * inner, height: 2 * inner)),
                      with: .color(ring), lineWidth: width)
    }

    /// Now on a small drawing (tiles, Week rows): an accent dot with a gap around it.
    static func dot(at point: CGPoint, radius r: CGFloat, ink: DayInk, in canvas: inout GraphicsContext) {
        let halo = r + max(r * 0.45, 1.2)
        canvas.fill(Path(ellipseIn: CGRect(x: point.x - halo, y: point.y - halo, width: 2 * halo, height: 2 * halo)), with: .color(ink.background))
        canvas.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r)), with: .color(ink.accent))
    }

    // MARK: Dials (Arc and Ring)

    /// A circular track a day is drawn on: the top of a circle (Arc) or all 24 hours
    /// (Ring). `angle` turns a time into radians from three o'clock, clockwise on screen.
    struct Dial {
        let center: CGPoint
        let radius: CGFloat
        let angle: (Date) -> Double

        func point(_ a: Double, radius r: CGFloat? = nil) -> CGPoint {
            let length = r ?? radius
            return CGPoint(x: center.x + length * CGFloat(cos(a)), y: center.y + length * CGFloat(sin(a)))
        }

        /// Along the track from one angle to another, fine enough to look smooth.
        func path(from a0: Double, to a1: Double, radius r: CGFloat? = nil) -> Path {
            let steps = max(2, Int(abs(a1 - a0) * 90))
            var path = Path()
            path.addLines((0...steps).map { point(a0 + (a1 - a0) * Double($0) / Double(steps), radius: r) })
            return path
        }

        /// From one time to another, each end pulled in by `inset` points so a round cap
        /// ends where the time does. Too short to pull in: a dot in the middle.
        func path(_ start: Date, _ end: Date, inset: CGFloat, radius r: CGFloat? = nil) -> Path {
            let pull = Double(inset / max(r ?? radius, 1))
            var a0 = angle(start) + pull, a1 = angle(end) - pull
            if a1 <= a0 {
                let middle = (angle(start) + angle(end)) / 2
                a0 = middle
                a1 = middle + 0.0001
            }
            return path(from: a0, to: a1, radius: r)
        }

        /// The slice of the drawing between two angles, to clip to the past or the future.
        func wedge(from a0: Double, to a1: Double) -> Path {
            let steps = max(2, Int(abs(a1 - a0) * 30))
            var path = Path()
            path.move(to: center)
            for step in 0...steps {
                path.addLine(to: point(a0 + (a1 - a0) * Double(step) / Double(steps), radius: radius * 3 + 40))
            }
            path.closeSubpath()
            return path
        }
    }

    /// Everything a dial shows (shared by Arc and Ring).
    private struct DialDay {
        let start: Date
        let end: Date
        let blocks: [DayArc.Block]
        let open: [DateInterval]
        /// Splits past from ahead; nil on another day or once the day is over.
        let now: Date?
        let finished: Bool
    }

    private static func drawDial(_ dial: Dial, _ day: DialDay, in canvas: inout GraphicsContext, width w: CGFloat,
                                 thumbRadius: CGFloat, pips: Bool, compact: Bool, marker: Bool, ink: DayInk,
                                 reveal: Double, scrub: Date?) {
        let startA = dial.angle(day.start), endA = dial.angle(day.end)
        let nowA = day.now.map(dial.angle)
        // Room past each end of the window for round caps.
        let margin = 0.3

        var base = canvas
        if reveal < 1 {
            base.clip(to: dial.wedge(from: startA - margin, to: startA + (endA - startA) * max(reveal, 0.001)))
        }

        /// Draws once for the past and once for what's ahead, each clipped to its side of now.
        func split(_ draw: (inout GraphicsContext, Bool) -> Void) {
            if day.finished { draw(&base, true); return }
            guard let nowA else { draw(&base, false); return }
            var before = base
            before.clip(to: dial.wedge(from: startA - margin, to: nowA))
            draw(&before, true)
            var after = base
            after.clip(to: dial.wedge(from: nowA, to: endA + margin))
            draw(&after, false)
        }

        // The waking day.
        split { context, past in
            context.stroke(dial.path(from: startA, to: endA),
                           with: .color(ink.text.opacity(past ? Weight.trackPast : Weight.track)),
                           style: StrokeStyle(lineWidth: w, lineCap: .round))
        }

        // A pip inside the track at each hour, a little stronger at noon and 6 PM.
        if pips {
            let calendar = Calendar.current
            var hour = calendar.dateInterval(of: .hour, for: day.start)?.end ?? day.end
            while hour < day.end {
                let major = [12, 18].contains(calendar.component(.hour, from: hour))
                let size: CGFloat = major ? 1.7 : 1.1
                let at = dial.point(dial.angle(hour), radius: dial.radius - w / 2 - 6)
                base.fill(Path(ellipseIn: CGRect(x: at.x - size, y: at.y - size, width: 2 * size, height: 2 * size)),
                          with: .color(ink.text.opacity(major ? 0.3 : 0.17)))
                hour = hour.addingTimeInterval(3600)
            }
        }

        // Open time still ahead.
        for stretch in day.open {
            base.stroke(dial.path(stretch.start, stretch.end, inset: w / 2 + (compact ? 1 : 2)),
                        with: .color(ink.openWash),
                        style: StrokeStyle(lineWidth: w, lineCap: .round))
        }

        // Events at their real length.
        let ordered = day.blocks.sorted { layer($0.kind) < layer($1.kind) }
        split { context, past in
            for block in ordered {
                let width = block.kind == .hard ? w + (compact ? 1.5 : 5) : w
                context.stroke(dial.path(block.start, block.end, inset: width / 2 + (compact ? 0.75 : 1.5)),
                               with: .color(color(block.kind, past: past, ink: ink)),
                               style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
        }

        guard reveal >= 1 else { return }
        if marker, !day.finished, let nowA {
            if compact {
                dot(at: dial.point(nowA), radius: max(w * 0.55, 2.2), ink: ink, in: &canvas)
            } else if scrub == nil {
                thumb(at: dial.point(nowA), radius: thumbRadius, ring: ink.accent, in: &canvas)
            } else {
                dot(at: dial.point(nowA), radius: 3, ink: ink, in: &canvas)
            }
        }
        if let scrub, !compact {
            let held = min(max(scrub, day.start), day.end)
            thumb(at: dial.point(dial.angle(held)), radius: thumbRadius, ring: ink.text, in: &canvas)
        }
    }

    // MARK: Arc

    /// The top of a circle, morning on the left and evening on the right, with room
    /// above for the thumb.
    struct HorizonArc {
        let center: CGPoint
        let radius: CGFloat
        /// The track's thickness.
        let width: CGFloat
        let startAngle: Double
        let endAngle: Double

        init(in rect: CGRect, compact: Bool = false) {
            let half = (compact ? 70.0 : 74.0) * .pi / 180
            startAngle = -.pi / 2 - half
            endAngle = -.pi / 2 + half
            width = compact ? max(min(rect.height * 0.16, 6), 3.5) : 13
            // Above the crown: the thumb and its shadow. Below the ends: half a thumb.
            let above: CGFloat = compact ? width : 14
            let below: CGFloat = compact ? width / 2 + 1 : 11
            let side: CGFloat = compact ? width / 2 + 2 : 16
            let byWidth = (rect.width / 2 - side) / CGFloat(sin(half))
            let byHeight = (rect.height - above - below) / CGFloat(1 - cos(half))
            radius = max(min(byWidth, byHeight), 10)
            center = CGPoint(x: rect.midX, y: rect.minY + above + radius)
        }

        func angle(for fraction: Double) -> Double {
            startAngle + (endAngle - startAngle) * min(max(fraction, 0), 1)
        }

        func dial(from start: Date, to end: Date) -> Dial {
            let span = max(end.timeIntervalSince(start), 60)
            return Dial(center: center, radius: radius) { angle(for: $0.timeIntervalSince(start) / span) }
        }

        /// The time under a finger, kept to the waking window.
        func time(at location: CGPoint, from start: Date, to end: Date) -> Date {
            let a = atan2(Double(location.y - center.y), Double(location.x - center.x))
            let fraction = min(max((a - startAngle) / (endAngle - startAngle), 0), 1)
            return start.addingTimeInterval(fraction * max(end.timeIntervalSince(start), 60))
        }
    }

    /// The Arc: the waking day over the top of a circle, with the open time left and
    /// what's next in the space underneath (`ArcCentre`).
    static func arc(
        _ data: DayArc,
        in canvas: inout GraphicsContext,
        rect: CGRect,
        ink: DayInk,
        compact: Bool = false,
        reveal: Double = 1,
        scrub: Date? = nil
    ) {
        let geometry = HorizonArc(in: rect, compact: compact)
        let span = max(data.end.timeIntervalSince(data.start), 60)
        let now = data.nowFraction.map { data.start.addingTimeInterval($0 * span) }
        let day = DialDay(start: data.start, end: data.end, blocks: data.blocks, open: data.openStretches,
                          now: now, finished: data.isFinished)
        drawDial(geometry.dial(from: data.start, to: data.end), day, in: &canvas, width: geometry.width,
                 thumbRadius: 10, pips: !compact, compact: compact, marker: true, ink: ink,
                 reveal: reveal, scrub: scrub)
    }

    // MARK: Bar

    /// Where Today's bar sits in its drawing: inset so the thumb fits at either end.
    static func barTrack(width: CGFloat, y: CGFloat, height: CGFloat = 12) -> CGRect {
        CGRect(x: 10, y: y, width: max(width - 20, 1), height: height)
    }

    /// The day laid flat: the Arc's marks on a straight track. `open` tints the open
    /// time ahead (Today and a day you're peeking at); Week rows and the day card keep
    /// it off, since Week marks free time for a picked to-do itself.
    static func bar(_ line: DayWindow, in canvas: inout GraphicsContext, track: CGRect, now: Date?,
                    marker: Bool = true, done: Set<String>, ink: DayInk, compact: Bool = false,
                    scrub: Date? = nil, open: Bool = false) {
        let span = max(line.end.timeIntervalSince(line.start), 60)
        func x(_ time: Date) -> CGFloat {
            track.minX + CGFloat(min(max(time.timeIntervalSince(line.start) / span, 0), 1)) * track.width
        }
        func capsule(_ rect: CGRect) -> Path {
            Path(roundedRect: rect, cornerRadius: min(rect.height, rect.width) / 2, style: .continuous)
        }
        let finished = now.map { $0 >= line.end } ?? false
        let nowX = finished ? nil : now.map { x($0) }

        /// Draws once for the past and once for what's ahead, each clipped to its side of now.
        func split(_ draw: (inout GraphicsContext, Bool) -> Void) {
            if finished { draw(&canvas, true); return }
            guard let nowX else { draw(&canvas, false); return }
            var before = canvas
            before.clip(to: Path(CGRect(x: track.minX - 20, y: track.minY - 20, width: nowX - track.minX + 20, height: track.height + 40)))
            draw(&before, true)
            var after = canvas
            after.clip(to: Path(CGRect(x: nowX, y: track.minY - 20, width: track.maxX - nowX + 20, height: track.height + 40)))
            draw(&after, false)
        }

        split { context, past in
            context.fill(capsule(track), with: .color(ink.text.opacity(past ? Weight.trackPast : Weight.track)))
        }

        if open {
            for stretch in DayArc.openStretches(line.events, from: line.start, to: line.end, now: now, finishedNames: done, closed: line.closed) {
                // Centred in its gap, so a stretch shorter than the bar is thick (half an
                // hour before the gym) stays between its neighbours.
                let size = max(x(stretch.end) - x(stretch.start) - 4, track.height)
                let rect = CGRect(x: (x(stretch.start) + x(stretch.end)) / 2 - size / 2, y: track.minY, width: size, height: track.height)
                canvas.fill(capsule(rect), with: .color(ink.openWash))
            }
        }

        let gap: CGFloat = compact ? 0.75 : 1.5
        let kinds = line.events.map { event -> DayArc.SlotKind in
            DayDrawing.isPlan(event.title, done: done) ? .focus : isHard(event) ? .hard : .busy
        }
        let ordered = zip(line.events, kinds).sorted { layer($0.1) < layer($1.1) }
        split { context, past in
            for (event, kind) in ordered {
                let grow: CGFloat = kind == .hard ? (compact ? 1.5 : 2.5) : 0
                let left = x(event.start), right = x(event.end)
                let shortest: CGFloat = compact ? 3 : track.height * 0.8
                let width = max(right - left - 2 * gap, shortest)
                let rect = CGRect(x: (left + right) / 2 - width / 2, y: track.minY - grow, width: width, height: track.height + 2 * grow)
                context.fill(capsule(rect), with: .color(color(kind, past: past, ink: ink)))
            }
        }

        if marker, let nowX {
            let at = CGPoint(x: nowX, y: track.midY)
            if compact {
                dot(at: at, radius: max(track.height * 0.32, 2.2), ink: ink, in: &canvas)
            } else if scrub == nil {
                thumb(at: at, radius: 10, ring: ink.accent, in: &canvas)
            } else {
                dot(at: at, radius: 3, ink: ink, in: &canvas)
            }
        }
        if let scrub, !compact {
            thumb(at: CGPoint(x: x(scrub), y: track.midY), radius: 10, ring: ink.text, in: &canvas)
        }
    }

    /// Hour labels under a bar: its start and end, and every fourth hour between them
    /// where the actual resolved widths leave clean room (never collides at large text sizes).
    static func hours(_ line: DayWindow, in canvas: inout GraphicsContext, track: CGRect, y: CGFloat, ink: DayInk) {
        let calendar = Calendar.current
        let span = max(line.end.timeIntervalSince(line.start), 60)
        func x(_ time: Date) -> CGFloat {
            track.minX + CGFloat(min(max(time.timeIntervalSince(line.start) / span, 0), 1)) * track.width
        }
        var labels: [(time: Date, anchor: UnitPoint)] = [(line.start, .leading), (line.end, .trailing)]
        func resolved(_ time: Date) -> GraphicsContext.ResolvedText {
            canvas.resolve(Text(Formats.time(time, calendar: calendar))
                .font(ink.label)
                .foregroundStyle(ink.muted))
        }
        let startRight = track.minX + resolved(line.start).measure(in: CGSize(width: 200, height: 40)).width + 10
        let endLeft = track.maxX - resolved(line.end).measure(in: CGSize(width: 200, height: 40)).width - 10
        var lastRight = startRight
        for hour in stride(from: 4, to: 24, by: 4) {
            guard let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: line.start),
                  time > line.start, time < line.end else { continue }
            let center = x(time)
            let halfWidth = resolved(time).measure(in: CGSize(width: 200, height: 40)).width / 2
            guard center - halfWidth >= lastRight, center + halfWidth <= endLeft else { continue }
            labels.append((time, .center))
            lastRight = center + halfWidth + 10
        }
        for label in labels {
            canvas.draw(resolved(label.time), at: CGPoint(x: x(label.time), y: y), anchor: label.anchor)
        }
    }

    // MARK: Ring

    /// A 24-hour dial: noon at the top, 6 PM on the right, midnight at the bottom.
    struct Ring {
        let center: CGPoint
        let radius: CGFloat
        let width: CGFloat
        let midnight: Date

        init(in rect: CGRect, day: Date, compact: Bool = false) {
            let side = min(rect.width, rect.height)
            center = CGPoint(x: rect.midX, y: rect.midY)
            // Leaves room outside for the thumb and the 12 PM label.
            radius = side * 0.315
            width = compact ? max(side * 0.09, 3) : max(side * 0.06, 5)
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

        var dial: Dial { Dial(center: center, radius: radius, angle: angle) }

        /// The time under a finger, kept to the day's window.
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

    /// The Ring: the same marks around a 24-hour dial, the hours you sleep a hairline.
    static func ring(_ line: DayWindow, in canvas: inout GraphicsContext, rect: CGRect, now: Date?,
                     marker: Bool = true, done: Set<String>, ink: DayInk, labels: Bool = true,
                     reveal: Double = 1, scrub: Date? = nil) {
        let compact = !labels
        let ring = Ring(in: rect, day: line.start, compact: compact)
        let dial = ring.dial
        let data = DayArc.make(events: line.events, from: line.start, to: line.end, now: now,
                               finishedNames: done, closed: line.closed, calendar: .current)
        let span = max(line.end.timeIntervalSince(line.start), 60)
        let nowInDay = data.nowFraction.map { line.start.addingTimeInterval($0 * span) }

        // The night: from the end of your day round to its start.
        let startA = ring.angle(line.start)
        var endA = ring.angle(line.end)
        if endA <= startA { endA += 2 * .pi }
        canvas.stroke(dial.path(from: endA, to: startA + 2 * .pi), with: .color(ink.text.opacity(0.09)),
                      style: StrokeStyle(lineWidth: compact ? 1 : 1.5, lineCap: .round))

        let day = DialDay(start: line.start, end: line.end, blocks: data.blocks, open: data.openStretches,
                          now: nowInDay, finished: data.isFinished)
        // No hour pips: the Ring has its hours outside, and pips crowded the words inside.
        drawDial(dial, day, in: &canvas, width: ring.width, thumbRadius: max(ring.width * 0.8, 7),
                 pips: false, compact: compact, marker: marker, ink: ink, reveal: reveal, scrub: scrub)

        if labels {
            let out = ring.radius + ring.width / 2 + 16
            for (hour, anchor) in [(6.0, UnitPoint.trailing), (12.0, .bottom), (18.0, .leading)] {
                let time = ring.midnight.addingTimeInterval(hour * 3600)
                let text = canvas.resolve(Text(Formats.time(time, calendar: .current)).font(ink.label).foregroundStyle(ink.muted))
                canvas.draw(text, at: ring.point(ring.angle(time), radius: out), anchor: anchor)
            }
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
        for (index, event) in line.events.enumerated() where DayDrawing.isPlan(event.title, done: done) {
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

/// A made-up day in any of the four forms: a lecture, a hard lab, a planned to-do and
/// an evening call, with now early in the afternoon. For setup, look tiles and the graphic picker.
struct SampleDay: View {
    var graphic: DayGraphic = Theme.graphic
    var ink: DayInk = .current
    /// Hour labels and center readouts: on in setup examples, off in compact tiles.
    var detailed = false
    /// Whether the planned to-do (Focus · Essay, 4 PM) is on the day. Setup's example
    /// starts without it and adds it, to show a to-do getting a time.
    var planned = true

    static func day(planned: Bool = true) -> (line: DayWindow, now: Date) {
        let start = Calendar.current.startOfDay(for: Date())
        let at = { (hour: Double) in start.addingTimeInterval(hour * 3600) }
        var items: [DayLine.Event] = [
            .init(start: at(9), end: at(10.5), difficulty: 3, title: "Lecture"),
            .init(start: at(13), end: at(15), difficulty: 5, title: "Lab"),
            .init(start: at(19), end: at(20), difficulty: 2, title: "Call"),
        ]
        if planned { items.insert(.init(start: at(16), end: at(17.5), difficulty: 3, title: "Focus · Essay"), at: 2) }
        let events = DayLine.arrange(items, from: at(8), to: at(23))
        return (line: (events: events, start: at(8), end: at(23), closed: []), now: at(14))
    }

    var body: some View {
        let (line, now) = Self.day(planned: planned)
        let arcData = DayArc.make(events: line.events, from: line.start, to: line.end, now: now, calendar: .current)
        Canvas { canvas, size in
            switch graphic {
            case .arc:
                DayDrawing.arc(arcData, in: &canvas, rect: CGRect(origin: .zero, size: size), ink: ink, compact: !detailed)
            case .bar:
                if detailed {
                    let track = DayDrawing.barTrack(width: size.width, y: 12)
                    DayDrawing.bar(line, in: &canvas, track: track, now: now, done: [], ink: ink, open: true)
                    DayDrawing.hours(line, in: &canvas, track: track, y: track.maxY + 16, ink: ink)
                } else {
                    let track = CGRect(x: 2, y: size.height / 2 - 3.5, width: size.width - 4, height: min(7, size.height * 0.28))
                    DayDrawing.bar(line, in: &canvas, track: track, now: now, done: [], ink: ink, compact: true)
                }
            case .ring:
                let rect = CGRect(origin: .zero, size: size)
                DayDrawing.ring(line, in: &canvas, rect: rect, now: now, done: [], ink: ink, labels: detailed)
            case .line:
                DayDrawing.line(line, in: &canvas, size: size, now: now, done: [], ink: ink,
                                inset: detailed ? 8 : 4, thin: !detailed)
            }
        }
        .overlay(alignment: graphic == .arc ? .bottom : .center) {
            if detailed && graphic == .arc {
                ArcCentre(big: arcData.primaryFigure, small: arcData.primaryLabel, note: arcData.statusLine)
                    .padding(.bottom, Space.s)
            } else if detailed && graphic == .ring {
                RingCentre(big: arcData.primaryFigure, small: arcData.primaryLabel, note: arcData.statusLine)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Centered readout nestled cleanly inside the Horizon Arc's negative space.
struct ArcCentre: View {
    let big: String
    let small: String
    var note: String?

    var body: some View {
        VStack(spacing: 3) {
            if big.contains(where: \.isNumber) {
                TightFigure(text: big, style: .title, fillsWidth: false, alignment: .center)
                    .foregroundStyle(Theme.text)
            } else {
                Text(big)
                    .font(Theme.sans(.title, .semibold))
                    .tracking(-0.5)
                    .foregroundStyle(Theme.text)
            }
            Text(small.sentenceCased)
                .font(Theme.sans(.footnote, .medium))
                .foregroundStyle(Theme.muted)
            if let note {
                Text(note)
                    .font(Theme.sans(.caption, .medium))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: 210)
        .accessibilityHidden(true)
    }
}

/// The words in the middle of the ring: one number, what it is, and a short note.
struct RingCentre: View {
    let big: String
    let small: String
    var note: String?

    var body: some View {
        VStack(spacing: 2) {
            if big.contains(where: \.isNumber) {
                TightFigure(text: big, style: .title3, fillsWidth: false, alignment: .center)
                    .foregroundStyle(Theme.text)
            } else {
                Text(big)
                    .font(Theme.sans(.title3, .semibold))
                    .foregroundStyle(Theme.text)
            }
            Text(small.sentenceCased)
                .font(Theme.sans(.caption, .medium))
                .foregroundStyle(Theme.muted)
            if let note {
                Text(note)
                    .font(Theme.sans(.caption2))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: 112)
        .accessibilityHidden(true)
    }
}

/// Arc, Bar, Ring or Line in a clean 2×2 grid, each drawn in your look.
struct DayGraphicPicker: View {
    let selection: DayGraphic
    let pick: (DayGraphic) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: Space.s),
        GridItem(.flexible(), spacing: Space.s)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Theme.label("Your day, drawn as")
            LazyVGrid(columns: columns, spacing: Space.s) {
                ForEach(DayGraphic.allCases) { graphic in
                    tile(graphic, selected: graphic == selection)
                }
            }
            Text(selection.summary + ".")
                .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func tile(_ graphic: DayGraphic, selected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(14), style: .continuous)
        return Button {
            Haptic.choice.play()
            withAnimation(.easeInOut(duration: 0.25)) { pick(graphic) }
        } label: {
            VStack(alignment: .center, spacing: Space.xs + 2) {
                SampleDay(graphic: graphic)
                    .frame(height: 36)
                    .frame(maxWidth: .infinity)
                Text(graphic.name)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(selected ? Theme.text : Theme.muted)
            }
            .padding(Space.m)
            .frame(maxWidth: .infinity, alignment: .center)
            .background(shape.fill(Theme.look.usesGlass ? Theme.text.opacity(selected ? 0.06 : 0.03) : Theme.wash(0.04)))
            .overlay(shape.strokeBorder(selected ? Theme.accent : Theme.muted.opacity(0.25), lineWidth: selected ? 1.5 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(graphic.name): \(graphic.summary)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
