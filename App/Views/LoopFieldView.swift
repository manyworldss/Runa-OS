import SwiftUI

/// Runa's signature at the top of the screen: today as one line, drawn like handwriting.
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
/// The only thing that moves by itself is the breathing, and with Reduce Motion on,
/// nothing does: movement in the corner of your eye pulls attention, which is what Runa
/// exists to reduce (Weiser & Brown, 1996).
struct LoopFieldView: View {
    let model: RunaModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrub: Date?
    @State private var lastStretch: DayLine.Stretch?
    /// The drawn width, for turning a finger's position into a time.
    @State private var width: Double = 360

    /// Height as a fraction of width.
    private let aspect = 0.34

    var body: some View {
        let line = model.todayLine()
        let finished = model.now >= line.end
        let accent = Theme.accent
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let phase = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate * 2 * .pi / LoopField.breathPeriod
            Canvas { canvas, size in
                if finished {
                    drawFan(in: &canvas, size: size, phase: phase)
                } else {
                    drawLine(line, in: &canvas, size: size, phase: phase, now: context.date, accent: accent)
                }
            }
        }
        .aspectRatio(1 / aspect, contentMode: .fit)
        .overlay(alignment: .bottom) { ends(line, finished: finished) }
        .overlay(alignment: .topLeading) { scrubLabel(line) }
        .background {
            GeometryReader { geometry in
                Color.clear
                    .onAppear { width = geometry.size.width }
                    .onChange(of: geometry.size.width) { _, new in width = new }
            }
        }
        .contentShape(Rectangle())
        .gesture(scrubbing(line), including: finished ? .none : .all)
        .animation(.easeInOut(duration: 0.6), value: finished)
        .accessibilityElement()
        .accessibilityLabel(finished ? "Today is done." : DayLine.summary(line.events, now: model.now, from: line.start, to: line.end, calendar: .current))
    }

    // MARK: Drawing

    private func drawLine(_ line: (events: [DayLine.Event], start: Date, end: Date),
                          in canvas: inout GraphicsContext, size: CGSize, phase: Double, now: Date, accent: Color) {
        let points = DayLine.points(line.events, from: line.start, to: line.end, phase: phase,
                                    width: size.width, height: size.height)
        guard !points.isEmpty else { return }
        let split = points.firstIndex { $0.time > now } ?? points.count
        let past = Array(points[..<split]) + (split < points.count ? [points[split]] : [])
        let ahead = Array(points[max(split - 1, 0)...])

        // Heavier than before, after feedback that the line was hard to see and the
        // coloured loop looked odd: the line is ink only, the event under way is just
        // thicker, and the accent is kept for one thing, the dot at now.
        canvas.stroke(path(ahead), with: .color(Theme.muted),
                      style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round, dash: [3, 4]))
        canvas.stroke(path(past), with: .color(Theme.text.opacity(0.9)),
                      style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        if let live = line.events.firstIndex(where: { $0.start <= now && now < $0.end }) {
            canvas.stroke(path(points.filter { $0.event == live && $0.time <= now }), with: .color(Theme.text),
                          style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
        }
        if let bead = DayLine.bead(in: points, at: now) {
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
                          style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
        }
    }

    private func path(_ points: [DayLine.Point]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.x, y: $0.y) })
        return path
    }

    private func xPosition(of time: Date, _ line: (events: [DayLine.Event], start: Date, end: Date), width: Double) -> Double {
        let inset = 8.0
        let fraction = time.timeIntervalSince(line.start) / max(line.end.timeIntervalSince(line.start), 60)
        return inset + fraction * (width - 2 * inset)
    }

    // MARK: Labels

    @ViewBuilder
    private func ends(_ line: (events: [DayLine.Event], start: Date, end: Date), finished: Bool) -> some View {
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
        .foregroundStyle(Theme.muted.opacity(0.8))
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func scrubLabel(_ line: (events: [DayLine.Event], start: Date, end: Date)) -> some View {
        if let scrub {
            Text(DayLine.describe(DayLine.stretch(at: scrub, in: line.events, from: line.start, to: line.end), calendar: .current))
                .font(Theme.mono(.caption))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, Space.s + 2)
                .padding(.vertical, Space.xs)
                .background(Capsule().fill(Theme.background.opacity(0.9)))
                .overlay(Capsule().strokeBorder(Theme.muted.opacity(0.4), lineWidth: 1))
                .transition(.opacity)
        }
    }

    // MARK: Reading it with a finger

    /// Touch and hold, then slide. Holding first leaves an ordinary swipe to the scroll
    /// view, so the header never gets in the way of scrolling.
    private func scrubbing(_ line: (events: [DayLine.Event], start: Date, end: Date)) -> some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                let x = drag?.location.x ?? width / 2
                let time = DayLine.time(atX: x, from: line.start, to: line.end, width: width)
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
