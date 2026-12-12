import SwiftUI

/// Today at the top of the screen, in the form you picked (`DayGraphic`): a bar that
/// fills in as the day goes (the default), a ring with the free time you have left in
/// the middle, or Runa's line. Each draws itself in once when Runa opens, says what's
/// next, and can be read with a finger. The rest of this comment is about the line.
///
/// Runa's signature: today as one line, drawn like handwriting.
///
/// - The line runs from your day start (left) to your day end (right). Each event is a
///   loop at its real time; free time is the line running flat (`DayLine`).
/// - Kept from the old loop field: thin lines, loops that breathe slowly (six breaths a
///   minute, each a little out of step), wider loops for longer events and taller ones
///   for harder events, and one accent colour for what's happening now.
/// - New: behind you the line is solid, ahead it's faint and dotted, and a small bead
///   marks now. It moves at the real pace of the day, which you'll never see happen.
/// - Touch and hold, then slide, to read it: "Lab · 1–3 PM", "Free · 3–7 PM".
/// - Once your day is over, its loops gather into the old fan, Runa's mark: the shape
///   of a finished day.
///
/// - Livelier, with each change carrying meaning: to-dos you've planned are loops in
///   the accent (the accent means "now, and what you've picked"); a small label above
///   the line says what's next ("Lab in 40 min", "Free until 3 PM"); and the line
///   draws itself in, left to right, once when Runa opens.
///
/// What moves by itself is the breathing and that one draw-in, and with Reduce Motion
/// on, neither does: movement in the corner of your eye pulls attention, which is what
/// Runa exists to reduce (Weiser & Brown, 1996).
struct LoopFieldView: View {
    let model: RunaModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrub: Date?
    @State private var lastStretch: DayLine.Stretch?
    /// The drawn size, for turning a finger's position into a time.
    @State private var size = CGSize(width: 360, height: 120)
    /// Set once the draw-in has played, so the bar and ring stop redrawing every frame
    /// (they don't breathe; only the line does).
    @State private var settled = false
    /// When the line was first shown since Runa opened, for the draw-in. It plays once,
    /// not every time the screen reappears: coming back from Settings after picking a
    /// look replayed it, and the solid part of the line (the day you've had so far)
    /// redrawing from the left read as your progress starting over. On a fresh start it
    /// waits for the opening to hand over, so it draws in where you can see it.
    private static let firstShown = Opening.drawInStart

    /// How long the line takes to draw itself in.
    private static let drawIn: TimeInterval = 0.9

    /// Height as a fraction of width.
    private let aspect = 0.34

    var body: some View {
        let line = model.todayLine()
        let finished = model.now >= line.end
        // Read here, not in a Canvas, so picking another form or look redraws it.
        let graphic = Theme.graphic
        Group {
            switch graphic {
            case .line: loops(line, finished: finished)
            case .bar: bar(line, finished: finished)
            case .ring: ring(line, finished: finished)
            }
        }
        .overlay(alignment: .topLeading) { scrubLabel(line) }
        .background {
            GeometryReader { geometry in
                Color.clear
                    .onAppear { size = geometry.size }
                    .onChange(of: geometry.size) { _, new in size = new }
            }
        }
        .contentShape(Rectangle())
        .gesture(scrubbing(line, graphic: graphic), including: finished ? .none : .all)
        .animation(.easeInOut(duration: 0.6), value: finished)
        .animation(.easeInOut(duration: 0.3), value: graphic)
        .task {
            // The bar and ring stop animating once drawn in.
            let left = Self.drawIn - Date().timeIntervalSince(Self.firstShown)
            if left > 0 { try? await Task.sleep(for: .seconds(left + 0.05)) }
            settled = true
        }
        .accessibilityElement()
        .accessibilityLabel(finished ? "Today is done." : DayLine.summary(line.events, now: model.now, from: line.start, to: line.end, calendar: .current))
    }

    /// How much of the day is drawn yet: 0 to 1 over the draw-in, eased out.
    private func reveal(at date: Date) -> Double {
        if reduceMotion { return 1 }
        let elapsed = min(1, max(0, date.timeIntervalSince(Self.firstShown) / Self.drawIn))
        return 1 - pow(1 - elapsed, 3)
    }

    // MARK: The three forms

    /// The line: breathing loops, the fan once the day is over.
    @ViewBuilder
    private func loops(_ line: DayWindow, finished: Bool) -> some View {
        let accent = Theme.accent
        // To-dos you've ticked off: their blocks stop being "what you picked".
        let done = model.finishedNames
        // Read here, not in the Canvas, so picking another look redraws the line.
        let scale = Theme.lineScale
        let look = Theme.look
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let phase = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate * 2 * .pi / LoopField.breathPeriod
            let shown = reveal(at: context.date)
            Canvas { canvas, size in
                if finished {
                    drawFan(in: &canvas, size: size, phase: phase)
                } else {
                    drawLine(line, in: &canvas, size: size, phase: phase, now: context.date, accent: accent, done: done, scale: scale,
                             mark: look.mark, join: look.lineJoin, reveal: shown)
                }
            }
        }
        .aspectRatio(1 / aspect, contentMode: .fit)
        .overlay(alignment: .bottom) { ends(line, finished: finished) }
        .overlay { if scrub == nil && !finished { nextUpLabel(line) } }
    }

    /// The bar: a timeline that fills in as the day goes, with hours under it.
    @ViewBuilder
    private func bar(_ line: DayWindow, finished: Bool) -> some View {
        let ink = DayInk.current
        let done = model.finishedNames
        let now = model.now
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || settled)) { context in
            // Once settled, drawn in whatever the timeline's date: a paused timeline keeps
            // the last frame's date, which during a busy launch can be early in the
            // draw-in, and the bar stayed cut off partway (the ring stayed empty).
            let shown = settled ? 1 : reveal(at: context.date)
            Canvas { canvas, size in
                let track = CGRect(x: 8, y: 28, width: size.width - 16, height: 18)
                DayDrawing.hours(line, in: &canvas, track: track, y: track.maxY + 15, ink: ink)
                canvas.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * shown, height: size.height)))
                // A finished day is all behind you, with no tick for now.
                DayDrawing.bar(line, in: &canvas, track: track, now: finished ? line.end : now, marker: !finished,
                               done: done, ink: ink, scrub: scrub)
            }
        }
        .frame(height: 72)
        .overlay(alignment: .topTrailing) {
            if finished {
                Text("TODAY, DONE")
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(Theme.muted)
                    .accessibilityHidden(true)
            }
        }
        .overlay { if scrub == nil && !finished { nextUpLabel(line) } }
    }

    /// The ring: the day on a 24-hour dial, free time left in the middle.
    @ViewBuilder
    private func ring(_ line: DayWindow, finished: Bool) -> some View {
        let ink = DayInk.current
        let done = model.finishedNames
        let now = model.now
        let free = model.freeStretches(on: now).reduce(0.0) { $0 + $1.duration }
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || settled)) { context in
            let shown = settled ? 1 : reveal(at: context.date)  // see `bar`
            Canvas { canvas, size in
                DayDrawing.ring(line, in: &canvas, rect: CGRect(origin: .zero, size: size), now: finished ? line.end : now,
                                marker: !finished, done: done, ink: ink, reveal: shown, scrub: scrub)
            }
        }
        .frame(height: 188)
        .overlay {
            if finished {
                RingCentre(big: "Done", small: "TODAY")
            } else {
                RingCentre(big: DayForecast.duration(Int(free / 60)), small: "FREE LEFT", note: nextUp(line))
            }
        }
    }

    // MARK: Drawing

    private func drawLine(_ line: DayWindow,
                          in canvas: inout GraphicsContext, size: CGSize, phase: Double, now: Date, accent: Color,
                          done: Set<String> = [], scale: CGFloat = 1, mark: DayLine.Mark = .loops,
                          join: CGLineJoin = .round, reveal: Double = 1) {
        // The draw-in: only the part of the line left of `reveal` is drawn yet.
        let cutoff = size.width * reveal
        let points = DayLine.points(line.events, from: line.start, to: line.end, phase: phase,
                                    width: size.width, height: size.height, mark: mark)
            .filter { $0.x <= cutoff }
        guard !points.isEmpty else { return }
        let split = points.firstIndex { $0.time > now } ?? points.count
        let past = Array(points[..<split]) + (split < points.count ? [points[split]] : [])
        let ahead = Array(points[max(split - 1, 0)...])

        // Heavier than before, after feedback that the line was hard to see and the
        // coloured loop looked odd: the line is ink only, the event under way is just
        // thicker, and the accent is kept for one thing, the dot at now.
        canvas.stroke(path(ahead), with: .color(Theme.muted),
                      style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round, lineJoin: join, dash: [3, 4]))
        canvas.stroke(path(past), with: .color(Theme.text.opacity(0.9)),
                      style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: join))
        if let live = line.events.firstIndex(where: { $0.start <= now && now < $0.end }) {
            canvas.stroke(path(points.filter { $0.event == live && $0.time <= now }), with: .color(Theme.text),
                          style: StrokeStyle(lineWidth: 2.8 * scale, lineCap: .round, lineJoin: join))
        }
        // Your planned to-dos ("Focus · …" blocks) in the accent: what you picked. Once
        // the to-do is done, its block goes back to plain ink: it isn't a plan any more.
        for (index, event) in line.events.enumerated() where Self.isPlan(event.title, done: done) {
            canvas.stroke(path(points.filter { $0.event == index }), with: .color(accent),
                          style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: join))
        }
        if reveal >= 1, let bead = DayLine.bead(in: points, at: now) {
            // A ring of background around the dot lifts it off the line.
            canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 7, y: bead.y - 7, width: 14, height: 14)), with: .color(Theme.background))
            canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 5, y: bead.y - 5, width: 10, height: 10)), with: .color(accent))
        }
        if let scrub {
            let x = xPosition(of: scrub, line, width: size.width)
            var rule = Path()
            rule.move(to: CGPoint(x: x, y: size.height * 0.12))
            rule.addLine(to: CGPoint(x: x, y: size.height * DayLine.baseline + 6))
            canvas.stroke(rule, with: .color(Theme.muted.opacity(0.6)), lineWidth: 1)
        }
    }

    /// The day's loops gathered into the fan: Runa's mark, for a finished day.
    private func drawFan(in canvas: inout GraphicsContext, size: CGSize, phase: Double) {
        let loops = model.todayLoops(at: model.now).map { LoopField.Loop(minutes: $0.minutes, difficulty: $0.difficulty) }
        for (index, loop) in loops.enumerated() {
            let outline = LoopField.outline(of: loop, index: index, count: loops.count, phase: phase, height: aspect)
            var path = Path()
            path.addLines(outline.map { CGPoint(x: $0.x * size.width, y: $0.y * size.width) })
            canvas.stroke(path, with: .color(Theme.muted.opacity(LoopField.opacity(of: loop))),
                          style: StrokeStyle(lineWidth: 1 * Theme.lineScale, lineCap: .round, lineJoin: .round))
        }
    }

    private func path(_ points: [DayLine.Point]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.x, y: $0.y) })
        return path
    }

    private func xPosition(of time: Date, _ line: DayWindow, width: Double) -> Double {
        let inset = 8.0
        let fraction = time.timeIntervalSince(line.start) / max(line.end.timeIntervalSince(line.start), 60)
        return inset + fraction * (width - 2 * inset)
    }

    // MARK: Labels

    @ViewBuilder
    private func ends(_ line: DayWindow, finished: Bool) -> some View {
        let calendar = Calendar.current
        HStack {
            if finished {
                Text("TODAY, DONE")
            } else {
                Text(Formats.time(line.start, calendar: calendar))
                Spacer()
                Text(Formats.time(line.end, calendar: calendar))
            }
        }
        .font(Theme.mono(.caption2))
        .foregroundStyle(Theme.muted)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func scrubLabel(_ line: DayWindow) -> some View {
        if let scrub {
            Text(DayLine.describe(DayLine.stretch(at: scrub, in: line.events, from: line.start, to: line.end), calendar: .current))
                .font(Theme.mono(.caption))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, Space.s + 2)
                .padding(.vertical, Space.xs)
                .background(ControlShape().fill(Theme.background.opacity(0.9)))
                .overlay(ControlShape().strokeBorder(Theme.muted.opacity(0.4), lineWidth: 1))
                .transition(.opacity)
        }
    }

    /// "Lab in 40 min" over the line or bar, anchored at now: it reads rightward from
    /// there in the first half of the day, leftward in the second, and truncates rather
    /// than running off the edge with a long event name.
    private func nextUpLabel(_ line: DayWindow) -> some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let x = xPosition(of: model.now, line, width: w)
            let leftHalf = x < w / 2
            Text(nextUp(line))
                .font(Theme.mono(.caption2))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: max(leftHalf ? w - x : x, 60), alignment: leftHalf ? .leading : .trailing)
                .padding(leftHalf ? .leading : .trailing, leftHalf ? max(x - 4, 0) : max(w - x - 4, 0))
                .frame(maxWidth: .infinity, alignment: leftHalf ? .leading : .trailing)
                .transition(.opacity)
        }
        .accessibilityHidden(true)
    }

    /// The one sentence: what's next, said briefly. "Lab in 40 min" when
    /// something starts within two hours, "Lab until 3 PM" during it, otherwise
    /// "Free until 3 PM" or "Free for the rest of the day".
    private func nextUp(_ line: DayWindow) -> String {
        let calendar = Calendar.current
        let now = model.now
        func name(_ event: DayLine.Event) -> String {
            event.title.hasPrefix("Focus · ") ? Todo.shownName(String(event.title.dropFirst("Focus · ".count))) : event.title
        }
        // A block for a to-do you've already finished is free time now, not "Essay in 40 min".
        let done = model.finishedNames
        let events = line.events.filter { !Self.isFinishedBlock($0.title, done: done) }
        if let current = events.first(where: { $0.start <= now && now < $0.end }) {
            return "\(name(current)) until \(Formats.time(current.end, calendar: calendar))"
        }
        if let next = events.first(where: { $0.start > now }) {
            let minutes = Int(next.start.timeIntervalSince(now) / 60)
            if minutes < 120 {
                // "in 40 min", "in 1h", "in 1h 20m" (it said "1h 0m").
                let wait = minutes < 60 ? "\(max(minutes, 1)) min" : minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
                return "\(name(next)) in \(wait)"
            }
            return "Free until \(Formats.time(next.start, calendar: calendar))"
        }
        return "Free for the rest of the day"
    }

    /// A focus block for a to-do that's still open: drawn in the accent.
    static func isPlan(_ title: String, done: Set<String>) -> Bool {
        title.hasPrefix("Focus · ") && !isFinishedBlock(title, done: done)
    }

    /// A focus block whose to-do you've ticked off.
    static func isFinishedBlock(_ title: String, done: Set<String>) -> Bool {
        title.hasPrefix("Focus · ") && done.contains(String(title.dropFirst("Focus · ".count)))
    }

    // MARK: Reading it with a finger

    /// Touch and hold, then slide. Holding first leaves an ordinary swipe to the scroll
    /// view, so the header never gets in the way of scrolling.
    private func scrubbing(_ line: DayWindow, graphic: DayGraphic) -> some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                let location = drag?.location ?? CGPoint(x: size.width / 2, y: 0)
                let time: Date
                if graphic == .ring {
                    // Straight up from the middle until the finger moves.
                    let ring = DayDrawing.Ring(in: CGRect(origin: .zero, size: size), day: line.start)
                    time = drag == nil ? model.now : ring.time(at: location, from: line.start, to: line.end)
                } else {
                    time = DayLine.time(atX: location.x, from: line.start, to: line.end, width: size.width)
                }
                let stretch = DayLine.stretch(at: time, in: line.events, from: line.start, to: line.end)
                if stretch != lastStretch {
                    Haptic.choice.play()
                    lastStretch = stretch
                }
                withAnimation(.easeOut(duration: 0.15)) { scrub = time }
            }
            .onEnded { _ in
                withAnimation(.easeOut(duration: 0.25)) { scrub = nil }
                lastStretch = nil
            }
    }
}
