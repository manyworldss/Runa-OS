import SwiftUI
import TipKit

/// The pieces of the home screen, shared by the iPhone and the Mac panel. Every section
/// has the same shape: a small label, then hairline rows. One rhythm down the screen is
/// what makes it feel balanced.

/// A section label with an optional reading on the right ("3 open").
struct SectionHeader: View {
    let title: String
    var trailing: String?
    /// Text to send from a share button at the end (`SharedList`), if this section can
    /// be sent to someone.
    var send: String? = nil
    /// The heading of a block of its own, in the size Today's blocks use.
    var prominent = false

    var body: some View {
        // Centred, not on the baseline, so the share icon sits level with the label;
        // the label and count are the same size, so they line up either way.
        HStack(alignment: .center) {
            if prominent {
                Text(title).font(Theme.sans(.headline, .semibold)).accessibilityAddTraits(.isHeader)
            } else {
                Theme.label(title)
            }
            Spacer()
            if let trailing {
                // Counts roll to their new value ("3 open" → "4 open") so you see what
                // an add or a check-off changed.
                Text(trailing).font(Theme.sans(.footnote)).foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            if let send, !send.isEmpty {
                ShareLink(item: send, subject: Text(title), preview: SharePreview(title)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.accentText)
                        // A full 44 pt target without making the header taller.
                        .frame(width: Metrics.target, height: Metrics.target, alignment: .trailing)
                        .contentShape(Rectangle())
                        .padding(.vertical, -14)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Send this list")
                .accessibilityHint("Opens the share sheet with the list as text: names and dates only.")
            }
        }
        .padding(.bottom, Space.s)
    }
}

extension View {
    /// The hairline that separates rows inside a card (Worth knowing, To-dos, Still to
    /// come): one weight everywhere, so every list in the app reads as the same kind.
    func hairlineAbove() -> some View {
        overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
    }
}

/// A row with a hairline above it, the same as the Week screen's lists.
private struct Row<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
    }
}

// MARK: - Worth knowing

extension RunaModel {
    /// Up to two things worth knowing, for the home screen (iPhone and Mac). Not "when
    /// to do" a to-do: there the card suggests one time and each to-do row says where
    /// it fits, so a third set of times for the same to-do only competes with them.
    /// Those stay on Week, where you plan.
    var homeInsights: [Insight] {
        Array(insights.filter { $0.kind != .todoBestTime }.prefix(2))
    }
}

// MARK: - Coming up

/// What's still to come today (tomorrow's events, from your evening hour) as a card you
/// can open. It
/// shows the next three events, each with how hard you've said it is (tap to say; it
/// counts that way straight away, for every event with that title), so it stays the
/// same size on a full day. The header and "See the day" open the day sheet
/// (`DayPeek`): a summary, every event, your focus blocks to finish or free up, and the
/// free time to plan into. Private appointments show as "Private" and are never asked about.
struct ScheduleView: View {
    let model: RunaModel
    @State private var peek: PeekDay?
    /// Events shown on the card. The rest are in the day sheet, so a full day doesn't
    /// make the card grow down the screen.
    private let shown = 3

    var body: some View {
        let upcoming = model.upcomingEvents
        let day = upcoming.day
        // Today's open time is the big number on the day graphic at the top; said a third
        // time here it was noise (Dec 17). Tomorrow's (from the evening) isn't shown
        // anywhere else, so it stays.
        let free = Calendar.current.isDate(day, inSameDayAs: model.now)
            ? 0 : model.freeStretches(on: day).reduce(0.0) { $0 + $1.duration }
        VStack(alignment: .leading, spacing: 0) {
            Button { open(day) } label: {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Theme.label(upcoming.title)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: Space.s)
                        Text(summary(count: upcoming.items.count, free: free))
                            .font(Theme.mono(.caption2))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.accentText)
                    }
                    VStack(alignment: .leading, spacing: Space.xs) {
                        HStack {
                            Theme.label(upcoming.title)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accentText)
                        }
                        Text(summary(count: upcoming.items.count, free: free))
                            .font(Theme.mono(.caption2))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(.bottom, Space.s)
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(upcoming.title), \(summary(count: upcoming.items.count, free: free))")
            .accessibilityHint("Opens the day: every event, your focus blocks and the free time")

            if upcoming.items.isEmpty {
                Row { Text("Nothing else booked.").foregroundStyle(.secondary) }
            }
            ForEach(Array(upcoming.items.prefix(shown).enumerated()), id: \.offset) { _, item in
                Row { EventRow(model: model, item: item) }
            }

            Button { open(day) } label: {
                HStack(spacing: Space.s) {
                    Text(upcoming.items.count > shown ? "See all \(upcoming.items.count)" : "See the day")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Space.s)
                    Image(systemName: "arrow.right")
                }
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accentText)
                .padding(.top, Space.m)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }

            if !upcoming.items.isEmpty && model.settings.moreDetail {
                // Standing instructions made the card busy (testers, Dec 15); with More
                // detail on, the part you can't see (long-press) is still said.
                Text("Long-press an event to set how hard it is, hide it, or mark it private or as a deadline.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.xs)
            }
        }
        .cardFrame()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
    }

    private func open(_ day: Date) {
        Haptic.choice.play()
        peek = PeekDay(day: day)
    }

    /// "4 events · 2h free"
    private func summary(count: Int, free: TimeInterval) -> String {
        let events = count == 0 ? "No events" : "\(count) event\(count == 1 ? "" : "s")"
        return free >= 30 * 60 ? events + " · " + Insights.hours(free / 3600) + " free" : events
    }
}

struct EventRow: View {
    let model: RunaModel
    let item: CalendarItem
    /// In the day sheet: how hard each event is, set or not. On the home screen only
    /// once you've said (or with More detail), so the list isn't a column of questions;
    /// Runa asks about the one that matters (`WorthAsking`), and long-press sets any.
    var detailed = false

    var body: some View {
        let calendar = Calendar.current
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text(Formats.time(item.start, calendar: calendar))
                .font(Theme.mono(.footnote))
                .foregroundStyle(.secondary)
                .frame(minWidth: 48, alignment: .leading)
            Text(item.isPrivate ? "Private" : item.title)
                .foregroundStyle(item.isPrivate ? HierarchicalShapeStyle.secondary : HierarchicalShapeStyle.primary)
                .lineLimit(1)
                .truncationMode(.tail)
            EventMark(model: model, item: item)
            Spacer(minLength: Space.s)
            if !item.isPrivate && (detailed || model.settings.moreDetail || model.eventDifficulty[item.kindKey] != nil) {
                DifficultyMenu(current: model.eventDifficulty[item.kindKey]) { choice in
                    Haptic.choice.play()
                    model.setDifficulty(choice, for: item)
                }
            }
        }
        .accessibilityElement(children: .contain)
        // Fix what Runa got wrong, by hand: works on every phone, with or without
        // Apple Intelligence, and applies to every event with this name.
        .contextMenu { EventActions(model: model, item: item) }
    }
}

/// What you can do about an event or one of Runa's blocks: from a long press, or a tap on
/// it in Today's list.
struct EventActions: View {
    let model: RunaModel
    let item: CalendarItem

    var body: some View {
        let intelligence = model.intelligence
        let service = model.calendarService
        if item.title.hasPrefix("Focus · ") {
            // Runa's own block: finish the to-do, or give the time back.
            let name = String(item.title.dropFirst("Focus · ".count))
            if let todo = model.todos.first(where: { $0.name == name && !$0.done }) {
                Button("Done", systemImage: "checkmark") { Haptic.success.play(); model.toggleDone(todo) }
            }
            Button("Take off calendar", systemImage: "calendar.badge.minus", role: .destructive) {
                Haptic.soft.play()
                model.freeUp(FreeUp(title: item.title, start: item.start))
            }
        } else {
            Button("Not relevant: hide it", systemImage: "eye.slash") { Haptic.firm.play(); model.hideEvent(item) }
            if item.isPrivate {
                Button("Not private: show it", systemImage: "eye") { Haptic.firm.play(); intelligence.setPrivate(item, false, in: service) }
            } else {
                Menu("How hard") {
                    ForEach(Todo.Difficulty.allCases, id: \.self) { level in
                        Button(level.label.capitalized) { Haptic.choice.play(); model.setDifficulty(level, for: item) }
                    }
                }
                Button("Mark private", systemImage: "lock") { Haptic.firm.play(); intelligence.setPrivate(item, true, in: service) }
                if item.looksLikeDeadline {
                    Button("Not a deadline", systemImage: "flag.slash") { Haptic.firm.play(); intelligence.setDeadline(item, false, in: service) }
                } else {
                    Button("Mark as a deadline", systemImage: "flag") { Haptic.firm.play(); intelligence.setDeadline(item, true, in: service) }
                }
            }
        }
    }
}

/// ✦ where the model made the call about an event (with a way to correct it), or a flag on
/// a deadline.
struct EventMark: View {
    let model: RunaModel
    let item: CalendarItem

    var body: some View {
        // ✦ only where the model, not you or the word lists, made the call.
        if item.isPrivate && model.intelligence.modelMadePrivate(item, in: model.calendarService) {
            ModelMark(explanation: ModelMark.privateEvent(item.title),
                      correction: ("Not private: show it", { model.intelligence.correct(item, notPrivate: true, in: model.calendarService) }))
        } else if item.looksLikeDeadline && model.intelligence.modelMadeDeadline(item, in: model.calendarService) {
            ModelMark(explanation: ModelMark.deadline(item.title),
                      correction: ("Not a deadline", { model.intelligence.correct(item, notDeadline: true, in: model.calendarService) }))
        } else if item.looksLikeDeadline {
            // It said DUE, on an exam too.
            RunaIcon(.deadline, size: 15)
                .foregroundStyle(Theme.accentText)
                .accessibilityElement()
                .accessibilityLabel("Deadline")
        }
    }
}

/// "easy / medium / hard", or "how hard?" when you haven't said.
private struct DifficultyMenu: View {
    let current: Todo.Difficulty?
    let choose: (Todo.Difficulty?) -> Void

    var body: some View {
        Menu {
            ForEach(Todo.Difficulty.allCases, id: \.self) { level in
                Button(level.label.capitalized) { choose(level) }
            }
            if current != nil {
                Divider()
                Button("Clear") { choose(nil) }
            }
        } label: {
            Text(current?.label ?? "how hard?")
                .font(Theme.mono(.caption))
                .foregroundStyle(current == .hard ? Theme.accentText : (current == nil ? Theme.muted : Theme.text))
                .padding(.horizontal, Space.s + 2)
                .padding(.vertical, Space.xs)
                .overlay(ControlShape().strokeBorder(Theme.muted.opacity(current == nil ? 0.35 : 0.7), lineWidth: 1))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(current.map { "Difficulty: \($0.label). Change" } ?? "Set how hard this is")
    }
}

// MARK: - To-dos

/// What you need to do that isn't on the calendar. One line to add ("essay due fri,
/// hard"), grouped by when it's due, and each row says how heavy it is and whether it
/// has a time yet. A to-do with a time is far more likely to get done than one without
/// (Gollwitzer, 1999), so "planned" is the state every row is quietly working toward.
struct TodoListView: View {
    let model: RunaModel
    /// When set (on iPhone Home), shows only the tightest items to keep Home calm, with a
    /// clean jump to Week → To-dos for the full list.
    var homeLimit: Int? = nil
    var onSeeAll: (() -> Void)? = nil
    @State private var showDone = false

    var body: some View {
        let open = model.todos.filter { !$0.done }
        let done = model.todos.filter(\.done)
        let sortedOpen = open.enumerated().sorted { a, b in
            switch (model.todoSlack[a.element.id], model.todoSlack[b.element.id]) {
            case let (x?, y?): return x != y ? x < y : a.offset < b.offset
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a.offset < b.offset
            }
        }.map(\.element)
        let groups = TodoGroups(open, now: model.now, slack: model.todoSlack)
        // One to-do drawn to the eye, not one per row (`TodoLoad.mostPressing`).
        let pressing = TodoLoad.mostPressing(open, slack: model.todoSlack, now: model.now, calendar: .current)
        // One card with hairline rows, not a card per to-do (Dec 18 spacing pass): a
        // stack of separate tiles read as many things competing, and as Structured's
        // look rather than Runa's. The rows still answer to a tap, a hold and the circle.
        VStack(alignment: .leading, spacing: Space.s) {
            if !open.isEmpty {
                TipView(HoldTodoTip()).runaTip()
            }
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: "To-dos", trailing: open.isEmpty ? nil : "\(open.count) open · \(Insights.hours(open.reduce(0) { $0 + $1.plannedMinutes } / 60))",
                              send: SharedList.text(open, calendar: .current))
                #if os(macOS)
                QuickAddField(model: model)
                #else
                if open.isEmpty && done.isEmpty {
                    Text("Nothing yet. Tap the mic below to say a to-do or a list. You can type there too.")
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, Space.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .hairlineAbove()
                }
                #endif
                if let homeLimit {
                    ForEach(sortedOpen.prefix(homeLimit)) { todo in
                        TodoCard(model: model, todo: todo, highlighted: todo.id == pressing)
                            .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                    }
                    if sortedOpen.count > homeLimit, let onSeeAll {
                        Button(action: onSeeAll) {
                            HStack {
                                Text("See all \(sortedOpen.count) to-dos in Week")
                                    .font(Theme.sans(.subheadline, .medium))
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(Theme.accentText)
                            .frame(minHeight: Metrics.target)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.top, Space.xs)
                        .hairlineAbove()
                    }
                } else {
                    ForEach(groups.sections) { section in
                        // Within a group, least slack first: what's tightest comes first.
                        Theme.label(section.title)
                            .padding(.top, Space.m)
                            .padding(.bottom, Space.xs)
                        ForEach(section.todos) { todo in
                            TodoCard(model: model, todo: todo, highlighted: todo.id == pressing)
                                .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                        }
                    }
                }
                if !done.isEmpty {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { showDone.toggle() }
                    } label: {
                        Text("\(done.count) done today \(showDone ? "▾" : "▸")")
                            .font(Theme.mono(.caption))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hairlineAbove()
                    if showDone {
                        ForEach(done) { todo in TodoCard(model: model, todo: todo) }
                    }
                }
            }
            .cardFrame()
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: model.todos)
    }
}

/// Due soon (overdue, today, tomorrow), this week, later (and undated).
private struct TodoGroups {
    struct Section: Identifiable {
        let title: String
        let todos: [Todo]
        var id: String { title }
    }

    let sections: [Section]

    init(_ todos: [Todo], now: Date, slack: [UUID: Double] = [:]) {
        let calendar = Calendar.current
        // Least slack first (no slack known: after, in their usual order).
        let todos = todos.enumerated().sorted { a, b in
            switch (slack[a.element.id], slack[b.element.id]) {
            case let (x?, y?): return x != y ? x < y : a.offset < b.offset
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a.offset < b.offset
            }
        }.map(\.element)
        let today = calendar.startOfDay(for: now)
        func gap(_ todo: Todo) -> Int? {
            todo.due.map { calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: $0)).day ?? 0 }
        }
        let soon = todos.filter { (gap($0) ?? 99) <= 1 }
        let week = todos.filter { (2...6).contains(gap($0) ?? 99) }
        let later = todos.filter { (gap($0) ?? 99) >= 7 }
        sections = [Section(title: "DUE SOON", todos: soon), Section(title: "THIS WEEK", todos: week), Section(title: "LATER", todos: later)]
            .filter { !$0.todos.isEmpty }
    }
}

/// A to-do as a row in the To-dos card, read left to right like a line in a timetable:
/// when it's due, the name (with how heavy it is and its time, if it has one), a hairline
/// leader, and the circle to tick it off.
///
/// Identity pass, Dec 18: the circle moved from the left to the end of the line. A
/// checkbox column down the left edge is the look of every to-do app, and it put the
/// date, the thing Runa plans around, last. The date column comes first now, and the
/// tick sits at the right edge, where a right thumb reaches it (Hoober, 2013), with a
/// 44pt target instead of the old 22pt one. Rows are split by space, not rules, so the
/// leaders are the only lines.
struct TodoCard: View {
    let model: RunaModel
    let todo: Todo
    /// The iPhone's lists: the name, the day under it, and the tick. How hard it is and
    /// where it would fit are one tap away in the editor (Dec 21).
    ///
    /// The day sat in the column where events have their time until Dec 22, so "Tomorrow"
    /// next to "Read chapter 4" read as when you'd do it, not by when (owner: "it just
    /// doesn't feel right where it's at… maybe we can put it below"). One place now means
    /// one thing: on the left is when something happens.
    var quiet = false
    /// Off where the heading already says the day: a day's own page, Week's "Today".
    var saysDay = true
    /// Week's to-dos: Runa's time for it under the name, one tap to put it on the calendar.
    var planning = false
    /// The one most pressing to-do: its date outlined in the accent. Every other date is
    /// plain text (owner's call, Dec 18).
    var highlighted = false
    @State private var editing = false
    /// Opened with Rename: the editor starts in the name field, keyboard up.
    @State private var renaming = false
    /// The date column: wide enough for "Tomorrow", growing with the text size.
    @ScaledMetric(relativeTo: .caption) private var dateColumn: CGFloat = 74
    /// The tick in motion: the line runs from the name into the circle before it fills.
    @State private var closing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let calendar = Calendar.current
        HStack(alignment: quiet ? .center : .firstTextBaseline, spacing: Space.s) {
            if !quiet {
                // The date's text lines up with the card's edge; the one outline sits cleanly inside.
                dateCell(calendar)
                    .frame(minWidth: dateColumn, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: quiet ? 5 : 3) {
                Text(todo.name)
                    .font(Theme.sans(.body, .medium))
                    .strikethrough(todo.done, color: Theme.muted)
                    .foregroundStyle(todo.done ? HierarchicalShapeStyle.secondary : HierarchicalShapeStyle.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityValue("\(todo.difficulty.label), \(todo.size.label)")
                if quiet { dayLine(calendar) }
                if !todo.done { GroceryLine(model: model, name: todo.name) }
                // The bars say how hard; the words only with More detail (testers found
                // the list busy, Dec 15). VoiceOver always hears them.
                HStack(spacing: Space.s) {
                    if !quiet || model.settings.moreDetail { WeightMark(difficulty: todo.difficulty) }
                    // A date that went by is said here, under the name, so "New date" in
                    // the date column stays short.
                    if !quiet, let dueDate = todo.due, !todo.done, TodoLoad.isPastDue(dueDate, now: model.now, calendar: calendar) {
                        Text(TodoLoad.dueLabel(dueDate, now: model.now, calendar: calendar))
                            .font(Theme.sans(.caption))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                    if model.settings.moreDetail {
                        Text("\(todo.difficulty.label) · \(todo.size.label)")
                            .font(Theme.mono(.caption2))
                            .foregroundStyle(.secondary)
                    }
                    if !todo.done, !planning, !quiet || model.settings.moreDetail { PlanStatus(model: model, todo: todo) }
                }
                if planning, !todo.done { PlanTap(model: model, todo: todo) }
            }
            .layoutPriority(1)

            // The leader: a hairline from the name to the circle, on the name's line.
            // Ticking off runs it in the accent from the name into the circle, and the
            // circle fills as the line arrives: the loop closes (`close()`).
            Rectangle()
                .fill(quiet ? .clear : Theme.muted.opacity(0.3))
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Theme.accent.opacity(todo.done && !closing ? (quiet ? 0 : 0.45) : 1))
                        .scaleEffect(x: closing || todo.done ? 1 : 0, anchor: .leading)
                }
                .frame(minWidth: Space.m, maxWidth: .infinity)
                .frame(height: closing ? 1.5 : 1)
                .alignmentGuide(.firstTextBaseline) { d in d.height + 5 }
                .accessibilityHidden(true)

            Button {
                close()
            } label: {
                // A circle, in every look.
                ZStack {
                    ControlShape.tick.strokeBorder(todo.done || closing ? Theme.accent : Theme.muted.opacity(0.7), lineWidth: 1.2 * Theme.lineScale)
                    if todo.done {
                        ControlShape.tick.fill(Theme.accent).padding(4)
                    }
                }
                .frame(width: 22, height: 22)
                .frame(width: Metrics.target, height: Metrics.target)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.vertical, -(Metrics.target - 22) / 2)
            .padding(.trailing, -(Metrics.target - 22) / 2)
            .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 6 }
            .accessibilityLabel(todo.done ? "Mark \(todo.name) not done" : "Mark \(todo.name) done")
        }
        .padding(.vertical, Space.s + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(todo.done ? 0.6 : 1)
        .contentShape(Rectangle())
        #if os(iOS)
        // Tap anywhere but the circle to change it. Long-press still has the quick actions.
        .onTapGesture { renaming = false; editing = true }
        .sheet(isPresented: $editing) { TodoEditor(model: model, todo: todo, focusName: renaming) }
        .accessibilityAction(named: "Edit") { renaming = false; editing = true }
        #if DEBUG && targetEnvironment(simulator)
        .task { if DebugTour.argument("editor") == todo.name || DebugTour.argument("time") == todo.name { editing = true } }
        // `-RunaOpen close:<name>`: ticks this one off after 3 s, to record the motion.
        .task {
            if DebugTour.argument("close") == todo.name {
                try? await Task.sleep(for: .seconds(3))
                close()
            }
        }
        #endif
        #endif
        .contextMenu {
            if !todo.done, model.plannedTodos[todo.name] == nil, let time = model.todoTimes[todo.id] {
                Button("Plan it \(PlanTap.when(time.start, now: model.now))", systemImage: "calendar.badge.plus") {
                    Haptic.success.play(); model.planTodo(todo)
                }
            }
            if !todo.done, model.plannedTodos[todo.name] != nil {
                let options = model.pushOptions(for: todo)
                if !options.isEmpty {
                    Menu("Push to…") {
                        ForEach(Array(options), id: \.start) { slot in
                            Button(PushTimes.label(slot.start, now: model.now)) {
                                Haptic.success.play(); model.push(todo, to: slot)
                            }
                        }
                    }
                }
            }
            #if os(iOS)
            Button("Rename", systemImage: "pencil") { HoldTodoTip().invalidate(reason: .actionPerformed); renaming = true; editing = true }
            #endif
            ShareLink(item: SharedList.line(todo, calendar: .current), preview: SharePreview(todo.name)) {
                Label("Send…", systemImage: "square.and.arrow.up")
            }
            if !todo.done, let planned = model.plannedTodos[todo.name] {
                Button("Take off calendar", systemImage: "calendar.badge.minus") {
                    HoldTodoTip().invalidate(reason: .actionPerformed)
                    model.freeUp(FreeUp(title: Todo.blockTitle(for: todo.name), start: planned))
                }
            }
            Button("Delete", systemImage: "trash", role: .destructive) { HoldTodoTip().invalidate(reason: .actionPerformed); model.deleteTodo(todo) }
        }
        .accessibilityElement(children: .contain)
    }
}

extension TodoCard {
    /// Ticking off, Runa's way: the leader runs from the name into the circle (a quarter
    /// of a second), then the circle fills with the haptic, as the line arrives. It acts
    /// out what finishing does in Runa, closing a loop (Masicampo & Baumeister, 2011),
    /// instead of a checkbox pop, and the motion leads the eye to where the row's state
    /// changed. Reopening a done to-do, and Reduce Motion, skip the run.
    fileprivate func close() {
        guard !closing else { return }
        if todo.done || reduceMotion {
            Haptic.success.play()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { model.toggleDone(todo) }
            return
        }
        withAnimation(.easeIn(duration: 0.24)) { closing = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            Haptic.success.play()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { model.toggleDone(todo) }
            closing = false
        }
    }

    /// Under the name: "By tomorrow", "Today". One that went by says from when, and offers a
    /// new date. No date, nothing to say; and once Week shows when you'll do it, that's
    /// the time that matters.
    @ViewBuilder
    fileprivate func dayLine(_ calendar: Calendar) -> some View {
        if let dueDate = todo.due, !todo.done,
           TodoLoad.isPastDue(dueDate, now: model.now, calendar: calendar) || (saysDay && !(planning && model.plannedTodos[todo.name] != nil)) {
            if TodoLoad.isPastDue(dueDate, now: model.now, calendar: calendar) {
                HStack(spacing: Space.s) {
                    Text(TodoLoad.dueLabel(dueDate, now: model.now, calendar: calendar))
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                    dateCell(calendar)
                }
            } else {
                // A clock on the soonest one only: a second sign besides the colour (WCAG
                // 1.4.1), and on every row it would say nothing.
                HStack(spacing: Space.xs + 2) {
                    if highlighted { RunaIcon(.clock, size: 16, strength: 0.9) }
                    Text(TodoLoad.duePhrase(dueDate, now: model.now, calendar: calendar).capitalizedFirst)
                        .font(Theme.sans(.subheadline, highlighted ? .medium : .regular))
                }
                .foregroundStyle(highlighted ? Theme.soon : Theme.muted)
            }
        }
    }

    /// When it's due, plainly ("Today", "Fri"); for one that went by, "New date", which
    /// opens the choices. No date: a dash, so the column holds its line.
    @ViewBuilder
    fileprivate func dateCell(_ calendar: Calendar) -> some View {
        if let dueDate = todo.due, !todo.done {
            // The date, said plainly: no "Tight", no "Overdue" (owner's call, Dec 18).
            // The list is already ordered tightest first, and only the most pressing
            // one is outlined.
            let label = TodoLoad.dueLabel(dueDate, now: model.now, calendar: calendar)
            if TodoLoad.isPastDue(dueDate, now: model.now, calendar: calendar) {
                Menu {
                    Section("New date") {
                        Button("Today") { redate(model.now) }
                        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: model.now) {
                            Button("Tomorrow") { redate(tomorrow) }
                        }
                        if let week = calendar.date(byAdding: .day, value: 7, to: model.now) {
                            Button("In a week") { redate(week) }
                        }
                        #if os(iOS)
                        Button("Pick a day…") { renaming = false; editing = true }
                        #endif
                        Button("No date") { redate(nil) }
                    }
                } label: {
                    DueBadge(text: "New date", highlighted: highlighted, actionColour: true, quiet: quiet)
                }
                .menuIndicator(.hidden)
                #if os(macOS)
                .menuStyle(.borderlessButton)
                #endif
                .fixedSize()
                .accessibilityLabel("\(label). Pick a new date")
            } else {
                DueBadge(text: label, highlighted: highlighted, quiet: quiet)
                    .accessibilityLabel(TodoLoad.duePhrase(dueDate, now: model.now, calendar: calendar))
            }
        } else {
            DueBadge(text: todo.done ? "Done" : "–", highlighted: false)
                .accessibilityHidden(true)
        }
    }

    fileprivate func redate(_ day: Date?) {
        Haptic.success.play()
        model.redate(todo, to: day)
    }
}

/// A to-do's date ("Today", "Fri") or, for one that went by, "New date". Outlined in the accent only
/// on the most pressing to-do; plain text everywhere else, so a list isn't a column of
/// alarms.
private struct DueBadge: View {
    let text: String
    let highlighted: Bool
    /// "New date": something to tap, so always in the accent.
    var actionColour = false
    /// No outline: it sits in the line under the name.
    var quiet = false

    var body: some View {
        Text(text)
            .foregroundStyle(highlighted || actionColour ? Theme.accentText : Theme.muted)
        .font(Theme.sans(quiet ? .subheadline : .caption, .medium))
        .padding(.horizontal, quiet ? 0 : Space.s)
        .padding(.vertical, 3)
        .overlay(ControlShape().strokeBorder(highlighted && !quiet ? Theme.accent : .clear, lineWidth: 1))
        .contentShape(Rectangle())
        .fixedSize()
    }
}

/// Three small bars, filled to how hard it is: weight you can see without reading.
private struct WeightMark: View {
    let difficulty: Todo.Difficulty

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(1...3, id: \.self) { level in
                RoundedRectangle(cornerRadius: 1)
                    .fill(level <= difficulty.rawValue ? (difficulty == .hard ? Theme.accent : Theme.text.opacity(0.75)) : Theme.muted.opacity(0.3))
                    .frame(width: 2.5, height: CGFloat(4 + level * 2))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Runa's time for a to-do as one button that says exactly what it does: "Plan Thu, 5:30 PM".
/// Once it's on the calendar, when; with no time to offer, why.
///
/// It was a line of text ("fits Thu 5:30 PM"), a "Pick…" that looked cut off and a solid
/// "Plan" on every row, so a list of four had nine things to press and none stood out
/// (Dec 22). Another time is a tap on the row, like everything else about a to-do.
struct PlanTap: View {
    let model: RunaModel
    let todo: Todo

    /// "today, 7 PM", "Thu, 5:30 PM".
    static func when(_ date: Date, now: Date) -> String {
        let calendar = Calendar.current
        return "\(TodoLoad.dayText(date, now: now, calendar: calendar)), \(Formats.time(date, calendar: calendar))"
    }

    var body: some View {
        if let start = model.plannedTodos[todo.name] {
            Label { Text(Self.when(start, now: model.now).capitalizedFirst) } icon: { RunaIcon(.calendar, size: 17) }
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.accentText)
                .accessibilityLabel("On your calendar \(Self.when(start, now: model.now))")
        } else if let time = model.todoTimes[todo.id] {
            Button {
                Haptic.success.play()
                withAnimation(.snappy) { model.planTodo(todo) }
            } label: { Self.face("Plan \(Self.when(time.start, now: model.now))") }
            .buttonStyle(.press)
            .padding(.vertical, -4)
            .accessibilityLabel("Plan \(todo.name) \(Self.when(time.start, now: model.now))")
        } else if model.week != nil {
            Text(Self.noRoom(for: todo, now: model.now))
                .font(Theme.sans(.footnote))
                .foregroundStyle(Theme.muted)
        }
    }

    /// The button's look: a quiet wash of the accent, so a list of them doesn't shout.
    static func face(_ title: String) -> some View {
        Text(title)
            .font(Theme.sans(.footnote, .semibold))
            .foregroundStyle(Theme.accentText)
            .padding(.horizontal, Space.m)
            .frame(minHeight: 32)
            .background(Capsule().fill(Theme.accentFill.opacity(0.12)))
            // A full 44 pt to press without making the row taller.
            .padding(.vertical, 6)
            .contentShape(Rectangle())
    }

    /// Why there's no time to offer, for where `Insights.slots` looked: the week (no due
    /// date), today (due today or past due), or the days before it's due.
    static func noRoom(for todo: Todo, now: Date) -> String {
        if OpenHours.needed(for: todo.name) != nil { return "Likely closed whenever you're free." }
        guard let due = todo.due else { return "Not enough free time this week." }
        let calendar = Calendar.current
        return calendar.startOfDay(for: due) > calendar.startOfDay(for: now)
            ? "Not enough free time before then."
            : "Not enough free time left today."
    }
}

/// "● Tue 14:00" when it's on the calendar; "fits Tue 14:00" when Runa found a time.
private struct PlanStatus: View {
    let model: RunaModel
    let todo: Todo

    var body: some View {
        let calendar = Calendar.current
        if let start = model.plannedTodos[todo.name] {
            Text("● \(TodoLoad.dayText(start, now: model.now, calendar: calendar).capitalizedFirst) \(Formats.time(start, calendar: calendar))")
                .font(Theme.mono(.caption2))
                .foregroundStyle(Theme.accentText)
                .accessibilityLabel("Planned \(TodoLoad.dayText(start, now: model.now, calendar: calendar)) at \(Formats.time(start, calendar: calendar))")
        } else if let start = model.todoTimes[todo.id]?.start {
            Text("fits \(TodoLoad.dayText(start, now: model.now, calendar: calendar)) \(Formats.time(start, calendar: calendar))")
                .font(Theme.mono(.caption2))
                .foregroundStyle(Theme.muted)
        }
    }
}

/// One line to add a to-do: "essay due fri, hard, big". Runa reads it (rules, plus the
/// on-device model where available) and shows what it understood as chips to confirm
/// or fix. The keyboard's mic makes this voice entry for free.
private struct QuickAddField: View {
    let model: RunaModel
    @State private var line = ""
    @State private var draft: QuickAdd?
    @State private var reading = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.s) {
                Text("+").font(Theme.mono(.body)).foregroundStyle(Theme.accentText)
                TextField("Add a to-do: fix the bike by fri, hard", text: $line)
                    .textFieldStyle(.plain)
                    .font(Theme.sans(.body))
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit(read)
                if reading {
                    ProgressView().controlSize(.small)
                } else if !line.isEmpty && draft == nil {
                    Button("Next", action: read)
                        .buttonStyle(.plain)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.accentText)
                }
            }
            .padding(.vertical, Space.m)
            .padding(.horizontal, Space.m + 2)
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(16), style: .continuous)
                .strokeBorder(focused ? Theme.accent : Theme.muted.opacity(0.35), lineWidth: 1))

            if let draft {
                ConfirmTodo(draft: draft) { confirmed in
                    if let confirmed, let difficulty = confirmed.difficulty {
                        Haptic.firm.play()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            model.addTodo(name: confirmed.name, difficulty: difficulty, size: confirmed.size ?? .usual(for: confirmed.name), due: confirmed.due)
                        }
                        line = ""
                    }
                    withAnimation(.easeOut(duration: 0.2)) { self.draft = nil }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private func read() {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !reading else { return }
        reading = true
        Task { @MainActor in
            let parsed = await model.intelligence.parse(text, now: Date())
            reading = false
            withAnimation(.easeOut(duration: 0.25)) {
                draft = parsed.name.isEmpty ? QuickAdd(name: text) : parsed
            }
        }
    }
}

/// What Runa understood, as chips to confirm or change. Difficulty must be chosen if
/// you didn't say it: it's never pre-filled (a default would nudge every answer).
private struct ConfirmTodo<Trailing: View>: View {
    @State var draft: QuickAdd
    var actionTitle = "Add"
    /// A card of its own when it sits in a list (the Mac's add field); plain in the
    /// editor sheet, which is already a surface, so it isn't a box inside a box.
    var framed = true
    /// Plan actions and the like, shown above Cancel and the button that finishes:
    /// people stop at the button that finishes the task, so below it they were missed.
    @ViewBuilder var trailing: () -> Trailing
    let done: (QuickAdd?) -> Void
    /// Start in the name field (Rename), keyboard up.
    var focusName = false
    @State private var picking = false
    @State private var showingDetails = false
    @FocusState private var nameFocused: Bool

    init(draft: QuickAdd, actionTitle: String = "Add", framed: Bool = true,
         done: @escaping (QuickAdd?) -> Void) where Trailing == EmptyView {
        self.init(draft: draft, actionTitle: actionTitle, framed: framed, trailing: { EmptyView() }, done: done)
    }

    init(draft: QuickAdd, actionTitle: String = "Add", framed: Bool = true, focusName: Bool = false,
         @ViewBuilder trailing: @escaping () -> Trailing, done: @escaping (QuickAdd?) -> Void) {
        _draft = State(initialValue: draft)
        self.actionTitle = actionTitle
        self.framed = framed
        self.focusName = focusName
        self.trailing = trailing
        self.done = done
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            // Looks like a field you can type in: a pencil while it isn't being edited,
            // and a line under it. Plain title text before Dec 17, so nobody could tell
            // the name could be changed here.
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: Space.s) {
                    TextField("Name", text: $draft.name)
                        .textFieldStyle(.plain)
                        .font(Theme.sans(.title3, .semibold))
                        .focused($nameFocused)
                        .submitLabel(.done)
                    if !nameFocused {
                        Image(systemName: "pencil")
                            .font(.callout.weight(.medium))
                            .foregroundStyle(Theme.muted)
                            .accessibilityHidden(true)
                    }
                }
                Rectangle()
                    .fill(nameFocused ? Theme.accent : Theme.text.opacity(0.15))
                    .frame(height: nameFocused ? 2 : 1)
            }
            .frame(minHeight: Metrics.target)
            .contentShape(Rectangle())
            .onTapGesture { nameFocused = true }
            .animation(.snappy(duration: 0.2), value: nameFocused)
            .task {
                guard focusName else { return }
                // After the sheet has slid up, so the keyboard doesn't fight it.
                try? await Task.sleep(for: .milliseconds(350))
                nameFocused = true
            }
            ChoiceRow(label: draft.difficulty == nil ? "How hard? (required)" : "How hard") {
                ForEach(Todo.Difficulty.allCases, id: \.self) { level in
                    Chip(title: level.label, selected: draft.difficulty == level) { draft.difficulty = level }
                }
            }
            DisclosureGroup(isExpanded: $showingDetails) {
                VStack(alignment: .leading, spacing: Space.m) {
                    ChoiceRow(label: "How big") {
                        ForEach(Todo.Size.allCases, id: \.self) { option in
                            Chip(title: option.label, selected: (draft.size ?? .usual(for: draft.name)) == option) { draft.size = option }
                        }
                    }
                    ChoiceRow(label: "By") {
                        Chip(title: "no date", selected: draft.due == nil && !picking) { draft.due = nil; picking = false }
                        Chip(title: "today", selected: isDay(0)) { draft.due = day(0); picking = false }
                        Chip(title: "tomorrow", selected: isDay(1)) { draft.due = day(1); picking = false }
                        Chip(title: pickedLabel, selected: picking || (draft.due != nil && !isDay(0) && !isDay(1))) {
                            picking = true
                            if draft.due == nil { draft.due = day(2) }
                        }
                    }
                    if picking {
                        DatePicker("By", selection: Binding(get: { draft.due ?? day(2) }, set: { draft.due = Calendar.current.startOfDay(for: $0) }),
                                   in: Date()..., displayedComponents: .date)
                            .font(Theme.sans(.callout))
                    }
                }
                .padding(.top, Space.s)
            } label: {
                HStack(spacing: Space.s) {
                    Text("Size & day")
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.text)
                    Spacer()
                    Text("\((draft.size ?? .usual(for: draft.name)).label) · \(dueSummary)")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(Theme.muted)
                }
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
            }
            .tint(Theme.accent)
            trailing()
            HStack {
                Button("Cancel") { done(nil) }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: Metrics.target)
                Spacer()
                PillButton(title: actionTitle) { done(draft) }
                    .disabled(!canAdd)
                    .opacity(canAdd ? 1 : 0.4)
            }
        }
        .padding(framed ? Space.l : 0)
        .background(RoundedRectangle(cornerRadius: Theme.corner(18), style: .continuous).fill(Theme.wash(framed ? 0.05 : 0)))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner(18), style: .continuous).strokeBorder(Theme.text.opacity(framed ? 0.12 : 0), lineWidth: 1))
    }

    private var dueSummary: String {
        guard let due = draft.due else { return "no date" }
        return TodoLoad.dayText(due, now: Date(), calendar: .current)
    }

    private var canAdd: Bool {
        draft.difficulty != nil && !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var pickedLabel: String {
        guard let due = draft.due, !isDay(0), !isDay(1) else { return "pick a day" }
        return TodoLoad.dayText(due, now: Date(), calendar: .current)
    }

    private func day(_ offset: Int) -> Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: Date())) ?? Date()
    }

    private func isDay(_ offset: Int) -> Bool {
        guard let due = draft.due else { return false }
        return Calendar.current.isDate(due, inSameDayAs: day(offset))
    }
}

#if os(iOS)
/// Changing a to-do: the same fields as adding, plus plan and delete. A sheet you can
/// swipe away; nothing changes unless you tap Save.
struct TodoEditor: View {
    let model: RunaModel
    let todo: Todo
    /// Opened with Rename from the long-press menu.
    var focusName = false
    @Environment(\.dismiss) private var dismiss
    /// Planning it (or moving it) to a time you pick.
    @State private var choosing = false

    var body: some View {
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                ConfirmTodo(draft: QuickAdd(name: todo.name, difficulty: todo.difficulty, size: todo.size, due: todo.due),
                            actionTitle: "Save", framed: false, focusName: focusName, trailing: {
                    // Planned, but the time no longer suits: Runa offers the next free
                    // times and moves the block in one tap.
                    if !todo.done, let start = model.plannedTodos[todo.name] {
                        let options = model.pushOptions(for: todo)
                        ChoiceRow(label: "Planned \(PushTimes.label(start, now: model.now)) · push to") {
                            if options.isEmpty {
                                Text("No other free time before then")
                                    .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                            }
                            ForEach(Array(options), id: \.start) { slot in
                                Chip(title: PushTimes.label(slot.start, now: model.now), selected: false) {
                                    Haptic.success.play()
                                    model.push(todo, to: slot)
                                    dismiss()
                                }
                            }
                        }
                    }
                    // Runa's time first, said in full ("the suggested time" asked you to say yes
                    // to something you couldn't see; Dec 22), then your own, to the minute.
                    if !todo.done {
                        HStack(spacing: Space.l) {
                            if model.plannedTodos[todo.name] == nil, let time = model.todoTimes[todo.id] {
                                Button {
                                    Haptic.success.play()
                                    model.planTodo(todo)
                                    dismiss()
                                } label: { PlanTap.face("Plan \(PlanTap.when(time.start, now: model.now))") }
                                    .buttonStyle(.press)
                            }
                            Button(model.plannedTodos[todo.name] != nil ? "Move it to a time I pick…"
                                   : model.todoTimes[todo.id] == nil ? "Pick a time…" : "Another time…") {
                                Haptic.choice.play()
                                choosing = true
                            }
                            .buttonStyle(.press)
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.accentText)
                            .frame(minHeight: Metrics.target)
                        }
                    }
                }) { edited in
                    if let edited, let difficulty = edited.difficulty {
                        Haptic.success.play()
                        var changed = todo
                        changed.name = edited.name
                        changed.difficulty = difficulty
                        changed.size = edited.size ?? todo.size
                        changed.due = edited.due
                        model.updateTodo(changed)
                    }
                    dismiss()
                }
                // Apart from Save, under a line and on the other side (Dec 17 UX pass):
                // it sat right under Save, the button a thumb reaches for. No "are you
                // sure?": the receipt after deleting has Undo.
                Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1)
                    .padding(.top, Space.l)
                Button("Delete to-do", systemImage: "trash", role: .destructive) {
                    model.deleteTodo(todo)
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                .font(Theme.sans(.subheadline, .medium))
                .frame(minHeight: Metrics.target)
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.l)
        }
        .runaSurface()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        #if DEBUG && targetEnvironment(simulator)
        .task {
            guard DebugTour.argument("time") == todo.name else { return }
            try? await Task.sleep(for: .seconds(1))
            choosing = true
        }
        #endif
        .sheet(isPresented: $choosing) {
            let planned = model.plannedTodos[todo.name]
            PickTimeSheet(model: model, choices: [todo], chosen: todo,
                          suggested: planned ?? model.todoTimes[todo.id]?.start, day: planned ?? model.now,
                          moving: planned == nil ? nil : Todo.blockTitle(for: todo.name),
                          confirmTitle: planned == nil ? "Put it on my calendar" : "Move it here") { _, interval in
                if planned == nil {
                    _ = model.place(todo, at: interval)
                } else {
                    model.push(todo, to: interval)
                }
            }
        }
    }
}
#endif

private struct ChoiceRow<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs + 2) {
            Theme.label(label)
            WrapRow { content }
        }
    }
}

// MARK: - Notes

/// Sync and error notes, quietly at the bottom.
struct StatusNotes: View {
    let model: RunaModel

    var body: some View {
        if let note = model.syncNote {
            Text(note).font(Theme.sans(.caption)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let error = model.lastError {
            Text(error).font(Theme.sans(.caption)).foregroundStyle(Theme.accentText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// "Push to" times, said the way the rest of the app says them: "Today 4 PM",
/// "Thu 9:30 AM".
enum PushTimes {
    static func label(_ start: Date, now: Date) -> String {
        let calendar = Calendar.current
        let day = calendar.isDate(start, inSameDayAs: now) ? "Today"
            : calendar.isDateInTomorrow(start) ? "Tomorrow"
            : start.formatted(.dateTime.weekday(.abbreviated))
        return "\(day) \(Formats.time(start, calendar: calendar))"
    }
}
