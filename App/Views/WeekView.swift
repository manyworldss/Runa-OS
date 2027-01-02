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
struct WeekView: View {
    let model: RunaModel
    var embedded = false
    /// The phone keeps Week alive behind Today; this says which one you're looking at.
    var isShown = true
    /// Goes up when you tap Week while you're on it, or come from Today: back to the top.
    var again = 0
    /// Goes up when Today asks for times for what's open.
    var planAsked = 0
    #if os(iOS)
    /// By time or To-dos. The phone holds it, so Today can open Week on your to-dos.
    @Binding var plannerMode: WeekPlanner.Mode
    #endif
    var openSettings: (() -> Void)? = nil
    @State private var crunch: Insights.Crunch?
    @State private var peek: PeekDay?
    /// The to-do you picked, to place in one of the days.
    @State private var picked: UUID?
    /// The draft of the week plan being looked at, and what was just added from one.
    @State private var weekPlan: WeekPlan.Draft?
    @State private var weekPlanTaken: WeekPlanTaken?
    @State private var weekPlanLanded = Int.max
    var body: some View {
        let calendar = Calendar.current
        VStack(spacing: 0) {
        #if os(iOS)
        // The same frame as Today: what it's about and how to move in it stay put at the
        // top, and the page scrolls under.
        VStack(alignment: .leading, spacing: Space.m) {
            if let week = model.week {
                WeekHeader(model: model, week: week, openSettings: openSettings ?? {})
                PlannerModePicker(mode: $plannerMode)
            } else {
                ScreenHeader(eyebrow: "Next 7 days", title: "Week", openSettings: openSettings ?? {})
            }
        }
        .padding(.horizontal, Space.words)
        .padding(.bottom, Space.m)
        .topPanel()
        #endif
        ScrollViewReader { page in
        VerticalPage {
            VStack(alignment: .leading, spacing: Self.gap) {
                if let week = model.week {
                    // The top, tightened (owner, Dec 18: "not a fan of the week page… the
                    // top"): the week's hours and the offer to find times share one card.
                    let weekPlanBusy = weekPlan != nil || weekPlanTaken != nil
                    #if os(iOS)
                    let sentenceAbove = embedded
                    #else
                    let sentenceAbove = false
                    #endif
                    if sentenceAbove {
                        // The hours are in the title's figures; the offer to find times is its
                        // own one-line card.
                        if !weekPlanBusy {
                            WeekPlanCard(model: model, draft: $weekPlan, taken: $weekPlanTaken, landed: $weekPlanLanded, framed: true, openDay: { peek = PeekDay(day: $0) })
                        }
                    } else {
                        VStack(alignment: .leading, spacing: Space.m) {
                            WeekPill(week: week)
                            if !weekPlanBusy {
                                WeekPlanCard(model: model, draft: $weekPlan, taken: $weekPlanTaken, landed: $weekPlanLanded, openDay: { peek = PeekDay(day: $0) })
                            }
                        }
                        .cardFrame()
                    }
                    if weekPlanBusy {
                        WeekPlanCard(model: model, draft: $weekPlan, taken: $weekPlanTaken, landed: $weekPlanLanded, openDay: { peek = PeekDay(day: $0) })
                    }
                    // One way to place things at a time: while a week plan draft is open, the
                    // one-at-a-time picker waits.
                    #if os(iOS)
                    // The swap is at once, so the days never show through the to-dos.
                    Group {
                        if plannerMode == .time {
                            // The to-do chips that sat above these went on Dec 21: pick one,
                            // then find a time, was two steps for what To-dos does in one.
                            WeekLines(model: model, week: week, todo: pickedTodo, open: { peek = PeekDay(day: $0) }, place: place,
                                      draft: weekPlanLegs, shown: isShown)
                                .padding(.horizontal, Space.inside)
                                .padding(.top, Space.l)
                                .dayBlock()
                                .id(WeekPlanner.Mode.time)
                        } else {
                            WeekPlanner(model: model)
                                .id(WeekPlanner.Mode.task)
                        }
                    }
                    .transaction { $0.animation = nil }
                    if plannerMode == .time { ComingUp(model: model) }
                    #else
                    if weekPlan == nil {
                        ToPlace(model: model, picked: $picked, plan: commit)
                    }
                    WeekLines(model: model, week: week, todo: pickedTodo, open: { peek = PeekDay(day: $0) }, place: place,
                              draft: weekPlanLegs)
                    #endif
                    if let crunch { CrunchCard(model: model, crunch: crunch) }
                    // Only when there's something in it: a card to say nothing stands out
                    // is one more thing to read.
                    if !model.insights.isEmpty {
                        WorthKnowing(model: model, insights: model.insights)
                    }
                } else {
                    Text("Connect your calendar in Settings and Runa will lay out your week.")
                        .foregroundStyle(Theme.muted)
                        .cardFrame()
                    #if os(iOS)
                    // Your to-dos don't need a calendar. Until Dec 24 this page was empty without one,
                    // and "See all" on Today led here.
                    if model.todos.contains(where: { !$0.done }) { WeekPlanner(model: model) }
                    #endif
                }
            }
            #if os(macOS)
            // Inside the Mac panel, which already has its margins and the Today / Week switch.
            .padding(.vertical, Space.xs)
            #else
            .padding(.horizontal, Space.edge)
            .padding(.top, Space.m)
            .padding(.bottom, Space.xl)
            #endif
            .id(Self.top)
        }
        .slidesUnderPanel()
        #if os(iOS)
        // Days and To-dos are two pages that share a scroll. Switching starts at the top:
        // from far down Days, To-dos opened below your to-dos (found Dec 23, walking through).
        .onChange(of: plannerMode) { _, _ in page.scrollTo(Self.top, anchor: .top) }
        .onChange(of: again) { _, _ in withAnimation(.snappy) { page.scrollTo(Self.top, anchor: .top) } }
        #endif
        }
        }
        .runaSurface()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
        // Further ahead: worked out when you open Week and when your to-dos or plans
        // change, not on every tick.
        .onAppear {
            lookAround()
        }
        .onChange(of: isShown) { _, shown in if shown { lookAround() } }
        .onChange(of: planAsked, initial: true) { _, asked in
            guard asked > 0, weekPlanTaken == nil else { return }
            weekPlanLanded = Int.max
            weekPlan = model.weekPlanDraft()
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            if DebugTour.open == "peek", let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: model.now)) {
                peek = PeekDay(day: tomorrow)
            }
            if let name = DebugTour.argument("pick") { picked = model.todos.first { $0.name == name }?.id }
            if UserDefaults.standard.string(forKey: "RunaPlanner") == "task" { plannerMode = .task }
            if DebugTour.open == "times" {
                try? await Task.sleep(for: .seconds(1))
                weekPlan = model.weekPlanDraft()
            }
            // `-RunaOpen times:add`: builds one and adds it all, as the two taps would.
            if DebugTour.argument("times") == "add" {
                try? await Task.sleep(for: .seconds(1))
                if let draft = model.weekPlanDraft() { weekPlanTaken = model.takeWeekPlan(draft.legs) }
            }
        }
        #endif
        .onChange(of: model.todos) { _, _ in lookAround() }
        .onChange(of: model.plannedTodos) { _, _ in lookAround() }
    }

    private static let top = "top"

    #if os(iOS)
    private static let gap = Space.m
    #else
    private static let gap = Space.l
    #endif

    /// The draft on the days, as far as it has landed.
    private var weekPlanLegs: [WeekPlan.Leg] { Array((weekPlan?.legs ?? []).prefix(weekPlanLanded)) }

    private var pickedTodo: Todo? {
        model.todos.first { $0.id == picked && !$0.done && model.plannedTodos[$0.name] == nil }
    }

    private func lookAround() {
        crunch = model.crunch()
    }

    /// Puts the picked to-do at the start of a free stretch, then lets go of it.
    private func place(_ stretch: DateInterval) {
        guard let todo = pickedTodo else { return }
        commit(todo, model.block(for: todo, in: stretch))
    }

    /// Adds the block to the calendar. The receipt says what and when, with Undo.
    private func commit(_ todo: Todo, _ block: DateInterval) {
        guard let eventID = model.place(todo, at: block) else { return }
        Haptic.success.play()
        withAnimation(.snappy) { picked = nil }
        model.sayPlanned(todo.name, eventID: eventID, start: block.start)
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
            .filter { $0.comesUp && model.plannedTodos[$0.name] == nil }
            .sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }
        let visible = expanded ? open : Array(open.prefix(Self.limit))
        let hidden = max(0, open.count - visible.count)
        if !open.isEmpty {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text(picked == nil ? "Give a to-do a time" : "Pick a free time below")
                        .font(Theme.sans(.caption, .medium))
                        .foregroundStyle(picked == nil ? Theme.muted : Theme.accentText)
                    Spacer(minLength: 0)
                    if hidden > 0 || (expanded && open.count > Self.limit) {
                        Button(expanded ? "Fewer" : "All \(open.count)") {
                            Haptic.choice.play()
                            withAnimation(.snappy(duration: 0.22)) { expanded.toggle() }
                        }
                        .buttonStyle(.press)
                        .font(Theme.sans(.caption, .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize()
                    }
                }
                WrapRow(spacing: Space.s, lineSpacing: Space.s) {
                    // Tightest first, without saying "tight" (owner's call, Dec 18).
                    ForEach(visible) { todo in
                        Chip(title: todo.name, selected: picked == todo.id) {
                            withAnimation(.snappy) { picked = picked == todo.id ? nil : todo.id }
                        }
                        .accessibilityLabel(todo.name)
                        .accessibilityHint(picked == todo.id ? "Picked. Choose a time below, or tap again to let go." : "Pick it, then choose a time below.")
                    }
                }
                if let todo = open.first(where: { $0.id == picked }), let slot = model.todoTimes[todo.id] {
                    Suggestion(todo: todo, slot: slot, model: model) { plan(todo, slot) }
                }
            }
        }
    }
}

/// "Thu 2:00 PM could work · Plan it": the rules' pick for the to-do (hard work in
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
            VStack(alignment: .leading, spacing: Space.hair) {
                Text("\(when) could work")
                    .font(Theme.sans(.subheadline, .medium))
                Text(todo.summary(now: model.now, calendar: calendar))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(Theme.muted)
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
    /// A week plan draft being looked at: drawn dashed on each day's line.
    var draft: [WeekPlan.Leg] = []
    /// Whether you're looking at it: each day's line is drawn when you do (`DrawnAcross`).
    var shown = true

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
                    legs: draft.filter { calendar.isDate($0.slot.start, inSameDayAs: day.day) },
                    index: index,
                    shown: shown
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
    let line: DayWindow
    let from: Date
    let to: Date
    let isToday: Bool
    let isHeaviest: Bool
    let due: [Todo]
    let todo: Todo?
    let open: () -> Void
    let place: (DateInterval) -> Void
    var legs: [WeekPlan.Leg] = []
    var index = 0
    var shown = true
    private static let dateWidth: CGFloat = 36
    @Environment(\.dynamicTypeSize) private var size
    /// At the largest text sizes the day and its hours go above the line. Beside it they broke in
    /// the middle of a word: "Th / u" (seen Dec 24), and "stead / y" one size below those
    /// (Dec 25).
    private var tall: Bool { size >= .xxxLarge }
    /// Where the words under the line start.
    private var indent: CGFloat { tall ? 0 : Self.dateWidth + Space.m }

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
                Group {
                    if tall {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                                date
                                Spacer(minLength: Space.s)
                                load
                            }
                            shape(fitting)
                        }
                    } else {
                        HStack(alignment: .center, spacing: Space.m) {
                            VStack(alignment: .leading, spacing: 0) { date }
                                .frame(width: Self.dateWidth, alignment: .leading)
                            shape(fitting)
                            VStack(alignment: .trailing, spacing: 0) { load }
                                .frame(width: 54, alignment: .trailing)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel(label(calendar: calendar))
            .accessibilityHint("Opens the day and its free time")

            // What's on, by name: the line alone shows a day's shape, and only Runa's
            // own blocks (in the accent) stood out, so the row read as Runa's things only.
            // What there is to do follows on the same line (Dec 23: it was a line of its own).
            let holds = [summary(calendar: calendar), toDo].filter { !$0.isEmpty }.joined(separator: " · ")
            if !holds.isEmpty {
                Text(holds)
                    .font(Theme.sans(.footnote))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(tall ? 4 : 2)
                    .padding(.leading, indent)
            }
            if !legs.isEmpty {
                Text("Could go here: " + legs.map { Formats.time($0.slot.start, calendar: calendar) + " " + Todo.shownName($0.todo.name) }.joined(separator: " · "))
                    .font(Theme.sans(.footnote))
                    .foregroundStyle(Theme.accentText)
                    .lineLimit(1)
                    .padding(.leading, indent)
            }
            if todo != nil {
                if fitting.isEmpty {
                    Text(stretches.isEmpty ? "No free half hour." : "After the day you set for it.")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, indent)
                } else {
                    WrapRow {
                            ForEach(fitting.prefix(4), id: \.start) { stretch in
                                Chip(title: Formats.time(stretch.start, calendar: calendar) + " · " + Insights.hours(stretch.duration / 3600),
                                     selected: false) { place(stretch) }
                                    .accessibilityLabel("Put it at \(Formats.time(stretch.start, calendar: calendar)), \(Insights.hours(stretch.duration / 3600)) free")
                            }
                    }
                    .padding(.leading, indent)
                }
            }
        }
        .padding(.vertical, Space.m)
    }

    @ViewBuilder
    private var date: some View {
        Text(day.day.formatted(.dateTime.weekday(.abbreviated)))
            .font(Theme.sans(.caption, .medium))
            .foregroundStyle(isToday ? Theme.text : Theme.muted)
        Text(day.day.formatted(.dateTime.day()))
            .font(Theme.said(.title3))
    }

    /// How the day reads, for every day: the forecast is the point of Week.
    @ViewBuilder
    private var load: some View {
        let eveningDone = isToday && day.bookedMinutes == 0 && !line.events.isEmpty
        Text(eveningDone ? "0h left" : Insights.hours(Double(day.bookedMinutes) / 60))
            .font(Theme.sans(.subheadline, .medium))
        // "heavy, midterm": why, when the hours above don't say it (the owner, Dec 25).
        let why = eveningDone ? nil : day.heavyBecause
        Text((eveningDone && day.todoMinutes == 0 ? "done" : day.level.rawValue) + (why == nil ? "" : ","))
            .font(Theme.sans(.caption, day.level == .heavy && !eveningDone ? .medium : .regular))
            .foregroundStyle(day.level == .heavy && !eveningDone ? Theme.accentText : Theme.muted)
        if let why {
            Text(why)
                .font(Theme.sans(.caption, .medium))
                .foregroundStyle(Theme.accentText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func shape(_ fitting: [DateInterval]) -> some View {
        WeekDayLine(line: line, from: from, to: to, now: isToday ? model.now : nil,
                    free: todo == nil ? [] : fitting, done: model.finishedNames,
                    drafted: legs.map(\.slot))
            .frame(height: 38)
            .modifier(DrawnAcross(index: index, shown: shown))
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

    /// "To do: Econ essay, Groceries": what's for that day and has no time yet. What has one is
    /// already in the line, at its time.
    private var toDo: String {
        let waiting = due.filter { model.plannedTodos[$0.name] == nil }
        return waiting.isEmpty ? "" : "To do: " + waiting.map(\.name).joined(separator: ", ")
    }

    private func label(calendar: Calendar) -> String {
        var parts = [day.day.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                     Insights.hours(Double(day.bookedMinutes) / 60) + " booked"]
        if !line.events.isEmpty { parts.append(summary(calendar: calendar)) }
        for shift in model.workKeptClear(on: day.day) {
            parts.append("work " + Formats.range(shift.start, shift.end, calendar: calendar))
        }
        parts.append(day.level.rawValue + (day.heavyBecause.map { " because of \($0 == "no breaks" ? "" : "the ")\($0)" } ?? ""))
        if !toDo.isEmpty { parts.append(toDo) }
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
    /// Where a week plan draft would put to-dos: dashed, not on the calendar yet.
    var drafted: [DateInterval] = []

    var body: some View {
        let ink = DayInk.current
        #if os(iOS)
        let graphic = DayGraphic.bar
        #else
        let graphic = Theme.graphic
        #endif
        let look = Theme.look
        let soon = Theme.soon, paper = Theme.cardBackground
        // In Eclipse, what Runa has planned with you is in the colour of what it is.
        let plans = [ThingKind.shopping, .other, .call].map { ($0.sort, Theme.line(for: $0)) }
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
            if look.isAlmanac {
                Self.print(line.events, closed: line.closed, in: &canvas, size: size, x: x, now: now, done: done, ink: ink.accent, soon: soon, paper: paper,
                           plan: Dictionary(uniqueKeysWithValues: plans))
                return
            }
            if graphic != .line {
                let track = CGRect(x: 4, y: (size.height - 12) / 2 - 2, width: max(size.width - 8, 1), height: 12)
                DayDrawing.bar((line.events, from, to, line.closed), in: &canvas, track: track, now: now, marker: now != nil,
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
            for (index, event) in line.events.enumerated() where DayDrawing.isPlan(event.title, done: done) {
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

    /// The five themes: a ruled line with what's booked on it as small shaded boxes, the way
    /// an engraver shades. What Runa has planned with you is solid. Now is a mark in the
    /// second ink, and what's behind it is faint.
    ///
    /// Hours Runa won't offer (your work, the sleep after a night up) are a pale band. Until
    /// Dec 23 these themes left them out, so a day with work and a full evening looked open
    /// while the week plan said there was no room in it.
    private static func print(_ events: [DayLine.Event], closed: [DateInterval], in canvas: inout GraphicsContext, size: CGSize, x: (Date) -> Double,
                              now: Date?, done: Set<String>, ink: Color, soon: Color, paper: Color, plan: [ThingKind.Sort: Color]) {
        let middle = Double(size.height) / 2 - 2, tall = 13.0
        for stretch in closed {
            let left = max(x(stretch.start), 4), right = min(x(stretch.end), Double(size.width) - 4)
            guard right > left else { continue }
            canvas.fill(Path(CGRect(x: left, y: middle - tall / 2, width: right - left, height: tall)), with: .color(ink.opacity(0.16)))
        }
        var rule = Path()
        rule.move(to: CGPoint(x: 4, y: middle))
        rule.addLine(to: CGPoint(x: Double(size.width) - 4, y: middle))
        canvas.stroke(rule, with: .color(ink.opacity(0.4)), lineWidth: 1)
        // Things booked over each other are one box, not two sets of crossing lines.
        var boxes: [(from: Date, to: Date)] = []
        for event in events.sorted(by: { $0.start < $1.start }) where !DayDrawing.isPlan(event.title, done: done) {
            if let last = boxes.last, event.start <= last.to {
                boxes[boxes.count - 1].to = max(last.to, event.end)
            } else {
                boxes.append((event.start, event.end))
            }
        }
        func rect(_ from: Date, _ to: Date) -> CGRect {
            let left = max(x(from), 2), right = min(x(to), Double(size.width) - 2)
            return CGRect(x: left, y: middle - tall / 2, width: max(right - left, 4), height: tall)
        }
        for box in boxes {
            let frame = rect(box.from, box.to)
            var shaded = canvas
            if let now, box.to <= now { shaded.opacity = 0.45 }
            shaded.fill(Path(frame), with: .color(paper))
            shaded.stroke(Path(frame), with: .color(ink), lineWidth: 1.1)
            var inside = shaded
            inside.clip(to: Path(frame))
            var lines = Path()
            var at = Double(frame.minX) + 1
            while at < Double(frame.maxX) + 6 {
                lines.move(to: CGPoint(x: at, y: Double(frame.minY)))
                lines.addLine(to: CGPoint(x: at - 6, y: Double(frame.maxY)))
                at += 4
            }
            inside.stroke(lines, with: .color(ink), lineWidth: 0.9)
        }
        for event in events where DayDrawing.isPlan(event.title, done: done) {
            let frame = rect(event.start, event.end)
            canvas.fill(Path(frame.insetBy(dx: -1.5, dy: -1.5)), with: .color(paper))
            let name = String(event.title.dropFirst(Todo.blockTitle(for: "").count))
            canvas.fill(Path(frame), with: .color(plan[ThingKind.of(name).sort] ?? ink))
        }
        if let now {
            var mark = Path()
            mark.move(to: CGPoint(x: x(now), y: middle - tall / 2 - 5))
            mark.addLine(to: CGPoint(x: x(now), y: middle + tall / 2 + 5))
            canvas.stroke(mark, with: .color(paper), lineWidth: 5)
            canvas.stroke(mark, with: .color(soon), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }
}

/// "1.3×  This week is heavier than your usual."
private struct WeekPill: View {
    let week: Insights.Week

    var body: some View {
        HStack(alignment: .center, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                TightFigure(text: multiple, style: .title, fillsWidth: false)
                    .foregroundStyle(Theme.text)
                Text(sentence)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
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
                : "Less booked so far than your usual \(Insights.hours(usual))."
        }
        return "About your usual week (\(Insights.hours(usual)) booked)."
    }
}

/// Worth knowing, answerable. Every row can be acted on (Block it, or a time) or
/// answered ("Got it", or "Done" for a deadline), and the receipt has Undo. Before, rows only went away when the calendar changed, so a deadline you'd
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
                        onBlock: model.block(_:at:), onDismiss: model.dismiss(_:),
                        now: model.now,
                        onSeeDay: { day in Haptic.choice.play(); peek = PeekDay(day: day) },
                        onOpenWeek: openWeek)
        }
        .cardFrame()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
    }
}

/// Insight rows: title, then the numbers behind it. Used on the Week screen and,
/// shortened, on Today.
struct InsightList: View {
    let insights: [Insight]
    let title: String
    var empty = "Nothing stands out this week."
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
            if insights.isEmpty {
                Text(empty)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
                    .transition(.opacity)
            }
            ForEach(insights) { insight in
                let hasPrimaryAction = (onBlock != nil && insight.options.count == 1)
                    || (insight.options.isEmpty && insight.day != nil && onSeeDay != nil)
                    || (insight.options.isEmpty && insight.day == nil && onOpenWeek != nil)
                VStack(alignment: .leading, spacing: Space.s) {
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
                                    .padding(.vertical, Space.hair)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.press)
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize()
                            .accessibilityHint(insight.kind.isDeadline
                                ? "Says it's handled. Runa stops showing it."
                                : "Hides this one. Runa remembers you've seen it.")
                        }
                    }
                    if !insight.detail.isEmpty {
                        Text(insight.detail)
                            .font(Theme.sans(.subheadline))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let onBlock, insight.options.count > 1 {
                        SlotChoices(options: insight.options) { slot in
                            Haptic.success.play()
                            onBlock(insight, slot)
                        }
                        .padding(.top, Space.hair)
                    }
                    if hasPrimaryAction {
                        HStack(alignment: .center, spacing: Space.m) {
                            if let onBlock, let only = insight.options.first, insight.options.count == 1 {
                                PillButton(title: "Plan it") { Haptic.success.play(); onBlock(insight, only) }
                            } else if insight.options.isEmpty, let day = insight.day, let onSeeDay {
                                QuietPillButton(title: "See \(Self.dayWord(day, now: now))") { onSeeDay(day) }
                                    .accessibilityHint("Opens that day, where you can plan a to-do or free up time.")
                            } else if insight.options.isEmpty, insight.day == nil, let onOpenWeek {
                                QuietPillButton(title: "Open Week") { onOpenWeek() }
                                    .accessibilityHint("Shows the week, where Runa can find times for your to-dos.")
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.top, Space.xs)
                    }
                }
                .padding(.top, Space.m)
                // The card has its own edge under the last one. With both, the bottom looked empty.
                .padding(.bottom, insight.id == insights.last?.id ? 0 : Space.m)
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
        .buttonStyle(.press)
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
