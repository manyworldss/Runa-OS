import SwiftUI

/// A day to draw: its events (already `DayLine.arrange`d) between your day start and
/// your day end.
typealias DayWindow = (events: [DayLine.Event], start: Date, end: Date)

/// How Runa draws your day, picked in setup and Settings. All four read the same way:
/// open pockets stay light, booked events carry weight, hard events stand out, planned
/// to-dos take your solid accent, and a crisp coaxial marker marks now.
///
/// - Arc (the default): a precision horizon arch of equal-length radial ticks across your
///   waking day, with remaining open time and live status nestled cleanly inside.
/// - Bar: a fine-ticked horizontal chrono-ruler (Cleveland & McGill, 1984).
/// - Ring: a 24-hour radial-tick chronograph dial with remaining open time in the middle.
/// - Line: Runa's original breathing handwriting line, a loop for each event.
enum DayGraphic: String, CaseIterable, Identifiable {
    case arc, bar, ring, line

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    /// A few words for the picker.
    var summary: String {
        switch self {
        case .arc: "A horizon arc of radial ticks across your waking day, with open time inside"
        case .bar: "A fine-ticked timeline ruler that fills in as the day goes"
        case .ring: "A 24-hour radial-tick dial with your open time in the middle"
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
    var background: Color
    /// The bar's corners (rounded in every look).
    var corner: CGFloat
    var lineScale: CGFloat
    var label: Font

    /// The look and accent you've picked.
    static var current: DayInk {
        DayInk(text: Theme.text, muted: Theme.muted, accent: Theme.accent,
               background: Theme.look.usesGlass ? Theme.cardBackground : Theme.background,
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

/// The precision drawing engine shared by every place the day appears.
enum DayDrawing {
    /// Events you've said are hard stand out: concentric dot on Arc/Ring, taller on Bar.
    static func isHard(_ event: DayLine.Event) -> Bool { event.difficulty >= 4 }

    /// An event's colour: a to-do you've planned in the accent (what you picked); the
    /// rest in ink, darkest when hard, quieter once behind you.
    static func color(for event: DayLine.Event, past: Bool, done: Set<String>, ink: DayInk) -> Color {
        if LoopFieldView.isPlan(event.title, done: done) { return ink.accent }
        return ink.text.opacity(past ? 0.38 : isHard(event) ? 0.92 : 0.72)
    }

    // MARK: Precision Horizon Arc

    /// True circular-arc geometry from a shared center `(cx, cy)` and constant radius `R`.
    /// Every radial tick shares the exact same length `tickLength`, running symmetrically
    /// from morning (left) through midday (crown) to evening (right).
    struct HorizonArc {
        let center: CGPoint
        let radius: CGFloat
        let tickLength: CGFloat
        let startAngle: Double
        let endAngle: Double
        let compact: Bool

        init(in rect: CGRect, compact: Bool = false) {
            self.compact = compact
            let halfSweep: Double = (compact ? 56.0 : 62.0) * .pi / 180
            startAngle = -.pi / 2 - halfSweep
            endAngle = -.pi / 2 + halfSweep

            let sinHalf = CGFloat(sin(halfSweep))
            let cosHalf = CGFloat(cos(halfSweep))
            let sideInset: CGFloat = compact ? 8 : 20
            let span = max(rect.width - 2 * sideInset, 20)

            tickLength = compact ? max(min(rect.height * 0.28, 7), 4) : 20
            // Exact clearance for crown tick cap + stroke/2 (2.4) + 6pt gap + 3.5pt ballRadius + 6pt top breathing room
            let ballAllowance: CGFloat = compact ? 4 : 18

            let maxRWidth = (span / 2) / sinHalf
            let bottomPad: CGFloat = compact ? 3 : 12
            let denom = max(1 - cosHalf, 0.2)
            let maxRHeight = max((rect.height - bottomPad - ballAllowance - tickLength * cosHalf) / denom, 18)

            radius = min(maxRWidth, maxRHeight)
            center = CGPoint(x: rect.midX, y: rect.minY + ballAllowance + radius)
        }

        func angle(for fraction: Double) -> Double {
            let clamped = min(max(fraction, 0), 1)
            return startAngle + (endAngle - startAngle) * clamped
        }

        func angle(forSlot index: Int, count: Int) -> Double {
            let t = count > 1 ? Double(index) / Double(count - 1) : 0.5
            return angle(for: t)
        }

        func radial(_ r: CGFloat, at angle: Double) -> CGPoint {
            CGPoint(x: center.x + r * CGFloat(cos(angle)), y: center.y + r * CGFloat(sin(angle)))
        }

        /// Converts a touch location to a time along the waking window.
        func time(at location: CGPoint, from start: Date, to end: Date) -> Date {
            let a = atan2(Double(location.y - center.y), Double(location.x - center.x))
            let fraction = min(max((a - startAngle) / (endAngle - startAngle), 0), 1)
            return start.addingTimeInterval(fraction * max(end.timeIntervalSince(start), 60))
        }
    }

    /// Draws the Precision Horizon Arc: equal-length radial ticks from a shared center and
    /// constant radius `R`, concentric dots inside hard-event caps, solid accent focus ticks,
    /// and the active-now indicator dot placed strictly coaxially along the focused tick's
    /// outward radial vector at `R + stroke/2 + 6 + ballRadius`.
    static func arc(
        _ data: DayArc,
        in canvas: inout GraphicsContext,
        rect: CGRect,
        ink: DayInk,
        compact: Bool = false,
        reveal: Double = 1,
        scrub: Date? = nil
    ) {
        let geom = HorizonArc(in: rect, compact: compact)
        let count = data.slots.count
        guard count > 0 else { return }

        let visibleCount = reveal >= 1 ? count : max(1, Int((Double(count) * reveal).rounded(.up)))
        let scrubIndex: Int? = scrub.map { time in
            let span = max(data.end.timeIntervalSince(data.start), 60)
            let t = min(max(time.timeIntervalSince(data.start) / span, 0), 1)
            return min(count - 1, max(0, Int((t * Double(count - 1)).rounded())))
        }

        // Subtle baseline inner horizon hairline framing the arch.
        if !compact {
            var guide = Path()
            let steps = 64
            let guideR = geom.radius - geom.tickLength - 5
            guide.addLines((0...steps).map { s in
                geom.radial(guideR, at: geom.angle(for: Double(s) / Double(steps)))
            })
            canvas.stroke(guide, with: .color(ink.text.opacity(0.06)), lineWidth: 0.75)
        }

        var focusedStroke: CGFloat = compact ? 2.2 : 4.4

        for slot in data.slots.prefix(visibleCount) {
            let theta = geom.angle(forSlot: slot.index, count: count)
            let isScrubbed = scrubIndex == slot.index

            let stroke: CGFloat
            let fill: Color
            if isScrubbed {
                stroke = compact ? 2.8 : 5.4
                fill = ink.text
            } else if slot.isNow {
                stroke = compact ? 2.6 : 4.8
                fill = ink.accent
                focusedStroke = stroke
            } else {
                switch slot.kind {
                case .free:
                    stroke = compact ? 1.4 : 2.5
                    fill = ink.text.opacity(slot.isPast ? 0.14 : 0.10)
                case .busy:
                    stroke = compact ? 2.1 : 4.1
                    fill = ink.text.opacity(slot.isPast ? 0.34 : 0.72)
                case .hard:
                    stroke = compact ? 2.5 : 4.8
                    fill = ink.text.opacity(slot.isPast ? 0.48 : 0.94)
                case .focus:
                    stroke = compact ? 2.4 : 4.6
                    fill = ink.accent
                }
            }

            // Equal-length radial tick: top = radial(R), base = radial(R - tickLength).
            let top = geom.radial(geom.radius, at: theta)
            let base = geom.radial(geom.radius - geom.tickLength, at: theta)
            var tick = Path()
            tick.move(to: base)
            tick.addLine(to: top)
            canvas.stroke(tick, with: .color(fill), style: StrokeStyle(lineWidth: stroke, lineCap: .round))

            // Concentric dot centered cleanly inside the rounded tick cap for hard events.
            if !compact, slot.kind == .hard, !slot.isNow, !isScrubbed {
                let dotR = stroke * 0.24 // strictly <= stroke * 0.25
                let capCenter = geom.radial(geom.radius, at: theta)
                canvas.fill(
                    Path(ellipseIn: CGRect(x: capCenter.x - dotR, y: capCenter.y - dotR, width: 2 * dotR, height: 2 * dotR)),
                    with: .color(ink.background)
                )
            }
        }

        // Coaxial active-now indicator dot: strictly along the focused tick's outward radial
        // vector at R + stroke/2 + gap (6pt) + ballRadius — identical visual clearance at
        // crown, quarter, or outermost tilted edge.
        if !compact, reveal >= 1, let focused = data.focusedIndex {
            let theta = geom.angle(forSlot: focused, count: count)
            let ballRadius: CGFloat = 3.5
            let gap: CGFloat = 6.0
            let dotCenter = geom.radial(geom.radius + focusedStroke / 2 + gap + ballRadius, at: theta)
            canvas.fill(
                Path(ellipseIn: CGRect(x: dotCenter.x - ballRadius, y: dotCenter.y - ballRadius, width: 2 * ballRadius, height: 2 * ballRadius)),
                with: .color(ink.accent)
            )
        }
    }

    // MARK: Chrono-Ruler Bar

    /// A fine-ticked horizontal time ruler: subtle hourly tick marks, crisp slim event blocks,
    /// solid accent for focus blocks, and a coaxial now needle with clean top bead clearance.
    static func bar(_ line: DayWindow, in canvas: inout GraphicsContext, track: CGRect, now: Date?,
                    marker: Bool = true, done: Set<String>, ink: DayInk, compact: Bool = false, scrub: Date? = nil) {
        let span = max(line.end.timeIntervalSince(line.start), 60)
        func x(_ time: Date) -> CGFloat {
            track.minX + CGFloat(min(max(time.timeIntervalSince(line.start) / span, 0), 1)) * track.width
        }

        // Subtle hourly ruler ticks along the top/bottom edge on non-compact bars.
        if !compact {
            let calendar = Calendar.current
            for hour in 0...24 {
                guard let time = calendar.date(bySettingHour: hour % 24, minute: 0, second: 0,
                                               of: hour == 24 ? line.end : line.start),
                      time >= line.start, time <= line.end else { continue }
                let tx = x(time)
                let major = hour % 4 == 0
                var tick = Path()
                tick.move(to: CGPoint(x: tx, y: track.maxY + 2))
                tick.addLine(to: CGPoint(x: tx, y: track.maxY + (major ? 6 : 4)))
                canvas.stroke(tick, with: .color(ink.text.opacity(major ? 0.22 : 0.11)), lineWidth: 0.75)
            }
        }

        let radius = min(compact ? 3 : 4.5, track.height / 2)
        canvas.fill(Path(roundedRect: track, cornerRadius: radius, style: .continuous), with: .color(ink.text.opacity(0.07)))
        let nowX = now.map { x($0) }
        if let nowX, nowX > track.minX + 1 {
            let behind = CGRect(x: track.minX, y: track.minY, width: nowX - track.minX, height: track.height)
            canvas.fill(Path(roundedRect: behind, cornerRadius: min(radius, behind.width / 2), style: .continuous),
                        with: .color(ink.text.opacity(0.11)))
        }
        for event in line.events {
            let grow: CGFloat = isHard(event) ? (compact ? 1.5 : 2.5) : 0
            let left = x(event.start), right = x(event.end)
            let rect = CGRect(x: left + 1, y: track.minY - grow, width: max(right - left - 2, 2.5), height: track.height + 2 * grow)
            let blockCorner = min(compact ? 2.5 : 3.5, rect.height / 2, rect.width / 2)
            let shape = Path(roundedRect: rect, cornerRadius: blockCorner, style: .continuous)
            canvas.fill(shape, with: .color(color(for: event, past: false, done: done, ink: ink)))
            if let nowX, nowX > rect.minX, !LoopFieldView.isPlan(event.title, done: done) {
                var gone = canvas
                gone.clip(to: Path(CGRect(x: rect.minX - 1, y: rect.minY - 1, width: nowX - rect.minX + 1, height: rect.height + 2)))
                gone.fill(shape, with: .color(color(for: event, past: true, done: done, ink: ink)))
            }
        }
        if marker, let nowX {
            let reach: CGFloat = compact ? 3 : 5
            let width: CGFloat = compact ? 1.5 : 2
            canvas.fill(Path(roundedRect: CGRect(x: nowX - width / 2, y: track.minY - reach, width: width, height: track.height + 2 * reach),
                             cornerRadius: width / 2), with: .color(ink.accent))
            if !compact {
                let dot: CGFloat = 3.5
                let gap: CGFloat = 4
                let top = track.minY - reach - gap - dot
                canvas.fill(Path(ellipseIn: CGRect(x: nowX - dot, y: top - dot, width: 2 * dot, height: 2 * dot)), with: .color(ink.accent))
            }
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

    // MARK: Precision Radial-Tick Ring

    /// A 24-hour radial-tick chronograph dial: noon at top, 6 PM on the right, midnight at bottom.
    struct Ring {
        let center: CGPoint
        let radius: CGFloat
        let width: CGFloat
        let midnight: Date

        init(in rect: CGRect, day: Date) {
            let side = min(rect.width, rect.height)
            center = CGPoint(x: rect.midX, y: rect.midY)
            // Leaves exact clearance for the coaxial outward now indicator + outer 12 PM label.
            radius = side * 0.315
            width = max(side * 0.068, 4.5)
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

    /// Draws the day as a 48-tick radial chronograph dial (one equal-length radial tick every
    /// 30 minutes around shared center `(cx, cy)` and constant radius `R`), with coaxial outward
    /// active-now dot at `R + stroke/2 + 6 + ballRadius`.
    static func ring(_ line: DayWindow, in canvas: inout GraphicsContext, rect: CGRect, now: Date?,
                     marker: Bool = true, done: Set<String>, ink: DayInk, labels: Bool = true,
                     reveal: Double = 1, scrub: Date? = nil) {
        let ring = Ring(in: rect, day: line.start)
        let compact = !labels
        let totalTicks = compact ? 24 : 48
        let step: TimeInterval = 86_400.0 / Double(totalTicks)
        let tickOuter = ring.radius + ring.width / 2
        let tickInner = ring.radius - ring.width / 2

        let activeEvents = line.events.filter { !LoopFieldView.isFinishedBlock($0.title, done: done) }
        var nowTickAngle: Double?
        var nowTickStroke: CGFloat = compact ? 2.0 : 3.2

        for i in 0..<totalTicks {
            let slotStart = ring.midnight.addingTimeInterval(Double(i) * step)
            let slotEnd = slotStart.addingTimeInterval(step)
            let mid = slotStart.addingTimeInterval(step / 2)
            let a = ring.angle(mid)

            let inWindow = slotEnd > line.start && slotStart < line.end
            let progress = (mid.timeIntervalSince(line.start)) / max(line.end.timeIntervalSince(line.start), 60)
            if reveal < 1 && inWindow && progress > reveal { continue }

            let overlapping = activeEvents.filter { event in
                min(event.end, slotEnd).timeIntervalSince(max(event.start, slotStart)) >= step * 0.25
            }
            let isFocus = overlapping.contains { LoopFieldView.isPlan($0.title, done: done) }
            let isHardSlot = overlapping.contains { isHard($0) }
            let isBusy = !overlapping.isEmpty
            let isPast = now.map { slotEnd <= $0 } ?? false
            let isNow = marker && now.map { $0 >= slotStart && $0 < slotEnd } ?? false

            let stroke: CGFloat
            let fill: Color
            if isNow {
                stroke = compact ? 2.0 : 3.4
                fill = ink.accent
                nowTickAngle = a
                nowTickStroke = stroke
            } else if isFocus {
                stroke = compact ? 1.8 : 3.2
                fill = ink.accent
            } else if isHardSlot {
                stroke = compact ? 2.0 : 3.4
                fill = ink.text.opacity(isPast ? 0.45 : 0.94)
            } else if isBusy {
                stroke = compact ? 1.7 : 2.9
                fill = ink.text.opacity(isPast ? 0.32 : 0.72)
            } else if inWindow {
                stroke = compact ? 1.0 : 1.7
                fill = ink.text.opacity(isPast ? 0.16 : 0.11)
            } else {
                stroke = compact ? 0.8 : 1.2
                fill = ink.text.opacity(0.05)
            }

            var tick = Path()
            tick.move(to: ring.point(a, radius: tickInner))
            tick.addLine(to: ring.point(a, radius: tickOuter))
            canvas.stroke(tick, with: .color(fill), style: StrokeStyle(lineWidth: stroke, lineCap: .round))

            if !compact, isHardSlot, !isNow {
                let dotR = stroke * 0.24
                let cap = ring.point(a, radius: tickOuter)
                canvas.fill(Path(ellipseIn: CGRect(x: cap.x - dotR, y: cap.y - dotR, width: 2 * dotR, height: 2 * dotR)),
                            with: .color(ink.background))
            }
        }

        if labels {
            let out = tickOuter + 16
            for (hour, anchor) in [(6.0, UnitPoint.trailing), (12.0, .bottom), (18.0, .leading)] {
                let time = ring.midnight.addingTimeInterval(hour * 3600)
                let text = canvas.resolve(Text(Formats.time(time, calendar: .current)).font(ink.label).foregroundStyle(ink.muted))
                canvas.draw(text, at: ring.point(ring.angle(time), radius: out), anchor: anchor)
            }
        }

        if let scrub {
            let a = ring.angle(scrub)
            var rule = Path()
            rule.move(to: ring.point(a, radius: tickInner - 4))
            rule.addLine(to: ring.point(a, radius: tickOuter + 4))
            canvas.stroke(rule, with: .color(ink.text), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }

        if marker, reveal >= 1, let a = nowTickAngle ?? now.map({ ring.angle($0) }) {
            if !compact {
                let ballRadius: CGFloat = 3.5
                let gap: CGFloat = 6.0
                let dotCenter = ring.point(a, radius: tickOuter + nowTickStroke / 2 + gap + ballRadius)
                canvas.fill(
                    Path(ellipseIn: CGRect(x: dotCenter.x - ballRadius, y: dotCenter.y - ballRadius, width: 2 * ballRadius, height: 2 * ballRadius)),
                    with: .color(ink.accent)
                )
            } else {
                let at = ring.point(a, radius: ring.radius)
                let dot: CGFloat = 2.4
                canvas.fill(Path(ellipseIn: CGRect(x: at.x - dot, y: at.y - dot, width: 2 * dot, height: 2 * dot)), with: .color(ink.accent))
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

/// A made-up day in any of the four forms: a lecture, a hard lab, a planned to-do and
/// an evening call, with now early in the afternoon. For setup, look tiles and the graphic picker.
struct SampleDay: View {
    var graphic: DayGraphic = Theme.graphic
    var ink: DayInk = .current
    /// Hour labels and center readouts: on in setup examples, off in compact tiles.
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
        let arcData = DayArc.make(events: line.events, from: line.start, to: line.end, now: now, calendar: .current)
        Canvas { canvas, size in
            switch graphic {
            case .arc:
                DayDrawing.arc(arcData, in: &canvas, rect: CGRect(origin: .zero, size: size), ink: ink, compact: !detailed)
            case .bar:
                if detailed {
                    let track = CGRect(x: 8, y: 14, width: size.width - 16, height: 10)
                    DayDrawing.bar(line, in: &canvas, track: track, now: now, done: [], ink: ink)
                    DayDrawing.hours(line, in: &canvas, track: track, y: track.maxY + 14, ink: ink)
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
            Text(small)
                .font(Theme.mono(.caption2, .medium))
                .kerning(1.2)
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
            Text(small)
                .font(Theme.mono(.caption2, .medium))
                .kerning(1.0)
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
