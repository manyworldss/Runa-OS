import SwiftUI

/// The Week screen: your next seven days as seven lines, one under another, on one
/// shared clock, so a packed Thursday and an open Saturday read at a glance. It
/// replaces Insights, which reported numbers about the week; this one lets you act on
/// it: pick a to-do, and each day offers its free stretches to put it in.
///
/// Why lines, not a score: what helps is seeing the state of the week and where it's
/// heading, not a summary of it (situation awareness, Endsley, 1995). Aligned rows on
/// one time axis make days comparable by position, the easiest thing for the eye to
/// judge (Cleveland & McGill, 1984).
///
/// Looking back (did planned to-dos get done, what makes your days heavy) is a short
/// reflection on Sundays, and folded away the rest of the week.
struct WeekView: View {
    let model: RunaModel
    var embedded = false
    #if os(iOS)
    var initialMode: WeekPlanner.Mode = .time
    #endif
    var openSettings: (() -> Void)? = nil
    @State private var crunch: Insights.Crunch?
    @State private var followThrough = FollowThrough()
    @State private var scorecard: [String] = []
    @State private var peek: PeekDay?
    /// The day whose hours are open (iPhone): Week leads with the seven lines and the
    /// hour grid sits inside a day (owner's call, Dec 18: "forecast first").
    @State private var hours: PeekDay?
    /// The to-do you picked, to place in one of the days.
    @State private var picked: UUID?
    @State private var placed: (todo: String, eventID: String, start: Date)?
    @State private var lookingBack = false
    /// The Runway draft being looked at, and what was just added from one.
    @State private var runway: Runway.Draft?
    @State private var runwayTaken: RunwayTaken?
    @State private var runwaySuggested = 0
    #if os(iOS)
    @State private var plannerMode: WeekPlanner.Mode = .time
    #endif

    var body: some View {
        let calendar = Calendar.current
        let sunday = calendar.component(.weekday, from: model.now) == 1
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                #if os(iOS)
                if embedded, let week = model.week {
                    // The week as a sentence is the title, as on Today (Dec 18 pass).
                    WeekHeader(model: model, week: week, openSettings: openSettings ?? {})
                } else if embedded {
                    ScreenHeader(
                        eyebrow: "Next 7 days",
                        title: "Week",
                        openSettings: openSettings ?? {}
                    )
                } else {
                    Text("Week")
                        .font(Theme.screenTitle)
                        .tracking(-0.7)
                        .padding(.bottom, Space.xs)
                }
                #endif

                if let week = model.week {
                    // The top, tightened (owner, Dec 18: "not a fan of the week page… the
                    // top"): the week's hours and the Runway offer share one card; how tuned
                    // Runa is moved to Looking back; the to-do chips sit under the mode
                    // switch in one scrolling row instead of a wall above it.
                    let runwayBusy = runway != nil || runwayTaken != nil
                    #if os(iOS)
                    let sentenceAbove = embedded
                    #else
                    let sentenceAbove = false
                    #endif
                    if sentenceAbove {
                        // The hours are in the title's figures; the Runway offer is its
                        // own one-line card.
                        if !runwayBusy {
                            RunwayCard(model: model, draft: $runway, taken: $runwayTaken, suggested: $runwaySuggested,
                                       inline: true, framed: true)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: Space.m) {
                            WeekPill(week: week, moreDetail: model.settings.moreDetail)
                            if !runwayBusy {
                                RunwayCard(model: model, draft: $runway, taken: $runwayTaken, suggested: $runwaySuggested, inline: true)
                            }
                        }
                        .cardFrame()
                    }
                    BlockedNote(model: model)
                    if runwayBusy {
                        RunwayCard(model: model, draft: $runway, taken: $runwayTaken, suggested: $runwaySuggested)
                    }
                    // One way to place things at a time: while a runway draft is open, the
                    // one-at-a-time picker waits.
                    #if os(iOS)
                    PlannerModePicker(mode: $plannerMode, hint: nil)
                    if let placed { placedNote(placed, calendar: calendar) }
                    // Atomic mode swap: keeps ToPlace + WeekLines together and prevents
                    // outgoing views or DayGrid snapshots from overlapping To-dos mid-switch.
                    Group {
                        if plannerMode == .time {
                            VStack(alignment: .leading, spacing: Space.m) {
                                if runway == nil {
                                    ToPlace(model: model, picked: $picked, plan: commit)
                                }
                                WeekLines(model: model, week: week, todo: pickedTodo, open: { hours = PeekDay(day: $0) }, place: place,
                                          draft: runway?.legs ?? [])
                            }
                            .id(WeekPlanner.Mode.time)
                        } else {
                            WeekPlanner(model: model, week: week, mode: $plannerMode, todo: pickedTodo, open: { peek = PeekDay(day: $0) }, commit: commit,
                                        draft: runway?.legs ?? [], showsPicker: false)
                                .id(WeekPlanner.Mode.task)
                        }
                    }
                    .transaction { $0.animation = nil }
                    #else
                    if runway == nil {
                        ToPlace(model: model, picked: $picked, plan: commit)
                    }
                    if let placed { placedNote(placed, calendar: calendar) }
                    WeekLines(model: model, week: week, todo: pickedTodo, open: { peek = PeekDay(day: $0) }, place: place,
                              draft: runway?.legs ?? [])
                    #endif
                    if sunday { LookingBack(model: model, followThrough: followThrough, scorecard: scorecard) }
                    if let crunch { CrunchCard(model: model, crunch: crunch) }
                    WorthKnowing(model: model, insights: model.insights)
                    if !sunday {
                        LookingBackButton(open: lookingBack) {
                            Haptic.choice.play()
                            withAnimation(.snappy) { lookingBack.toggle() }
                        }
                        if lookingBack { LookingBack(model: model, followThrough: followThrough, scorecard: scorecard) }
                    }
                } else {
                    Text("Connect your calendar in Settings and Runa will lay out your week.")
                        .foregroundStyle(Theme.muted)
                        .cardFrame()
                }
                ModelRecord(model: model)
                    .padding(.top, Space.s)
            }
            #if os(macOS)
            // Inside the Mac panel, which already has its margins and the Today / Week switch.
            .padding(.vertical, Space.xs)
            #else
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.top, embedded ? Space.s : Space.l)
            .padding(.bottom, embedded ? 118 : Space.l)
            #endif
        }
        .runaSurface()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
        #if os(iOS)
        .sheet(item: $hours) { open in
            if let week = model.week {
                DayDetail(model: model, week: week, day: open.day, todo: pickedTodo, commit: commit, draft: runway?.legs ?? [])
            }
        }
        #endif
        // Further ahead and further back: worked out when you open Week and when your
        // to-dos or plans change, not on every tick.
        .onAppear {
            #if os(iOS)
            plannerMode = initialMode
            #endif
            lookAround()
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            if DebugTour.open == "peek", let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: model.now)) {
                peek = PeekDay(day: tomorrow)
            }
            if DebugTour.open == "day", let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: model.now)) {
                try? await Task.sleep(for: .seconds(1))
                hours = PeekDay(day: tomorrow)
            }
            if let name = DebugTour.argument("pick") { picked = model.todos.first { $0.name == name }?.id }
            if UserDefaults.standard.string(forKey: "RunaPlanner") == "task" { plannerMode = .task }
            if DebugTour.open == "runway" {
                try? await Task.sleep(for: .seconds(1))
                runway = model.runwayDraft()
            }
        }
        #endif
        .onChange(of: model.todos) { _, _ in lookAround() }
        .onChange(of: model.plannedTodos) { _, _ in lookAround() }
        .onChange(of: runwayTaken) { _, _ in scorecard = model.scorecardLines() }
    }

    private var pickedTodo: Todo? {
        model.todos.first { $0.id == picked && !$0.done && model.plannedTodos[$0.name] == nil }
    }

    private func lookAround() {
        crunch = model.crunch()
        followThrough = model.followThrough()
        scorecard = model.scorecardLines()
    }

    /// Puts the picked to-do at the start of a free stretch, then lets go of it.
    private func place(_ stretch: DateInterval) {
        guard let todo = pickedTodo else { return }
        commit(todo, model.block(for: todo, in: stretch))
    }

    /// Adds the block to the calendar, with Undo for a few seconds.
    private func commit(_ todo: Todo, _ block: DateInterval) {
        guard let eventID = model.place(todo, at: block) else { return }
        Haptic.success.play()
        withAnimation(.snappy) {
            placed = (todo.name, eventID, block.start)
            picked = nil
        }
        let mine = eventID
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            if placed?.eventID == mine { withAnimation(.snappy) { placed = nil } }
        }
    }

    private func placedNote(_ placed: (todo: String, eventID: String, start: Date), calendar: Calendar) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Put “\(placed.todo)” at \(TodoLoad.dayText(placed.start, now: model.now, calendar: calendar)) \(Formats.time(placed.start, calendar: calendar)).")
                .font(Theme.sans(.subheadline))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.s)
            Button("Undo") {
                Haptic.soft.play()
                model.unplace(eventID: placed.eventID)
                withAnimation(.snappy) { self.placed = nil }
            }
            .buttonStyle(.plain)
            .font(Theme.sans(.subheadline, .semibold))
            .foregroundStyle(Theme.accentText)
        }
        .cardFrame()
    }
}

/// Open to-dos without a time yet, least slack first, as chips. Pick one and each
/// day below shows where it could go, with Runa's suggestion first.
private struct ToPlace: View {
    let model: RunaModel
    @Binding var picked: UUID?
    let plan: (Todo, DateInterval) -> Void
    @State private var expanded = false
    private static let limit = 4

    var body: some View {
        let open = model.todos
            .filter { !$0.done && model.plannedTodos[$0.name] == nil }
            .sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }
        let visible = expanded ? open : Array(open.prefix(Self.limit))
        let hidden = max(0, open.count - visible.count)
        if !open.isEmpty {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text(picked == nil ? "Give a to-do a time: pick one, then a free time below." : "Now pick a free time below, or tap a day for every hour.")
                        .font(Theme.sans(.caption, .medium))
                        .foregroundStyle(picked == nil ? Theme.muted : Theme.accentText)
                    Spacer(minLength: 0)
                    if hidden > 0 || (expanded && open.count > Self.limit) {
                        Button(expanded ? "Fewer" : "All \(open.count)") {
                            Haptic.choice.play()
                            withAnimation(.snappy(duration: 0.22)) { expanded.toggle() }
                        }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.caption, .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize()
                    }
                }
                WrapRow(spacing: Space.xs + 2, lineSpacing: Space.xs + 2) {
                    // Tightest first, without saying "tight" (owner's call, Dec 18).
                    ForEach(visible) { todo in
                        Chip(title: todo.name, selected: picked == todo.id) {
                            withAnimation(.snappy) { picked = picked == todo.id ? nil : todo.id }
                        }
                        .accessibilityLabel(todo.name)
                        .accessibilityHint(picked == todo.id ? "Picked. Choose a time below, or tap again to let go." : "Pick it, then choose a time below.")
                    }
                }
                if let todo = open.first(where: { $0.id == picked }), let slot = model.slots(for: todo, avoiding: []).first {
                    Suggestion(todo: todo, slot: slot, model: model) { plan(todo, slot) }
                }
            }
        }
    }
}

/// "Runa suggests Thu 2:00 PM · Plan it": the rules' pick for the to-do (hard work in
/// the roomiest stretch, before it's due), one tap to take it.
private struct Suggestion: View {
    let todo: Todo
    let slot: DateInterval
    let model: RunaModel
    let plan: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let when = TodoLoad.dayText(slot.start, now: model.now, calendar: calendar).capitalizedFirst
            + " " + Formats.time(slot.start, calendar: calendar)
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Runa suggests \(when)")
                    .font(Theme.sans(.subheadline, .medium))
                Text(todo.summary(now: model.now, calendar: calendar))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: Space.s)
            PillButton(title: "Plan it", action: plan)
        }
        .padding(.top, Space.xs)
    }
}

/// The seven days as lines on one clock. Tap a day to open it; with a to-do picked,
/// each day's free stretches become buttons that put it there.
private struct WeekLines: View {
    let model: RunaModel
    let week: Insights.Week
    let todo: Todo?
    let open: (Date) -> Void
    let place: (DateInterval) -> Void
    /// A Runway draft being looked at: drawn dashed on each day's line.
    var draft: [Runway.Leg] = []

    var body: some View {
        let calendar = Calendar.current
        let lines = week.days.map { model.line(for: $0.day) }
        // One clock for every row: the earliest start and latest end of the week.
        let startOffset = zip(week.days, lines).map { $1.start.timeIntervalSince(calendar.startOfDay(for: $0.day)) }.min() ?? 8 * 3600
        let endOffset = zip(week.days, lines).map { $1.end.timeIntervalSince(calendar.startOfDay(for: $0.day)) }.max() ?? 22 * 3600
        let heaviest = week.days.map(\.requiredMinutes).max() ?? 0
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Day by day", trailing: clock(startOffset) + " – " + clock(endOffset))
            ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                let midnight = calendar.startOfDay(for: day.day)
                DayRow(
                    model: model,
                    day: day,
                    line: lines[index],
                    from: midnight.addingTimeInterval(startOffset),
                    to: midnight.addingTimeInterval(endOffset),
                    isToday: index == 0,
                    isHeaviest: day.requiredMinutes == heaviest && heaviest > 0,
                    due: week.todos.filter { $0.due.map { calendar.isDate($0, inSameDayAs: day.day) } ?? false },
                    todo: todo,
                    open: { open(day.day) },
                    place: place,
                    legs: draft.filter { calendar.isDate($0.slot.start, inSameDayAs: day.day) }
                )
                .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
            }
        }
    }

    private func clock(_ offset: TimeInterval) -> String {
        let calendar = Calendar.current
        return Formats.time(calendar.startOfDay(for: model.now).addingTimeInterval(offset), calendar: calendar)
    }
}

private struct DayRow: View {
    let model: RunaModel
    let day: DayForecast
    let line: (events: [DayLine.Event], start: Date, end: Date)
    let from: Date
    let to: Date
    let isToday: Bool
    let isHeaviest: Bool
    let due: [Todo]
    let todo: Todo?
    let open: () -> Void
    let place: (DateInterval) -> Void
    var legs: [Runway.Leg] = []

    var body: some View {
        let calendar = Calendar.current
        // Stretches a picked to-do fits in: at least 30 minutes, before it's due. A to-do
        // whose date has passed fits anywhere: every day is after it, and saying so on
        // each row is a verdict, not help.
        let stretches = model.freeStretches(on: day.day)
        let fitting = todo.map { todo in
            stretches.filter { stretch in
                guard let due = todo.due, due >= calendar.startOfDay(for: model.now) else { return true }
                return stretch.start < calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: due)) ?? due
            }
        } ?? []
        VStack(alignment: .leading, spacing: Space.s) {
            Button(action: { Haptic.choice.play(); open() }) {
                HStack(alignment: .center, spacing: Space.m) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(day.day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                            .font(Theme.mono(.caption2, .medium))
                            .foregroundStyle(isToday ? Theme.text : .secondary)
                        Text(day.day.formatted(.dateTime.day()))
                            .font(Theme.mono(.title3, isToday ? .medium : .light))
                    }
                    .frame(width: 36, alignment: .leading)
                    WeekDayLine(line: line, from: from, to: to, now: isToday ? model.now : nil,
                                free: todo == nil ? [] : fitting, done: model.finishedNames,
                                drafted: legs.map(\.slot))
                        .frame(height: 38)
                    // How the day reads, for every day: the forecast is the point of Week.
                    VStack(alignment: .trailing, spacing: 0) {
                        let eveningDone = isToday && day.bookedMinutes == 0 && !line.events.isEmpty
                        Text(eveningDone ? "0h left" : Insights.hours(Double(day.bookedMinutes) / 60))
                            .font(Theme.mono(.caption))
                        Text(eveningDone && day.todoMinutes == 0 ? "done" : day.level.rawValue)
                            .font(Theme.mono(.caption2, day.level == .heavy && !eveningDone ? .medium : .regular))
                            .foregroundStyle(day.level == .heavy && !eveningDone ? Theme.accentText : .secondary)
                    }
                    .frame(width: 54, alignment: .trailing)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label(calendar: calendar))
            .accessibilityHint("Opens the day and its free time")

            // What's on, by name: the line alone shows a day's shape, and only Runa's
            // own blocks (in the accent) stood out, so the row read as Runa's things only.
            if !line.events.isEmpty {
                Text(summary(calendar: calendar))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.leading, 36 + Space.m)
            }
            if !legs.isEmpty {
                Text("Runway: " + legs.map { Formats.time($0.slot.start, calendar: calendar) + " " + Todo.shownName($0.todo.name) }.joined(separator: " · "))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(Theme.accentText)
                    .lineLimit(1)
                    .padding(.leading, 36 + Space.m)
            }
            if !due.isEmpty {
                Text("Due: " + due.map(\.name).joined(separator: ", "))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.leading, 36 + Space.m)
            }
            if todo != nil {
                if fitting.isEmpty {
                    Text(stretches.isEmpty ? "No free half hour." : "It's due before this day.")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 36 + Space.m)
                } else {
                    WrapRow {
                            ForEach(fitting.prefix(4), id: \.start) { stretch in
                                Chip(title: Formats.time(stretch.start, calendar: calendar) + " · " + Insights.hours(stretch.duration / 3600),
                                     selected: false) { place(stretch) }
                                    .accessibilityLabel("Put it at \(Formats.time(stretch.start, calendar: calendar)), \(Insights.hours(stretch.duration / 3600)) free")
                            }
                    }
                    .padding(.leading, 36 + Space.m)
                }
            }
        }
        .padding(.vertical, Space.m)
    }

    /// "9 AM Lecture · 1 PM Lab · +2": the day's first three events, Runa's focus blocks
    /// by their to-do's name.
    private func summary(calendar: Calendar) -> String {
        let events = line.events.sorted { $0.start < $1.start }
        let shown = events.prefix(3).map { event in
            let name = event.title.hasPrefix("Focus · ") ? Todo.shownName(String(event.title.dropFirst("Focus · ".count))) : event.title
            return Formats.time(event.start, calendar: calendar) + " " + name
        }
        return shown.joined(separator: " · ") + (events.count > 3 ? " · +\(events.count - 3)" : "")
    }

    private func label(calendar: Calendar) -> String {
        var parts = [day.day.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                     Insights.hours(Double(day.bookedMinutes) / 60) + " booked"]
        if !line.events.isEmpty { parts.append(summary(calendar: calendar)) }
        parts.append(day.level.rawValue)
        if !due.isEmpty { parts.append("due: " + due.map(\.name).joined(separator: ", ")) }
        return parts.joined(separator: ", ")
    }
}

/// One day, small, on the week's shared clock, in the form you picked: a compact bar
/// for Bar and Ring (a ring per row would be too small to read and couldn't line the
/// days up hour for hour), the line for Line. Planned to-dos in the accent, like the
/// home screen; with a to-do picked, the free stretches it fits show as marks under it.
private struct WeekDayLine: View {
    let line: DayWindow
    let from: Date
    let to: Date
    let now: Date?
    let free: [DateInterval]
    /// Finished to-dos: their blocks draw in plain ink, not the accent.
    var done: Set<String> = []
    /// Where a Runway draft would put to-dos: dashed, not on the calendar yet.
    var drafted: [DateInterval] = []

    var body: some View {
        let ink = DayInk.current
        let graphic = Theme.graphic
        let look = Theme.look
        Canvas { canvas, size in
            func x(_ time: Date) -> Double {
                let span = max(to.timeIntervalSince(from), 60)
                return 4 + time.timeIntervalSince(from) / span * max(size.width - 8, 1)
            }
            for stretch in free {
                let rect = CGRect(x: x(stretch.start), y: size.height - 4, width: max(x(stretch.end) - x(stretch.start), 3), height: 3)
                canvas.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(ink.accent))
            }
            for slot in drafted {
                let rect = CGRect(x: x(slot.start), y: size.height - 7, width: max(x(slot.end) - x(slot.start), 5), height: 6)
                canvas.stroke(Path(roundedRect: rect, cornerRadius: 2), with: .color(ink.accent),
                              style: StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
            }
            if graphic != .line {
                let track = CGRect(x: 4, y: (size.height - 12) / 2 - 2, width: max(size.width - 8, 1), height: 12)
                DayDrawing.bar((line.events, from, to), in: &canvas, track: track, now: now, marker: now != nil,
                               done: done, ink: ink, compact: true)
                return
            }
            let points = DayLine.points(line.events, from: from, to: to, phase: 0,
                                        width: size.width, height: size.height, inset: 4, mark: look.mark)
            guard !points.isEmpty else { return }
            func path(_ slice: [DayLine.Point]) -> Path {
                var path = Path()
                path.addLines(slice.map { CGPoint(x: $0.x, y: $0.y) })
                return path
            }
            canvas.stroke(path(points), with: .color(ink.text.opacity(now == nil ? 0.7 : 0.9)),
                          style: StrokeStyle(lineWidth: 1.5 * ink.lineScale, lineCap: .round, lineJoin: look.lineJoin))
            for (index, event) in line.events.enumerated() where LoopFieldView.isPlan(event.title, done: done) {
                canvas.stroke(path(points.filter { $0.event == index }), with: .color(ink.accent),
                              style: StrokeStyle(lineWidth: 2 * ink.lineScale, lineCap: .round, lineJoin: look.lineJoin))
            }
            if let now, let bead = DayLine.bead(in: points, at: now) {
                canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 5, y: bead.y - 5, width: 10, height: 10)), with: .color(ink.background))
                canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 3.5, y: bead.y - 3.5, width: 7, height: 7)), with: .color(ink.accent))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Opens the reflection on the days that aren't Sunday. A real button, in the accent:
/// as a small grey label with a chevron it read as a heading, and was missed.
private struct LookingBackButton: View {
    let open: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                Image(systemName: "clock.arrow.circlepath")
                VStack(alignment: .leading, spacing: 1) {
                    Text("Looking back").font(Theme.sans(.body, .semibold))
                    Text("How planned to-dos went, and what makes days heavy")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.text.opacity(0.7))
                        .lineLimit(2)
                }
                Spacer(minLength: Space.s)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(open ? 180 : 0))
            }
            .foregroundStyle(Theme.accentText)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.corner(16), style: .continuous).fill(Theme.wash(0.04)))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(16), style: .continuous)
                .strokeBorder(Theme.accent, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Looking back")
        .accessibilityValue(open ? "Open" : "Closed")
        .accessibilityHint("Shows how planned to-dos went and what makes your days heavy")
    }
}

/// How Runa's plans have gone, in a few plain lines, and what it does with that. Until
/// there's enough to say, it says what it will show and when. Scoring its own calls is
/// how Runa gets better at them; showing the score is what lets you trust it the right
/// amount (Lee & See, 2004).
private struct ScorecardCard: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Theme.label("Runa's scorecard")
            if lines.isEmpty {
                Text("Nothing to score yet. Once a few planned blocks have passed, Runa shows here how they went, and plans around the times that work for you.")
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(lines, id: \.self) { line in
                    Text(line)
                        .font(Theme.sans(.subheadline))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("Worked out on this device from your calendar and to-dos. Nothing is sent anywhere.")
                .font(Theme.sans(.caption))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardFrame()
    }
}

/// The Sunday reflection: did giving to-dos a time help, and which kinds of events
/// you've said are hard. Two short facts to carry into the week, not a report.
private struct LookingBack: View {
    let model: RunaModel
    let followThrough: FollowThrough
    /// How Runa's plans turned out (`Scorecard.lines`).
    var scorecard: [String] = []

    var body: some View {
        let hard = heavyKinds
        VStack(alignment: .leading, spacing: Space.m) {
            ScorecardCard(lines: scorecard)
            if followThrough.isMeaningful { FollowThroughCard(result: followThrough) }
            HStack(alignment: .center, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Theme.label("What makes your days heavy")
                    Text(hard.isEmpty
                         ? "Nothing yet. On the home screen, tap “how hard?” next to an event; Runa counts that kind for more from then on."
                         : "You've said these are hard, so Runa counts them for more: " + hard.joined(separator: ", ") + ".")
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Evenings rated toward a tuned Runa: about Runa, not about this week, so
                // it lives here rather than at the top of Week.
                TuningRing(rated: model.profile.ratedDays)
            }
            .cardFrame()
        }
    }

    /// Event kinds you rated hard, heaviest first, by name where Runa has seen one.
    private var heavyKinds: [String] {
        let titles = Dictionary((model.week?.itemsByDay.flatMap { $0 } ?? []).map { ($0.kindKey, $0.title) },
                                uniquingKeysWith: { first, _ in first })
        return model.profile.eventWeights
            .filter { $0.value > 1 }
            .sorted { $0.value > $1.value }
            .prefix(4)
            .map { titles[$0.key] ?? $0.key.capitalizedFirst }
    }
}

/// "1.3×  This week is heavier than your usual." with a ring for how tuned Runa is.
/// Framed as an architectural elevated card rather than a tall capsule outline.
private struct WeekPill: View {
    let week: Insights.Week
    /// How the comparison works, for those who turned on More detail. Shown to everyone
    /// before Dec 17, it made Week open on a paragraph about Runa instead of your week.
    var moreDetail = false

    var body: some View {
        HStack(alignment: .center, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                TightFigure(text: multiple, style: .title, fillsWidth: false)
                    .foregroundStyle(Theme.text)
                Text(sentence)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if moreDetail && week.change == nil {
                    Text("Runa compares it with your usual once 3 of your last 4 weeks have time on the calendar.")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var multiple: String {
        guard let change = week.change else { return Insights.hours(week.upcomingHours) }
        return String(format: "%.1f×", change)
    }

    private var sentence: String {
        guard let change = week.change, let usual = week.usualHours else {
            return "Booked over the next 7 days."
        }
        if change >= Insights.heavierFrom { return "This week is heavier than your usual \(Insights.hours(usual))." }
        if change <= Insights.lighterFrom {
            return week.laterLooksPlanned
                ? "A lighter week so far than your usual \(Insights.hours(usual))."
                : "Less booked so far than your usual \(Insights.hours(usual)); the end of the week may not be planned yet."
        }
        return "About your usual week (\(Insights.hours(usual)) booked)."
    }
}

/// How many evenings you've rated toward a tuned Runa (the day card says "tuned" at
/// the same number): one dot per evening, filled as you rate. Until Dec 17 it was a ring
/// that filled up, which at 0 looked like something still loading; separate dots say
/// it's a count of evenings and show that it has started.
private struct TuningRing: View {
    let rated: Int
    private let target = LoadProfile.tunedAfter

    var body: some View {
        let radius: CGFloat = 26
        let dot: CGFloat = 5.5
        ZStack {
            ForEach(0..<target, id: \.self) { index in
                let angle = Double(index) / Double(target) * 2 * .pi - .pi / 2
                Circle()
                    .fill(index < rated ? Theme.accent : Theme.text.opacity(0.13))
                    .frame(width: dot, height: dot)
                    .offset(x: radius * CGFloat(cos(angle)), y: radius * CGFloat(sin(angle)))
            }
            // Labelled: "0/14" alone didn't say what was counted.
            VStack(spacing: 0) {
                Text("\(min(rated, target))/\(target)")
                    .font(Theme.mono(.caption2))
                Text("rated")
                    .font(Theme.sans(.caption2))
                    .foregroundStyle(Theme.muted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: 2 * (radius - dot) - 4)
        }
        .frame(width: 2 * radius + dot + 4, height: 2 * radius + dot + 4)
        .accessibilityElement()
        .accessibilityLabel("\(rated) of \(target) days rated to tune Runa to you")
    }
}

/// Worth knowing, answerable. Every row can be acted on (Block it, or a time) or
/// answered ("Got it", or "Done" for a deadline), and the answer shows underneath with
/// Undo. Before, rows only went away when the calendar changed, so a deadline you'd
/// finished kept telling you about itself.
struct WorthKnowing: View {
    let model: RunaModel
    let insights: [Insight]
    var empty = "Nothing stands out this week."
    /// Home passes this so a row about the whole week can open Week (owner, Dec 18:
    /// "Worth knowing is useless without actions"). On Week itself it's nil.
    var openWeek: (() -> Void)? = nil
    /// The day a row is about, opened where you can plan or free up time.
    @State private var peek: PeekDay?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            InsightList(insights: insights, title: "Worth knowing", empty: empty,
                        showsEmpty: model.question == nil && model.recentQuestion == nil,
                        onBlock: model.block(_:at:), onDismiss: model.dismiss(_:),
                        now: model.now,
                        onSeeDay: { day in Haptic.choice.play(); peek = PeekDay(day: day) },
                        onOpenWeek: openWeek)
            InsightReceipt(model: model)
            // After what's worth knowing: a question is optional, the facts come first.
            if let question = model.question {
                QuestionRow(model: model, question: question)
            }
            QuestionReceipt(model: model)
        }
        .animation(.snappy, value: model.recentInsight)
        .animation(.snappy, value: model.question?.id)
        .animation(.snappy, value: model.recentQuestion)
        .cardFrame()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
    }
}

/// "How hard is “Work shift”?", with why Runa is asking (which days your answer
/// decides) and the three answers. Shown only when an answer would change how a day
/// reads (`WorthAsking`). "Not now" puts it off for two weeks; nothing else is asked
/// today either way.
private struct QuestionRow: View {
    let model: RunaModel
    let question: WorthAsking.EventQuestion

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(question.question).font(Theme.sans(.body, .medium))
                Spacer(minLength: 0)
                Button {
                    Haptic.soft.play()
                    withAnimation(.snappy) { model.notNow(question) }
                } label: {
                    Text("Not now").padding(Space.m).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(.secondary)
                .fixedSize()
                .padding(-Space.m)
                .accessibilityHint("Runa won't ask about this event for two weeks.")
            }
            Text(question.reason(now: model.now, calendar: .current))
                .font(Theme.sans(.subheadline))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Space.s) {
                ForEach(Todo.Difficulty.allCases, id: \.self) { level in
                    Chip(title: level.label.capitalized, selected: false) {
                        withAnimation(.snappy) { model.answer(question, level) }
                    }
                    .accessibilityHint("Counts every “\(question.title)” as \(level.label).")
                }
            }
            .padding(.top, Space.xs)
        }
        .padding(.vertical, Space.m + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
        .accessibilityElement(children: .contain)
        .transition(.opacity)
    }
}

/// What your answer changed ("“Work shift” counts as hard now. Tomorrow reads
/// heavy."), with Undo, for a few seconds.
private struct QuestionReceipt: View {
    let model: RunaModel

    var body: some View {
        if let recent = model.recentQuestion {
            HStack(alignment: .firstTextBaseline) {
                Text(recent.summary)
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button { Haptic.soft.play(); withAnimation(.snappy) { model.undoQuestion() } } label: {
                    Text("Undo").padding(Space.m).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .font(Theme.sans(.caption, .medium))
                .foregroundStyle(Theme.accentText)
                .fixedSize()
                .padding(-Space.m)
            }
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
            .transition(.opacity)
        }
    }
}

/// Insight rows: title, then the numbers behind it. Used on the Week screen and,
/// shortened, on Today.
struct InsightList: View {
    let insights: [Insight]
    let title: String
    var empty = "Nothing stands out this week."
    /// False when something else fills the section (a question), so it doesn't also
    /// say there's nothing.
    var showsEmpty = true
    /// Adds the stretch you picked to the calendar. Rows with options show them as
    /// choices ("Tue 14:00"); with a single option, "Block it".
    var onBlock: (@MainActor (Insight, DateInterval) -> Void)?
    /// "Got it" (or "Done", for a deadline): this one goes, and Runa remembers you
    /// answered it rather than showing it again on the next refresh.
    var onDismiss: (@MainActor (Insight) -> Void)?
    /// For a row with no time to pick: open the day it's about (heavy days, no break,
    /// a short night, a crunch) or, for the whole week, Week. Every row ends in
    /// something you can do, not only a fact.
    var now = Date()
    var onSeeDay: (@MainActor (Date) -> Void)?
    var onOpenWeek: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: title)
            if insights.isEmpty && showsEmpty {
                Text(empty)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
                    .transition(.opacity)
            }
            ForEach(insights) { insight in
                let hasPrimaryAction = (onBlock != nil && insight.options.count == 1)
                    || (insight.options.isEmpty && insight.day != nil && onSeeDay != nil)
                    || (insight.options.isEmpty && insight.day == nil && onOpenWeek != nil)
                VStack(alignment: .leading, spacing: Space.xs + 2) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Text(insight.title)
                            .font(Theme.sans(.body, .medium))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: Space.s)
                        if let onDismiss {
                            Button {
                                Haptic.soft.play()
                                withAnimation(.snappy) { onDismiss(insight) }
                            } label: {
                                Text(insight.kind.isDeadline ? "Done" : "Got it")
                                    .padding(.leading, Space.s)
                                    .padding(.vertical, 2)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize()
                            .accessibilityHint(insight.kind.isDeadline
                                ? "Says it's handled. Runa stops showing it."
                                : "Hides this one. Runa remembers you've seen it.")
                        }
                    }
                    Text(insight.detail)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let onBlock, insight.options.count > 1 {
                        SlotChoices(options: insight.options) { slot in
                            Haptic.success.play()
                            onBlock(insight, slot)
                        }
                        .padding(.top, 2)
                    }
                    if hasPrimaryAction {
                        HStack(alignment: .center, spacing: Space.m) {
                            if let onBlock, let only = insight.options.first, insight.options.count == 1 {
                                PillButton(title: "Block it") { Haptic.success.play(); onBlock(insight, only) }
                            } else if insight.options.isEmpty, let day = insight.day, let onSeeDay {
                                QuietPillButton(title: "See \(Self.dayWord(day, now: now))") { onSeeDay(day) }
                                    .accessibilityHint("Opens that day, where you can plan a to-do or free up time.")
                            } else if insight.options.isEmpty, insight.day == nil, let onOpenWeek {
                                QuietPillButton(title: "Open Week") { onOpenWeek() }
                                    .accessibilityHint("Shows the week, where Runway can lay out your to-dos.")
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.top, Space.xs)
                    }
                }
                .padding(.vertical, Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
                .accessibilityElement(children: .contain)
                .transition(.opacity)
            }
        }
        // Rows come and go as you answer them and as the calendar changes: a short
        // fade, not a slide, so a changed list reads as the same list, updated.
        .animation(.snappy, value: insights.map(\.id))
    }
}

extension InsightList {
    /// "today", "tomorrow", or the weekday.
    static func dayWord(_ day: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(day, inSameDayAs: tomorrow) { return "tomorrow" }
        return day.formatted(.dateTime.weekday(.wide))
    }
}

/// The second-weight action beside a filled `PillButton`: an accent outline, for
/// "go and look" rather than "do it".
struct QuietPillButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accentText)
                .lineLimit(1)
                .fixedSize()
                .frame(minHeight: Metrics.target - Metrics.chipPadding * 1.3)
                .padding(.horizontal, Metrics.chipPadding * 1.5)
                .padding(.vertical, Metrics.chipPadding * 0.65)
                .background(ControlShape().strokeBorder(Theme.accentText.opacity(0.45), lineWidth: 1))
                .contentShape(ControlShape())
        }
        .buttonStyle(.plain)
    }
}

/// "Done: “Essay due” Friday. Undo" for a few seconds after you answer an insight,
/// and, after the third "Got it" for one kind in two weeks, an offer to stop showing
/// that kind. Runa suggests; you switch it off (and Settings can switch it back).
struct InsightReceipt: View {
    let model: RunaModel

    var body: some View {
        if let answered = model.recentInsight {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline) {
                    Text(answered.summary)
                        .font(Theme.sans(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer()
                    Button { Haptic.soft.play(); withAnimation(.snappy) { model.undoDismiss() } } label: {
                        Text("Undo").padding(Space.m).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.caption, .medium))
                    .foregroundStyle(Theme.accentText)
                    .padding(-Space.m)
                }
                if let group = answered.offerToStop,
                   let name = Insight.groups.first(where: { $0.id == group })?.title {
                    HStack(alignment: .firstTextBaseline) {
                        Text("That's three times for “\(name)” lately. Stop showing it?")
                            .font(Theme.sans(.caption))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button { Haptic.soft.play(); withAnimation(.snappy) { model.stopShowing(group) } } label: {
                            Text("Stop showing").padding(Space.m).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.caption, .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize()
                        .padding(-Space.m)
                        .accessibilityHint("You can turn it back on in Settings, under What Runa watches for.")
                    }
                }
            }
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
            .transition(.opacity)
        }
    }
}

/// Up to three free stretches to pick from: "Tue 14:00", "Wed 09:30".
private struct SlotChoices: View {
    let options: [DateInterval]
    let pick: (DateInterval) -> Void

    var body: some View {
        let calendar = Calendar.current
        WrapRow {
            ForEach(options, id: \.start) { slot in
                Chip(title: label(slot, calendar: calendar), selected: false) { pick(slot) }
                    .accessibilityLabel("Block \(label(slot, calendar: calendar)) to \(Formats.time(slot.end, calendar: calendar))")
            }
        }
    }

    private func label(_ slot: DateInterval, calendar: Calendar) -> String {
        TodoLoad.dayText(slot.start, now: Date(), calendar: calendar).capitalizedFirst
            + " " + Formats.time(slot.start, calendar: calendar)
    }
}

/// "Added Focus · Essay, Tue 14:00. Undo" for a few seconds after you pick a time.
/// Every change Runa makes to your calendar can be taken back.
struct BlockedNote: View {
    let model: RunaModel

    var body: some View {
        if let added = model.recentBlock {
            HStack {
                // A block with no to-do is "focus time", not “Focus · protected with Runa”.
                let what = added.title == Todo.blockTitle(for: Todo.plainFocus) ? "focus time" : "“\(added.title)”"
                Text("Added \(what), \(TodoLoad.dayText(added.start, now: model.now, calendar: .current)) \(Formats.time(added.start, calendar: .current)).")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Undo") { Haptic.soft.play(); model.undoRecentBlock() }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.caption, .medium))
                    .foregroundStyle(Theme.accentText)
            }
        }
    }
}

/// What the on-device model has done, in one place, with a way to undo each call it
/// made about your calendar. Showing every model touch means you'll also see its
/// mistakes, and people drop a system quickly after seeing it err (Dietvorst, Simmons
/// & Massey, 2015) unless fixing it is easy. So each reading has its correction here.
private struct ModelRecord: View {
    let model: RunaModel
    @State private var open = false

    var body: some View {
        let flagged = model.intelligence.flagged(in: model.calendarService)
        let privateCount = flagged.filter { $0.reading.personal && $0.reading.userPrivate == nil }.count
        let deadlineCount = flagged.filter { $0.reading.deadline && $0.reading.userDeadline == nil }.count
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.xs + 2) {
                Text("✦").foregroundStyle(Theme.accentText)
                Theme.label("On-device model")
            }
            Text(model.intelligence.note)
                .font(Theme.sans(.subheadline))
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Space.s) {
                Job(text: "Reads event titles once, to spot private appointments and deadlines the word lists miss.")
                Job(text: "Reads your to-do lines when you pause typing, to fill in the day or size.")
                Job(text: "Writes the one sentence on the day card, checked against its facts.")
                Job(text: "Never decides how heavy a day is, never picks how hard something is, and never chats. The rules do the maths.")
            }
            if !flagged.isEmpty {
                Button {
                    withAnimation(.snappy) { open.toggle() }
                } label: {
                    Text("Marked \(privateCount) private · \(deadlineCount) as deadlines \(open ? "▾" : "▸")")
                        .font(Theme.mono(.caption))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                if open {
                    ForEach(flagged, id: \.key) { entry in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.reading.title ?? entry.key).lineLimit(1)
                                Text([entry.reading.personal && entry.reading.userPrivate == nil ? "private" : nil,
                                      entry.reading.deadline && entry.reading.userDeadline == nil ? "deadline" : nil]
                                    .compactMap { $0 }.joined(separator: " · "))
                                    .font(Theme.mono(.caption2))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Wrong") {
                                Haptic.firm.play()
                                let item = CalendarItem(title: entry.reading.title ?? entry.key, start: .now, end: .now)
                                model.intelligence.correct(item, notPrivate: true, notDeadline: true, in: model.calendarService)
                            }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.accentText)
                        }
                        .padding(.vertical, Space.xs)
                    }
                }
            }
        }
    }
}

private struct Job: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Text("·").foregroundStyle(Theme.muted)
            Text(text)
                .font(Theme.sans(.caption))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
