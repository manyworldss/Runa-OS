import SwiftUI

/// Today at the top of the screen, in a card, in the form you picked (`DayGraphic`):
///
/// - **Arc** (default): the waking day over an arc, open time left inside.
/// - **Bar**: the same, laid flat.
/// - **Ring**: the same around a 24-hour dial.
/// - **Line**: Runa's original breathing handwriting loops.
///
/// Touch and hold, then slide, to read any stretch of the day: the thumb follows your
/// finger.
struct LoopFieldView: View {
    let model: RunaModel
    /// False on iPhone Today where `TodayHeader` already names the day (avoids repeating
    /// "Tomorrow" three times above the fold). True on Mac where there is no header above.
    var showsDayLabel = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrub: Date?
    @State private var lastStretch: DayLine.Stretch?
    /// The drawn size, for turning a finger's position into a time.
    @State private var size = CGSize(width: 320, height: 152)
    /// Set once the draw-in has played, so Arc/Bar/Ring stop redrawing every frame.
    @State private var settled = false
    /// Set the first time you hold and slide; the "Hold and slide to read" hint then
    /// goes, and the thumb alone says it can move.
    @AppStorage("dayScrubLearned") private var scrubLearned = false
    /// When the graphic first appeared since Runa opened, for the one-time draw-in.
    private static let firstShown = Date()

    /// How long the initial draw-in takes.
    private static let drawIn: TimeInterval = 0.85

    /// The Arc's drawing, without the hours under it.
    private static let arcHeight: CGFloat = 152

    /// Height as a fraction of width (for the breathing Line).
    private let aspect = 0.34

    /// Debug-only clock override (`-RunaDemoHour 15.5`) for verifying coaxial indicator
    /// alignment at both centered crown and tilted edge slots in simulator screenshots.
    private var displayNow: Date {
        #if DEBUG && os(iOS) && targetEnvironment(simulator)
        let hour = UserDefaults.standard.double(forKey: "RunaDemoHour")
        if hour > 0 {
            let midnight = Calendar.current.startOfDay(for: model.now)
            return midnight.addingTimeInterval(hour * 3600)
        }
        #endif
        return model.now
    }

    var body: some View {
        let tomorrowCard = model.currentCard?.kind == .tomorrow ? model.currentCard : nil
        let isTomorrow = tomorrowCard != nil
        let line = tomorrowCard.map { model.line(for: $0.forecast.day) } ?? model.todayLine()
        let currentNow: Date? = isTomorrow ? nil : displayNow
        let finished = !isTomorrow && (currentNow ?? model.now) >= line.end
        // Read here, not in a Canvas, so picking another form or look redraws immediately.
        let graphic = Theme.graphic
        Group {
            switch graphic {
            case .arc: horizonArc(line, now: currentNow, finished: finished, isTomorrow: isTomorrow)
            case .bar: bar(line, now: currentNow, finished: finished, isTomorrow: isTomorrow)
            case .ring: ring(line, now: currentNow, finished: finished, isTomorrow: isTomorrow)
            case .line: loops(line, now: currentNow, finished: finished, isTomorrow: isTomorrow)
            }
        }
        .background {
            GeometryReader { geometry in
                Color.clear
                    .onAppear { size = geometry.size }
                    .onChange(of: geometry.size) { _, new in size = new }
            }
        }
        .contentShape(Rectangle())
        .gesture(scrubbing(line, graphic: graphic, fallbackNow: currentNow ?? line.start), including: finished ? .none : .all)
        .cardFrame()
        .animation(.easeInOut(duration: 0.4), value: finished)
        .animation(.easeInOut(duration: 0.28), value: graphic)
        .task {
            let left = Self.drawIn - Date().timeIntervalSince(Self.firstShown)
            if left > 0 { try? await Task.sleep(for: .seconds(left + 0.05)) }
            settled = true
        }
        .accessibilityElement()
        .accessibilityLabel(isTomorrow
                            ? DayLine.summary(line.events, now: line.start, from: line.start, to: line.end, calendar: .current)
                            : (finished ? "Today is done." : DayLine.summary(line.events, now: model.now, from: line.start, to: line.end, calendar: .current)))
    }

    /// How much of the day is drawn yet: 0 to 1 over the draw-in, eased out.
    private func reveal(at date: Date) -> Double {
        if reduceMotion { return 1 }
        let elapsed = min(1, max(0, date.timeIntervalSince(Self.firstShown) / Self.drawIn))
        return 1 - pow(1 - elapsed, 3)
    }

    // MARK: The four forms

    /// The Arc, the open time left and what's next inside it, and the day's ends under it.
    @ViewBuilder
    private func horizonArc(_ line: DayWindow, now: Date?, finished: Bool, isTomorrow: Bool) -> some View {
        let ink = DayInk.current
        let done = model.finishedNames
        let arcNow = finished ? line.end : now
        let arcData = DayArc.make(events: line.events, from: line.start, to: line.end,
                                  now: arcNow, finishedNames: done, closed: line.closed, calendar: .current)
        let scrubText = scrub.map {
            DayLine.describe(DayLine.stretch(at: $0, in: line.events, from: line.start, to: line.end), calendar: .current)
        }

        VStack(spacing: Space.xs) {
            if isTomorrow && showsDayLabel {
                HStack {
                    Theme.label("Tomorrow")
                    Spacer()
                }
            }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || settled)) { context in
                let shown = settled ? 1 : reveal(at: context.date)
                Canvas { canvas, size in
                    DayDrawing.arc(arcData, in: &canvas, rect: CGRect(origin: .zero, size: size),
                                   ink: ink, compact: false, reveal: shown, scrub: scrub)
                }
            }
            .frame(height: Self.arcHeight)
            .overlay(alignment: .bottom) {
                ArcCentre(
                    big: arcData.primaryFigure,
                    small: scrubText == nil ? (isTomorrow ? "Open" : arcData.primaryLabel) : "Inspecting",
                    note: scrubText ?? (isTomorrow ? nil : arcData.statusLine)
                )
                .padding(.bottom, Space.xs)
            }

            // Outer edge labels wrapped in `.fixedSize()` inside `ViewThatFits` so they never truncate.
            arcEdgeLabels(line)
        }
    }

    private func arcEdgeLabels(_ line: DayWindow) -> some View {
        let calendar = Calendar.current
        let startLabel = Formats.time(line.start, calendar: calendar)
        let endLabel = Formats.time(line.end, calendar: calendar)
        return ViewThatFits(in: .horizontal) {
            HStack {
                Text(startLabel).fixedSize()
                Spacer(minLength: Space.s)
                if !scrubLearned {
                    Text("Hold and slide to read")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.muted.opacity(0.6))
                        .fixedSize()
                    Spacer(minLength: Space.s)
                }
                Text(endLabel).fixedSize()
            }
            HStack {
                Text(startLabel).fixedSize()
                Spacer(minLength: Space.xs)
                Text(endLabel).fixedSize()
            }
        }
        .font(Theme.mono(.caption2, .medium))
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, Space.xs)
        .accessibilityHidden(true)
    }

    /// The Bar, with what's next above it and the hours under it.
    @ViewBuilder
    private func bar(_ line: DayWindow, now: Date?, finished: Bool, isTomorrow: Bool) -> some View {
        let ink = DayInk.current
        let done = model.finishedNames
        let barNow = finished ? line.end : now
        let arcData = DayArc.make(events: line.events, from: line.start, to: line.end,
                                  now: barNow, finishedNames: done, closed: line.closed, calendar: .current)
        let scrubText = scrub.map {
            DayLine.describe(DayLine.stretch(at: $0, in: line.events, from: line.start, to: line.end), calendar: .current)
        }

        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                if let scrubText {
                    Text(scrubText)
                        .font(Theme.mono(.caption, .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                } else {
                    Text(isTomorrow && showsDayLabel ? "Tomorrow" : (isTomorrow ? "Full day" : arcData.statusLine))
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: Space.s)
                Text(finished ? "Done" : "\(arcData.primaryFigure) open")
                    .font(Theme.mono(.caption2, .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize()
            }

            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || settled)) { context in
                let shown = settled ? 1 : reveal(at: context.date)
                Canvas { canvas, size in
                    let track = DayDrawing.barTrack(width: size.width, y: 16)
                    DayDrawing.hours(line, in: &canvas, track: track, y: track.maxY + 16, ink: ink)
                    canvas.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * shown, height: size.height)))
                    DayDrawing.bar(line, in: &canvas, track: track, now: barNow, marker: barNow != nil && !finished,
                                   done: done, ink: ink, scrub: scrub, open: true)
                }
            }
            .frame(height: 54)
        }
    }

    /// The Ring, with the open time left in the middle.
    @ViewBuilder
    private func ring(_ line: DayWindow, now: Date?, finished: Bool, isTomorrow: Bool) -> some View {
        let ink = DayInk.current
        let done = model.finishedNames
        let ringNow = finished ? line.end : now
        let arcData = DayArc.make(events: line.events, from: line.start, to: line.end,
                                  now: ringNow, finishedNames: done, closed: line.closed, calendar: .current)
        let scrubText = scrub.map {
            DayLine.describe(DayLine.stretch(at: $0, in: line.events, from: line.start, to: line.end), calendar: .current)
        }

        VStack(spacing: Space.xs) {
            if isTomorrow && showsDayLabel {
                HStack {
                    Theme.label("Tomorrow")
                    Spacer()
                }
            }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || settled)) { context in
                let shown = settled ? 1 : reveal(at: context.date)
                Canvas { canvas, size in
                    DayDrawing.ring(line, in: &canvas, rect: CGRect(origin: .zero, size: size), now: ringNow,
                                    marker: ringNow != nil && !finished, done: done, ink: ink, reveal: shown, scrub: scrub)
                }
            }
            .frame(height: 212)
            .overlay {
                RingCentre(big: arcData.primaryFigure, small: scrubText == nil ? (isTomorrow ? "Open" : arcData.primaryLabel) : "Inspect", note: scrubText ?? (isTomorrow ? nil : arcData.statusLine))
            }
        }
    }

    /// Runa's signature breathing loops, gathering into the fan once the day ends.
    @ViewBuilder
    private func loops(_ line: DayWindow, now: Date?, finished: Bool, isTomorrow: Bool) -> some View {
        let accent = Theme.accent
        let done = model.finishedNames
        let scale = Theme.lineScale
        let look = Theme.look
        let loopNow = finished ? line.end : now
        let arcData = DayArc.make(events: line.events, from: line.start, to: line.end,
                                  now: loopNow, finishedNames: done, closed: line.closed, calendar: .current)
        let scrubText = scrub.map {
            DayLine.describe(DayLine.stretch(at: $0, in: line.events, from: line.start, to: line.end), calendar: .current)
        }

        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(scrubText ?? (isTomorrow && showsDayLabel ? "Tomorrow" : (isTomorrow ? "Full day" : arcData.statusLine)))
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer(minLength: Space.s)
                Text(finished ? "Done" : "\(arcData.primaryFigure) open")
                    .font(Theme.mono(.caption2, .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize()
            }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
                let phase = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate * 2 * .pi / LoopField.breathPeriod
                let shown = reveal(at: context.date)
                Canvas { canvas, size in
                    if finished {
                        drawFan(in: &canvas, size: size, phase: phase)
                    } else {
                        drawLine(line, in: &canvas, size: size, phase: phase, now: loopNow ?? line.start, accent: accent, done: done, scale: scale,
                                 mark: look.mark, join: look.lineJoin, reveal: shown)
                    }
                }
            }
            .aspectRatio(1 / aspect, contentMode: .fit)
            .overlay(alignment: .bottom) { ends(line, finished: finished) }
        }
    }

    // MARK: Drawing (Line & Fan)

    private func drawLine(_ line: DayWindow,
                          in canvas: inout GraphicsContext, size: CGSize, phase: Double, now: Date, accent: Color,
                          done: Set<String> = [], scale: CGFloat = 1, mark: DayLine.Mark = .loops,
                          join: CGLineJoin = .round, reveal: Double = 1) {
        let cutoff = size.width * reveal
        let points = DayLine.points(line.events, from: line.start, to: line.end, phase: phase,
                                    width: size.width, height: size.height, mark: mark)
            .filter { $0.x <= cutoff }
        guard !points.isEmpty else { return }
        let split = points.firstIndex { $0.time > now } ?? points.count
        let past = Array(points[..<split]) + (split < points.count ? [points[split]] : [])
        let ahead = Array(points[max(split - 1, 0)...])

        canvas.stroke(path(ahead), with: .color(Theme.muted),
                      style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round, lineJoin: join, dash: [3, 4]))
        canvas.stroke(path(past), with: .color(Theme.text.opacity(0.9)),
                      style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: join))
        if let live = line.events.firstIndex(where: { $0.start <= now && now < $0.end }) {
            canvas.stroke(path(points.filter { $0.event == live && $0.time <= now }), with: .color(Theme.text),
                          style: StrokeStyle(lineWidth: 2.8 * scale, lineCap: .round, lineJoin: join))
        }
        for (index, event) in line.events.enumerated() where Self.isPlan(event.title, done: done) {
            canvas.stroke(path(points.filter { $0.event == index }), with: .color(accent),
                          style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: join))
        }
        if reveal >= 1, let bead = DayLine.bead(in: points, at: now) {
            canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 7, y: bead.y - 7, width: 14, height: 14)), with: .color(Theme.cardBackground))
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

    @ViewBuilder
    private func ends(_ line: DayWindow, finished: Bool) -> some View {
        let calendar = Calendar.current
        ViewThatFits(in: .horizontal) {
            HStack {
                if finished {
                    Text("Today, done").fixedSize()
                } else {
                    Text(Formats.time(line.start, calendar: calendar)).fixedSize()
                    Spacer(minLength: Space.s)
                    Text(Formats.time(line.end, calendar: calendar)).fixedSize()
                }
            }
            HStack {
                if finished {
                    Text("Done").fixedSize()
                } else {
                    Text(Formats.time(line.start, calendar: calendar)).fixedSize()
                    Spacer(minLength: Space.xs)
                    Text(Formats.time(line.end, calendar: calendar)).fixedSize()
                }
            }
        }
        .font(Theme.mono(.caption2))
        .foregroundStyle(Theme.muted)
        .accessibilityHidden(true)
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

    private func scrubbing(_ line: DayWindow, graphic: DayGraphic, fallbackNow: Date) -> some Gesture {
        LongPressGesture(minimumDuration: 0.18)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                let location = drag?.location ?? CGPoint(x: size.width / 2, y: size.height / 2)
                let time: Date
                switch graphic {
                case .arc:
                    // The arc's own drawing, not the whole card: its size sets the arc's radius.
                    let rect = CGRect(x: 0, y: 0, width: size.width, height: Self.arcHeight)
                    let geom = DayDrawing.HorizonArc(in: rect, compact: false)
                    time = drag == nil ? fallbackNow : geom.time(at: location, from: line.start, to: line.end)
                case .ring:
                    let ring = DayDrawing.Ring(in: CGRect(origin: .zero, size: size), day: line.start)
                    time = drag == nil ? fallbackNow : ring.time(at: location, from: line.start, to: line.end)
                case .bar:
                    // Inset to match `DayDrawing.barTrack`.
                    time = DayLine.time(atX: location.x, from: line.start, to: line.end, width: size.width, inset: 10)
                case .line:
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
                scrubLearned = true
            }
    }
}
