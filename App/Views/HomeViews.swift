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
                Text(title).font(Theme.said(.headline)).accessibilityAddTraits(.isHeader)
            } else {
                Theme.label(title)
            }
            Spacer()
            if let trailing {
                // Counts roll to their new value ("3 open" → "4 open") so you see what
                // an add or a check-off changed.
                Text(trailing).font(Theme.sans(.footnote)).foregroundStyle(Theme.muted)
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
                .buttonStyle(.press)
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
/// shows the next three events, so it stays the same size on a full day. The header and "See the day" open the day sheet
/// (`DayPeek`): a summary, every event, your focus blocks to finish or free up, and the
/// free time to plan into. Every event has its name.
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
            .buttonStyle(.press)
            .accessibilityLabel("\(upcoming.title), \(summary(count: upcoming.items.count, free: free))")
            .accessibilityHint("Opens the day: your events, what you planned and your free time")

            if upcoming.items.isEmpty {
                Row { Text("Nothing else booked.").foregroundStyle(Theme.muted) }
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
            .buttonStyle(.press)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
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
    /// Closes the sheet it's on, for what opens a page of its own.
    var leave: (() -> Void)? = nil

    var body: some View {
        let calendar = Calendar.current
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text(Formats.time(item.start, calendar: calendar))
                .font(Theme.mono(.footnote))
                .foregroundStyle(Theme.muted)
                .frame(minWidth: 48, alignment: .leading)
            Text(item.title)
                .lineLimit(1)
                .truncationMode(.tail)
            EventMark(model: model, item: item)
            Spacer(minLength: Space.s)
        }
        .accessibilityElement(children: .contain)
        // Fix what Runa got wrong, by hand: works on every phone, with or without
        // Apple Intelligence, and applies to every event with this name.
        .contextMenu { EventActions(model: model, item: item, leave: leave) }
    }
}

/// What you can do about an event or one of Runa's blocks: from a long press, or a tap on
/// it in Today's list.
struct EventActions: View {
    let model: RunaModel
    let item: CalendarItem
    var leave: (() -> Void)? = nil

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
            #if os(iOS)
            if model.canGetReady(for: item) {
                Button("Get ready for this", systemImage: "checklist") {
                    Haptic.choice.play()
                    guard let leave else { return model.openRunway(for: item) }
                    leave()
                    Task { @MainActor in
                        // Once that sheet is down: iOS shows one at a time.
                        try? await Task.sleep(for: .milliseconds(500))
                        model.openRunway(for: item)
                    }
                }
            }
            #endif
            Button("Hide events with this name", systemImage: "eye.slash") { Haptic.firm.play(); model.hideEvent(item) }
            if item.isMedicine {
                // It takes no time on the day, so a wrong guess has to be fixable.
                Button("Not medicine", systemImage: "clock") { Haptic.firm.play(); intelligence.setPrivate(item, false, in: service) }
            } else {
                if item.looksLikeDeadline {
                    Button("Not a deadline", systemImage: "flag.slash") { Haptic.firm.play(); intelligence.setDeadline(item, false, in: service) }
                } else {
                    Button("Mark as a deadline", systemImage: "flag") { Haptic.firm.play(); intelligence.setDeadline(item, true, in: service) }
                }
                // Only where something can leave the phone at all.
                if model.outside.isReady || model.outside.isHelping {
                    if item.isPrivate {
                        Button("Let Gemini see this", systemImage: "sparkles") { Haptic.firm.play(); intelligence.setPrivate(item, false, in: service) }
                    } else {
                        Button("Don't send to Gemini", systemImage: "lock") { Haptic.firm.play(); intelligence.setPrivate(item, true, in: service) }
                    }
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
        if item.looksLikeDeadline && model.intelligence.modelMadeDeadline(item, in: model.calendarService) {
            ModelMark(explanation: ModelMark.deadline(item.title),
                      correction: ("Not a deadline", { model.intelligence.correct(item, notDeadline: true, in: model.calendarService) }))
        } else if item.looksLikeDeadline {
            // It said DUE, on an exam too.
            RunaIcon(.deadline, size: 15, kind: .of(item.title))
                .foregroundStyle(Theme.accentText)
                .accessibilityElement()
                .accessibilityLabel("Deadline")
        }
    }
}

// MARK: - To-dos

/// What you need to do that isn't on the calendar. One line to add ("essay due
/// fri"), grouped by when it's due, and each row says whether it has a time yet. A to-do with a time is far more likely to get done than one without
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
                SectionHeader(title: "To-dos", trailing: open.isEmpty ? nil : "\(open.count) open",
                              send: SharedList.text(open, calendar: .current))
                #if os(macOS)
                QuickAddField(model: model)
                #else
                if open.isEmpty && done.isEmpty {
                    Text("Nothing yet. Tap the mic to say or type a to-do.")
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
                        .buttonStyle(.press)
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
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press)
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
        let later = todos.filter { !$0.noRush && !$0.isKept && (gap($0) ?? 99) >= 7 }
        sections = [Section(title: "DUE SOON", todos: soon), Section(title: "THIS WEEK", todos: week), Section(title: "LATER", todos: later),
                    Section(title: "MAKING TIME FOR", todos: todos.filter(\.isKept)),
                    Section(title: "NO RUSH", todos: todos.filter(\.noRush))]
            .filter { !$0.todos.isEmpty }
    }
}

/// A to-do as a row in the To-dos card. On the iPhone: the name, one line under it, and the
/// circle to tick it off. On the Mac it reads left to right like a line in a timetable: when
/// it's due, the name, a hairline leader, and the circle.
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
    /// The iPhone's lists: the name, one line under it (`line`), and the tick.
    ///
    /// The day sat in the column where events have their time until Dec 22, so "Tomorrow"
    /// next to "Read chapter 4" read as when you'd do it, not by when (owner: "it just
    /// doesn't feel right where it's at… maybe we can put it below"). One place now means
    /// one thing: on the left is when something happens.
    var quiet = false
    /// Off where the heading already says the day: a day's own page, Week's "Today".
    var saysDay = true
    /// Week's to-dos: Runa's time for it on that line, one tap to put it on the calendar.
    var planning = false
    /// The one most pressing to-do: its date outlined in the accent. Every other date is
    /// plain text (owner's call, Dec 18).
    var highlighted = false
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

            if quiet {
                VStack(alignment: .leading, spacing: Space.xs) {
                    quietWords(calendar)
                    if !todo.done { GroceryLine(model: model, name: todo.name) }
                }
                .layoutPriority(1)
            } else {
                VStack(alignment: .leading, spacing: Space.xs) {
                    name
                    if !todo.done {
                        ListLine(model: model, name: todo.name)
                        HStack(spacing: Space.s) {
                            // A date that went by is said here, under the name, so "New date" in
                            // the date column stays short.
                            if let dueDate = todo.due, TodoLoad.isPastDue(dueDate, now: model.now, calendar: calendar) {
                                Text(TodoLoad.dueLabel(dueDate, now: model.now, calendar: calendar))
                                    .font(Theme.sans(.caption))
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(1)
                            }
                            PlanStatus(model: model, todo: todo)
                        }
                    }
                }
                .layoutPriority(1)
            }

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
                .frame(minWidth: quiet ? 0 : Space.m, maxWidth: .infinity)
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
            .buttonStyle(.press)
            .padding(.vertical, -(Metrics.target - 22) / 2)
            .padding(.trailing, -(Metrics.target - 22) / 2)
            .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 6 }
            .accessibilityLabel(todo.done ? "Mark \(todo.name) not done" : "Mark \(todo.name) done")
        }
        .padding(.vertical, Space.s)
        // As tall as an event's row when there's only a name, so a list keeps one rhythm.
        .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
        .opacity(todo.done ? 0.6 : 1)
        .contentShape(Rectangle())
        #if os(iOS)
        // Tap anywhere but the circle to change it. Long-press still has the quick actions.
        .onTapGesture { openPage() }
        .accessibilityAction(named: "Edit") { openPage() }
        #if DEBUG && targetEnvironment(simulator)
        .task { if DebugTour.argument("editor") == todo.name || DebugTour.argument("time") == todo.name { openPage() } }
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
            if !todo.done, !todo.noRush, todo.due == nil {
                Button("No rush", systemImage: "tortoise") { Haptic.success.play(); model.setNoRush(todo) }
            }
            // Runa can't know every hobby, so anything without a day can be one.
            if !todo.done, todo.due == nil, todo.makeTime == nil, !todo.isList, todo.runway == nil {
                Button("Make time for it", systemImage: "repeat") {
                    Haptic.success.play()
                    model.makeTime(for: todo, MakeTime(since: model.now, calendar: .current))
                }
            }
            #if os(iOS)
            Button("Rename", systemImage: "pencil") { HoldTodoTip().invalidate(reason: .actionPerformed); openPage(renaming: true) }
            #endif
            ShareLink(item: SharedList.list(model.withList(todo), calendar: .current), preview: SharePreview(todo.name)) {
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
    /// Its page (`TodoPage`). Rename starts in the name, keyboard up.
    fileprivate func openPage(renaming: Bool = false) {
        #if os(iOS)
        model.openTodo = OpenTodo(todo: todo, renaming: renaming)
        #endif
    }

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
            // It gave its time back to the calendar, and "Pick a time" flashed up on it as it
            // faded out (Dec 24). It holds still until it's gone.
            if quiet { try? await Task.sleep(for: .milliseconds(400)) }
            closing = false
        }
    }

    fileprivate var name: some View {
        Text(todo.name)
            .font(Theme.sans(.body, .medium))
            .strikethrough(todo.done, color: Theme.muted)
            .foregroundStyle(todo.done ? HierarchicalShapeStyle.secondary : HierarchicalShapeStyle.primary)
            .fixedSize(horizontal: false, vertical: true)
            #if os(iOS)
            // Its own tap, in front of what's next to it. iOS gives a small button some
            // room around it, and "Plan Mon, 8:30 PM" took taps on the middle of the
            // name with it, so opening a to-do could plan it (Dec 24).
            .contentShape(Rectangle())
            .onTapGesture { openPage() }
            .zIndex(1)
            #endif
    }

    /// The iPhone's row: what you read is on the left, what you tap is on the right by the circle.
    ///
    /// "New date" sat right after "From yesterday" until Dec 24, so a fact and a button read as
    /// one phrase, and the buttons started somewhere else on every row. The owner: "it just looks
    /// off… move the new date a little bit more to the right."
    ///
    /// Where Runa offers times (Week), the button is as long as a name, so it always goes on the
    /// line under it: beside some names and under others, no two rows matched. A name too long
    /// to share its line on Today does the same. At the largest text sizes everything stacks.
    @ViewBuilder
    fileprivate func quietWords(_ calendar: Calendar) -> some View {
        let under = todo.done ? Under() : under(calendar)
        // While it closes, the line to the circle runs where the button was.
        let act = closing ? nil : under.act
        ViewThatFits(in: .horizontal) {
            if !offersTimes || under.words.isEmpty {
                HStack(spacing: Space.m) {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        name
                        facts(under)
                    }
                    if let act {
                        Spacer(minLength: 0)
                        button(act, beside: true)
                    }
                }
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                name
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Space.m) {
                        facts(under)
                        if let act {
                            Spacer(minLength: 0)
                            button(act, beside: false)
                        }
                    }
                    VStack(alignment: .leading, spacing: Space.s) {
                        facts(under)
                        if let act {
                            button(act, beside: false)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }

    /// Runa's time for it is on the row, one tap to plan it.
    private var offersTimes: Bool { (planning || model.settings.moreDetail) && model.week != nil }

    /// Under the name, one line in one size: when it's for. And the one thing there is to do
    /// about it. Facts are grey; the only colour is on what you can tap.
    ///
    /// It was up to four lines until Dec 23 (the day it was from, "New date" in another size and
    /// colour, how long, then a time). The owner: "the information is very scattered."
    fileprivate struct Under {
        var words = ""
        var planned = false
        var act: Act?
    }

    private func under(_ calendar: Calendar) -> Under {
        let now = model.now
        // What's on it, unless it's groceries in Reminders: those have their own line.
        let list = model.isInReminders(todo.name) ? nil : model.listLine(for: todo)
        func with(_ words: String) -> String { [words.isEmpty ? nil : words, list].compactMap { $0 }.joined(separator: " · ") }
        if let start = model.plannedTodos[todo.name] {
            return Under(words: with(PlanTap.when(start, now: now).capitalizedFirst), planned: true)
        } else {
            let wentBy = todo.due.map { TodoLoad.isPastDue($0, now: now, calendar: calendar) } ?? false
            let finding = offersTimes && !todo.noRush
            let time = finding ? model.todoTimes[todo.id] : nil
            let day: String? = todo.due.flatMap { due in
                wentBy ? TodoLoad.dueLabel(due, now: now, calendar: calendar)
                    : saysDay ? TodoLoad.duePhrase(due, now: now, calendar: calendar) : nil
            }
            // Other to-dos can have been offered every free hour there is. That isn't "no free
            // time", so it says so only when there really is none, and opens the times if not.
            let room = finding && time == nil && model.hasFreeTime(for: todo)
            let why = finding && time == nil && !room ? PlanTap.noRoom(for: todo, now: now, short: day != nil) : nil
            let words = [day, why].compactMap { $0 }.joined(separator: ", ").capitalizedFirst
            let act: Act? = time.map(Act.plan) ?? (room ? .pick : wentBy || why != nil ? .newDate : nil)
            return Under(words: with(words), act: act)
        }
    }

    /// The one thing there is to do about it.
    fileprivate enum Act {
        case plan(DateInterval), pick, newDate
    }

    @ViewBuilder
    private func facts(_ under: Under) -> some View {
        if under.planned {
            fact(under.words, .calendar)
                .accessibilityLabel("On your calendar \(under.words)")
        } else if !under.words.isEmpty {
            // A clock on the soonest one only: a second sign besides the colour (WCAG 1.4.1),
            // and on every row it would say nothing.
            fact(under.words, highlighted ? .clock : nil, soon: highlighted)
        }
    }

    @ViewBuilder
    private func button(_ act: Act, beside: Bool) -> some View {
        switch act {
        case .plan(let time):
            Button {
                Haptic.success.play()
                withAnimation(.snappy) { model.planTodo(todo) }
            } label: { tappable("Plan \(PlanTap.when(time.start, now: model.now))", beside: beside) }
                .buttonStyle(.press)
                .accessibilityLabel("Plan \(todo.name) \(PlanTap.when(time.start, now: model.now))")
        case .pick:
            Button {
                Haptic.soft.play()
                openPage()
            } label: { tappable("Pick a time", beside: beside) }
                .buttonStyle(.press)
                .accessibilityLabel("Pick a time for \(todo.name)")
        case .newDate:
            newDate(.current) { tappable("New date", beside: beside) }
                .accessibilityLabel("New date for \(todo.name)")
        }
    }

    private func fact(_ text: String, _ glyph: Glyph? = nil, soon: Bool = false) -> some View {
        let ink = soon ? (Theme.soonIsATag ? Theme.onAccent : Theme.soon) : Theme.muted
        return HStack(spacing: Space.xs) {
            // Its own ink at half strength inside: in the second ink, solid, at night the clock's
            // hands were lost in it (Dec 27).
            if let glyph { RunaIcon(glyph, size: 16, tint: soon ? ink : nil) }
            Text(text).font(Theme.sans(.subheadline)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(ink)
        .background {
            // Wider than the words but not taller, so the row and its left edge stay where they are.
            if soon, Theme.soonIsATag {
                RoundedRectangle(cornerRadius: Theme.corner(10), style: .continuous).fill(Theme.accentFill)
                    .padding(.horizontal, -Space.xs).padding(.vertical, -1)
            }
        }
    }

    /// Room to press, without making the row taller. `beside` the name it grows up and down to
    /// 44 points. Under the name it grows down only: a tap on the name has to open the page
    /// (until Dec 24 the lower part of the name planned it instead). It never grows toward the
    /// circle, which finishes the to-do.
    private func tappable(_ text: String, beside: Bool) -> some View {
        let up = beside ? Space.m : 0, down = beside ? Space.m : Space.l
        return Text(text)
            .font(Theme.sans(.subheadline, .medium))
            .foregroundStyle(Theme.accentText)
            .fixedSize()
            .padding(.top, up)
            .padding(.bottom, down)
            .padding(.leading, Space.m)
            .contentShape(Rectangle())
            .padding(.top, -up)
            .padding(.bottom, -down)
            .padding(.leading, -Space.m)
    }

    /// The days to pick from.
    private func newDate(_ calendar: Calendar, @ViewBuilder label: () -> some View) -> some View {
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
                Button("Pick a day…") { openPage() }
                #endif
                Button("No date") { redate(nil) }
                Button("No rush") { Haptic.success.play(); model.setNoRush(todo) }
            }
        } label: { label() }
            .menuIndicator(.hidden)
            #if os(macOS)
            .menuStyle(.borderlessButton)
            #endif
            .fixedSize()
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
                newDate(calendar) { DueBadge(text: "New date", highlighted: highlighted, actionColour: true) }
                .accessibilityLabel("\(label). Pick a new date")
            } else {
                DueBadge(text: label, highlighted: highlighted)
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

    var body: some View {
        Text(text)
            .foregroundStyle(highlighted || actionColour ? Theme.accentText : Theme.muted)
        .font(Theme.sans(.caption, .medium))
        .padding(.horizontal, Space.s)
        .padding(.vertical, Space.hair)
        .overlay(ControlShape().strokeBorder(highlighted ? Theme.accent : .clear, lineWidth: 1))
        .contentShape(Rectangle())
        .fixedSize()
    }
}

/// How Runa's time for a to-do is said, the same on every screen.
enum PlanTap {
    /// "today, 7 PM", "Thu, 5:30 PM".
    static func when(_ date: Date, now: Date) -> String {
        let calendar = Calendar.current
        return "\(TodoLoad.dayText(date, now: now, calendar: calendar)), \(Formats.time(date, calendar: calendar))"
    }

    /// The button's look: a quiet wash of the accent, so a list of them doesn't shout.
    static func face(_ title: String) -> some View {
        Text(title)
            .font(Theme.sans(.footnote, .semibold))
            .foregroundStyle(Theme.accentText)
            .padding(.horizontal, Space.m)
            .frame(minHeight: 32)
            .background(ControlShape().fill(Theme.accentFill.opacity(0.12)))
            // A full 44 pt to press without making the row taller.
            .padding(.vertical, Space.s)
            .contentShape(Rectangle())
    }

    /// Why there's no time to offer, for where `Insights.slots` looked: the week (no due
    /// date), today (due today or past due), or up to the day it's due. `short`: after the day
    /// ("By tomorrow, no free time"), so the row stays on one line.
    static func noRoom(for todo: Todo, now: Date, short: Bool = false) -> String {
        if OpenHours.needed(for: todo.name) != nil { return short ? "likely closed" : "likely closed when you're free" }
        if short { return "no free time" }
        guard let due = todo.due else { return "no free time this week" }
        let calendar = Calendar.current
        return calendar.startOfDay(for: due) > calendar.startOfDay(for: now) ? "no free time by then" : "no free time left today"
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

#if os(macOS)
/// One line to add a to-do: "essay due fri". Runa reads it (rules, plus the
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
                TextField("Add a to-do: fix the bike by fri", text: $line)
                    .textFieldStyle(.plain)
                    .font(Theme.sans(.body))
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit(read)
                if reading {
                    ProgressView().controlSize(.small)
                } else if !line.isEmpty && draft == nil {
                    Button("Next", action: read)
                        .buttonStyle(.press)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.accentText)
                }
            }
            .padding(.vertical, Space.m)
            .padding(.horizontal, Space.m)
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(16), style: .continuous)
                .strokeBorder(focused ? Theme.accent : Theme.muted.opacity(0.35), lineWidth: 1))

            if let draft {
                ConfirmTodo(draft: draft) { confirmed in
                    if let confirmed {
                        Haptic.firm.play()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            if confirmed.makeTime != nil, confirmed.due == nil, !confirmed.noRush {
                                model.startMakingTime(confirmed)
                            } else {
                                model.addTodo(name: confirmed.name, minutes: confirmed.minutes, due: confirmed.due, noRush: confirmed.due == nil && confirmed.noRush)
                            }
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

/// What Runa understood, as chips to confirm or change.
private struct ConfirmTodo: View {
    @State var draft: QuickAdd
    let done: (QuickAdd?) -> Void
    @State private var picking = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            // Looks like a field you can type in: a pencil while it isn't being edited,
            // and a line under it. Plain title text before Dec 17, so nobody could tell
            // the name could be changed here.
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: Space.s) {
                    TextField("Name", text: $draft.name)
                        .textFieldStyle(.plain)
                        .font(Theme.said(.title3))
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
            HStack {
                Button("Cancel") { done(nil) }
                    .buttonStyle(.press)
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: Metrics.target)
                Spacer()
                PillButton(title: "Add") { done(draft) }
                    .disabled(!canAdd)
                    .opacity(canAdd ? 1 : 0.4)
            }
        }
        .padding(Space.l)
        .background(RoundedRectangle(cornerRadius: Theme.corner(18), style: .continuous).fill(Theme.wash(0.05)))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner(18), style: .continuous).strokeBorder(Theme.text.opacity(0.12), lineWidth: 1))
    }

    private var canAdd: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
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

#else
/// Where a to-do's page is shown from, whichever row you tapped.
///
/// Each row used to show its own. A new day or time moves the row to another part of the
/// list, and its page went with it: tap "No date" on Week and the page shut before you could
/// pick a time (found Dec 23, walking through; the owner had said "it's not changing in the
/// app"). A modifier of its own, so opening a page doesn't work the whole screen out again.
struct TodoPage: ViewModifier {
    @Bindable var model: RunaModel

    func body(content: Content) -> some View {
        // iOS shows one sheet at a time, so a step tapped on a runway's page opens from there.
        let todo = Binding(get: { model.openRunway == nil ? model.openTodo : nil }, set: { model.openTodo = $0 })
        content
            .sheet(item: todo) { open in TodoSheet(model: model, open: open) }
            .sheet(item: $model.openRunway) { open in RunwayPage(model: model, runway: open.runway) }
    }
}

private struct PageHeight: ViewModifier {
    let isTall: Bool
    @Binding var height: PresentationDetent

    func body(content: Content) -> some View {
        if isTall { content.presentationDetents([.large]) } else { content.presentationDetents([.medium, .large], selection: $height) }
    }
}

/// A to-do's own page: its name, its day and its time. Each tap happens at once, on your list
/// and on your calendar, and what you picked is what's filled in.
///
/// Until Dec 23 the day waited for Save while a time didn't, so a new day was lost if you went
/// on to pick a time (the owner: "it's not changing in the app"). There's nothing to save now;
/// Done closes it, and so does a swipe.
struct TodoEditor: View {
    let model: RunaModel
    let todo: Todo
    /// Opened with Rename from the long-press menu.
    var focusName = false
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var pickingDay = false
    /// Picking the exact time.
    @State private var choosing = false
    @State private var height: PresentationDetent = .medium
    /// A list wants the room. An ordinary to-do leaves the page in view behind it.
    private let isTall: Bool
    @FocusState private var naming: Bool
    /// Times to choose from, besides the one it has.
    private static let offers = 3

    init(model: RunaModel, todo: Todo, focusName: Bool = false) {
        self.model = model
        self.todo = todo
        self.focusName = focusName
        _name = State(initialValue: todo.name)
        isTall = !model.list(of: todo).isEmpty || model.isInReminders(todo.name) || EventNeeds.isPacking(todo.name) || todo.isList
    }

    /// As it is now, not as it was when this opened.
    private var current: Todo { model.todos.first { $0.id == todo.id } ?? todo }

    var body: some View {
        let todo = current
        let planned = todo.done ? nil : model.plannedTodos[todo.name]
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.s) {
                    nameField
                    if let runway = model.runway(for: todo)?.runway {
                        Text("For \(runway.name), \(runway.countdown(now: model.now, calendar: .current))")
                            .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                    }
                }
                ListSection(model: model, todo: todo) {
                    // Done, with everything on it. A moment to see the last tick land.
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(450))
                        dismiss()
                    }
                }
                if !todo.done {
                    VStack(alignment: .leading, spacing: Space.m) {
                        days(todo)
                        if pickingDay { dayPicker(todo) }
                        if todo.noRush {
                            Text("It stays on your list, and Runa won't bring it up.")
                                .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity)
                        }
                    }
                    if model.week != nil { times(todo, planned) }
                    if !todo.isList, todo.runway == nil { MakeTimeOffer(model: model, todo: todo) }
                }
                // Apart from Done, on the other side: a thumb reaches for the right one. No "are
                // you sure?": the receipt after deleting has Undo.
                HStack {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        name = todo.name
                        model.deleteTodo(todo)
                        dismiss()
                    }
                    .buttonStyle(.press)
                    .foregroundStyle(.red)
                    .font(Theme.sans(.subheadline, .medium))
                    .frame(minHeight: Metrics.target)
                    Spacer()
                    PillButton(title: "Done") { dismiss() }
                }
            }
            .padding(.horizontal, Space.words)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.l)
            .animation(.snappy(duration: 0.25), value: todo)
            .animation(.snappy(duration: 0.25), value: planned)
        }
        .runaSurface()
        // Only the one height for a list: with both, iOS opens at half whatever it's asked for.
        .modifier(PageHeight(isTall: isTall, height: $height))
        .presentationDragIndicator(.visible)
        .onDisappear(perform: rename)
        #if DEBUG && targetEnvironment(simulator)
        .task {
            guard DebugTour.argument("time") == todo.name else { return }
            try? await Task.sleep(for: .seconds(1))
            choosing = true
        }
        #endif
        .sheet(isPresented: $choosing) {
            PickTimeSheet(model: model, choices: [todo], chosen: todo,
                          suggested: planned ?? model.todoTimes[todo.id]?.start, day: planned ?? model.now,
                          moving: planned == nil ? nil : Todo.blockTitle(for: todo.name),
                          confirmTitle: planned == nil ? "Put it on my calendar" : "Move it here") { _, interval in give(todo, interval) }
        }
    }

    /// Looks like a field you can type in: a pencil while it isn't being edited, and a line
    /// under it.
    private var nameField: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.s) {
                TextField("Name", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.said(.title3))
                    .focused($naming)
                    .submitLabel(.done)
                    .onSubmit(rename)
                if !naming {
                    Image(systemName: "pencil")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                }
            }
            Rectangle()
                .fill(naming ? Theme.accent : Theme.text.opacity(0.15))
                .frame(height: naming ? 2 : 1)
        }
        .frame(minHeight: Metrics.target)
        .contentShape(Rectangle())
        .onTapGesture { naming = true }
        .animation(.snappy(duration: 0.2), value: naming)
        .task {
            guard focusName else { return }
            // After the sheet has slid up, so the keyboard doesn't fight it.
            try? await Task.sleep(for: .milliseconds(350))
            naming = true
        }
    }

    private func days(_ todo: Todo) -> some View {
        let calendar = Calendar.current, now = model.now
        let wentBy = todo.due.map { TodoLoad.isPastDue($0, now: now, calendar: calendar) } ?? false
        func isDay(_ offset: Int) -> Bool { todo.due.map { calendar.isDate($0, inSameDayAs: day(offset)) } ?? false }
        let other = todo.due != nil && !wentBy && !isDay(0) && !isDay(1)
        return ChoiceRow(label: wentBy ? todo.due.map { TodoLoad.dueLabel($0, now: now, calendar: calendar) + ". New date?" } ?? "By" : "By") {
            Chip(title: "Today", selected: isDay(0)) { move(todo, to: day(0)) }
            Chip(title: "Tomorrow", selected: isDay(1)) { move(todo, to: day(1)) }
            Chip(title: other ? todo.due.map { TodoLoad.dayText($0, now: now, calendar: calendar).capitalizedFirst } ?? "Pick a day" : "Pick a day",
                 selected: other) {
                withAnimation(.snappy(duration: 0.25)) {
                    pickingDay.toggle()
                    if pickingDay { height = .large }
                }
            }
            .accessibilityHint("Opens a calendar")
            Chip(title: "No date", selected: todo.due == nil && !todo.noRush) { move(todo, to: nil) }
            Chip(title: "No rush", selected: todo.noRush) {
                model.setNoRush(todo)
                withAnimation(.snappy(duration: 0.25)) { pickingDay = false }
            }
            .accessibilityHint("Stays on your list. Runa won't bring it up.")
        }
    }

    /// A tap on a day picks it and puts the calendar away.
    private func dayPicker(_ todo: Todo) -> some View {
        DatePicker("Day", selection: Binding(get: { max(todo.due ?? day(0), day(0)) }, set: { move(todo, to: $0) }),
                   in: day(0)..., displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Theme.accentFill)
            .transition(.opacity)
    }

    /// The time it has, a few it could have, or your own.
    private func times(_ todo: Todo, _ planned: Date?) -> some View {
        // One that can wait isn't offered times. "Pick a time" is there if you want one.
        let offered = todo.noRush ? [] : model.pushOptions(for: todo).prefix(Self.offers)
        // In the order they come, the one it has among them, so a pick doesn't shuffle the row.
        let all = (Array(offered).map { (start: $0.start, slot: Optional($0)) } + (planned.map { [(start: $0, slot: nil)] } ?? []))
            .sorted { $0.start < $1.start }
        return ChoiceRow(label: planned == nil ? "Time" : "On your calendar") {
            ForEach(all, id: \.start) { choice in
                Chip(title: PlanTap.when(choice.start, now: model.now).capitalizedFirst, selected: choice.slot == nil) {
                    if let slot = choice.slot { give(todo, slot) }
                }
            }
            Chip(title: all.isEmpty ? "Pick a time" : "Another time", selected: false) { choosing = true }
            if let planned {
                Chip(title: "No time", selected: false) { model.freeUp(FreeUp(title: Todo.blockTitle(for: todo.name), start: planned)) }
                    .accessibilityHint("Takes it off your calendar")
            }
        }
    }

    private func day(_ offset: Int) -> Date {
        let calendar = Calendar.current, today = calendar.startOfDay(for: model.now)
        return calendar.date(byAdding: .day, value: offset, to: today) ?? today
    }

    private func move(_ todo: Todo, to day: Date?) {
        model.redate(todo, to: day)
        withAnimation(.snappy(duration: 0.25)) { pickingDay = false }
    }

    private func give(_ todo: Todo, _ slot: DateInterval) {
        if model.plannedTodos[todo.name] != nil {
            model.push(todo, to: slot)
        } else if let eventID = model.place(todo, at: slot) {
            model.sayPlanned(todo.name, eventID: eventID, start: slot.start)
        }
    }

    private func rename() {
        let new = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !new.isEmpty, new != current.name else { return }
        var changed = current
        changed.name = new
        model.updateTodo(changed)
    }
}
#endif

struct ChoiceRow<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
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
            Text(note).font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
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
