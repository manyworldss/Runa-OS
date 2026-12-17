import SwiftUI

/// The Week screen: a planner for your next seven days (Dec 15), two ways round.
///
/// - By time: the days side by side on one clock, what's booked as blocks. Pick a
///   to-do and the free times it fits light up; tap one to put it there, or tap any
///   free time to plan something yourself.
/// - By task: your open to-dos as tiles in Today, This week and Later, each with its
///   time or "Find a time".
///
/// Until Dec 15 this was seven lines, one per day, under a "1.3× your usual week"
/// score. What helps is seeing the state of the week and acting on it, not a summary
/// of it (situation awareness, Endsley, 1995); columns on one time axis keep days
/// comparable by position, the easiest thing for the eye to judge (Cleveland &
/// McGill, 1984).
///
/// Looking back (did planned to-dos get done) is a short reflection on Sundays, and
/// folded away the rest of the week.
struct WeekView: View {
    let model: RunaModel
    @State private var crunch: Insights.Crunch?
    @State private var followThrough = FollowThrough()
    @State private var peek: PeekDay?
    /// The to-do you picked, to place in one of the days.
    @State private var picked: UUID?
    @State private var placed: (todo: String, eventID: String, start: Date)?
    @State private var lookingBack = false
    /// By time or By task, remembered on this device.
    @AppStorage("weekMode") private var mode: WeekMode = .byTime
    /// A free time you tapped in the grid, to plan something yourself from.
    @State private var pickAt: PickFrom?
    /// A to-do whose "Find a time" you tapped.
    @State private var finding: Todo?

    var body: some View {
        let calendar = Calendar.current
        let sunday = calendar.component(.weekday, from: model.now) == 1
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Week")
                    .font(Theme.sans(.largeTitle))
                    .tracking(-0.8)
                    .padding(.bottom, Space.xs)

                if let week = model.week {
                    WeekTotal(week: week)
                    WeekModeSwitch(mode: $mode)
                    BlockedNote(model: model)
                    if let placed { placedNote(placed, calendar: calendar) }
                    switch mode {
                    case .byTime:
                        ToPlace(model: model, picked: $picked, plan: { commit($0, $1) })
                        TimeGrid(model: model, week: week, todo: pickedTodo,
                                 open: { peek = PeekDay(day: $0) },
                                 place: { commit($0, $1) },
                                 pick: { pickAt = PickFrom(start: $0) })
                    case .byTask:
                        TaskTiles(model: model, find: { finding = $0 })
                    }
                    if sunday { LookingBack(model: model, followThrough: followThrough) }
                    if let crunch { CrunchCard(model: model, crunch: crunch) }
                    WorthKnowing(model: model, insights: model.insights)
                    if !sunday {
                        LookingBackButton(open: lookingBack) {
                            Haptic.choice.play()
                            withAnimation(.snappy) { lookingBack.toggle() }
                        }
                        if lookingBack { LookingBack(model: model, followThrough: followThrough) }
                    }
                } else {
                    Text("Connect your calendar in Settings and Runa will lay out your week.")
                        .foregroundStyle(.secondary)
                }
                ModelRecord(model: model)
                    .padding(.top, Space.l)
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.vertical, Space.l)
        }
        .runaSurface()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
        #if os(iOS)
        // A free time tapped in the grid: plan it yourself from there, with the picked
        // to-do (or the most pressing one) chosen, or plain focus time.
        .sheet(item: $pickAt) { from in
            let open = unplanned
            PickTimeSheet(model: model, choices: open, allowsFocus: true, chosen: pickedTodo ?? open.first,
                          suggested: from.start, day: from.start) { todo, interval in
                commit(todo, interval)
            }
        }
        // "Find a time" on a tile: starts at Runa's suggestion, yours to keep or change.
        .sheet(item: $finding) { todo in
            let suggested = model.slots(for: todo, avoiding: []).first?.start
            PickTimeSheet(model: model, choices: [todo], chosen: todo,
                          suggested: suggested, day: suggested ?? model.now) { chosen, interval in
                commit(chosen, interval)
            }
        }
        #endif
        // Further ahead and further back: worked out when you open Week and when your
        // to-dos or plans change, not on every tick.
        .onAppear(perform: lookAround)
        #if DEBUG && targetEnvironment(simulator)
        .task {
            if DebugTour.open == "peek", let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: model.now)) {
                peek = PeekDay(day: tomorrow)
            }
            if let name = DebugTour.argument("pick") { picked = model.todos.first { $0.name == name }?.id }
        }
        #endif
        .onChange(of: model.todos) { _, _ in lookAround() }
        .onChange(of: model.plannedTodos) { _, _ in lookAround() }
    }

    private var pickedTodo: Todo? {
        model.todos.first { $0.id == picked && !$0.done && model.plannedTodos[$0.name] == nil }
    }

    /// Open to-dos without a time yet, least slack first (as the chips above the grid).
    private var unplanned: [Todo] {
        model.todos
            .filter { !$0.done && model.plannedTodos[$0.name] == nil }
            .sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }
    }

    private func lookAround() {
        crunch = model.crunch()
        followThrough = model.followThrough()
    }

    /// Adds the block to the calendar (no to-do: plain focus time), lets go of the
    /// picked to-do, and offers Undo for a few seconds.
    private func commit(_ todo: Todo?, _ block: DateInterval) {
        guard let eventID = model.place(todo, at: block) else { return }
        Haptic.success.play()
        withAnimation(.snappy) {
            placed = (todo?.name ?? "Focus time", eventID, block.start)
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
            .foregroundStyle(Theme.accent)
        }
        .cardFrame()
    }
}

/// Open to-dos without a time yet, least slack first, as chips. Pick one and the grid
/// below lights up where it could go, with Runa's suggestion first.
private struct ToPlace: View {
    let model: RunaModel
    @Binding var picked: UUID?
    let plan: (Todo, DateInterval) -> Void

    var body: some View {
        let open = model.todos
            .filter { !$0.done && model.plannedTodos[$0.name] == nil }
            .sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }
        if !open.isEmpty {
            VStack(alignment: .leading, spacing: Space.s) {
                SectionHeader(title: "Give a to-do a time", trailing: picked == nil ? "pick one" : "now tap a time below")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Space.s) {
                        ForEach(open) { todo in
                            let tight = model.todoSlack[todo.id].map { Insights.isTight(todo, slack: $0) } ?? false
                            Chip(title: tight ? "\(todo.name) · tight" : todo.name, selected: picked == todo.id) {
                                withAnimation(.snappy) { picked = picked == todo.id ? nil : todo.id }
                            }
                            .accessibilityLabel(todo.name + (tight ? ", tight for time" : ""))
                            .accessibilityHint(picked == todo.id ? "Picked. Choose a time below, or tap again to let go." : "Pick it, then choose a time below.")
                        }
                    }
                    .padding(.vertical, 2)
                }
                // Chips cast a soft shadow; clipping it at the scroll edge drew a grey band.
                .scrollClipDisabled()
                if let todo = open.first(where: { $0.id == picked }), let slot = model.slots(for: todo, avoiding: []).first {
                    Suggestion(todo: todo, slot: slot, model: model) { plan(todo, slot) }
                }
            }
        }
    }
}

/// "Runa suggests Thu 2:00 PM · Plan it": the rules' pick for the to-do (a big one in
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
                    Text("How the to-dos you gave a time went")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.text.opacity(0.7))
                        .lineLimit(2)
                }
                Spacer(minLength: Space.s)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(open ? 180 : 0))
            }
            .foregroundStyle(Theme.accent)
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
        .accessibilityHint("Shows how the to-dos you gave a time went")
    }
}

/// The Sunday reflection: did giving to-dos a time help? One short fact to carry into
/// the week, not a report. (Until Dec 15 it also listed the kinds of events you'd said
/// were hard.)
private struct LookingBack: View {
    let model: RunaModel
    let followThrough: FollowThrough

    var body: some View {
        if followThrough.isMeaningful {
            FollowThroughCard(result: followThrough)
        } else {
            VStack(alignment: .leading, spacing: Space.s) {
                Theme.label("Last 4 weeks")
                Text("Not enough to look back on yet. Once you've given a few to-dos a time, this shows how many of those got done next to the rest.")
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .cardFrame()
        }
    }
}

/// "18h booked over the next 7 days · 3 due". What's on the calendar, said plainly.
/// Until Dec 15 this was "1.3×" against your usual week with a ring for how tuned Runa
/// was; Runa no longer scores or compares weeks.
private struct WeekTotal: View {
    let week: Insights.Week

    var body: some View {
        let due = week.todos.filter { todo in
            !todo.done && todo.due.map { due in week.days.contains { Calendar.current.isDate($0.day, inSameDayAs: due) } } == true
        }.count
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Text(Insights.hours(week.upcomingHours))
                .font(Theme.mono(.title2, .light))
            Text("booked over the next 7 days" + (due > 0 ? " · \(due) due" : ""))
                .font(Theme.sans(.subheadline))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            InsightList(insights: insights, title: "Worth knowing", empty: empty,
                        onBlock: model.block(_:at:), onDismiss: model.dismiss(_:))
            InsightReceipt(model: model)
        }
        .animation(.snappy, value: model.recentInsight)
    }
}

/// Insight rows: title, then the numbers behind it. Used on the Week screen and,
/// shortened, on Today.
struct InsightList: View {
    let insights: [Insight]
    let title: String
    var empty = "Nothing stands out this week."
    /// False when something else fills the section, so it doesn't also say there's
    /// nothing.
    var showsEmpty = true
    /// Adds the stretch you picked to the calendar. Rows with options show them as
    /// choices ("Tue 14:00"); with a single option, "Block it".
    var onBlock: (@MainActor (Insight, DateInterval) -> Void)?
    /// "Got it" (or "Done", for a deadline): this one goes, and Runa remembers you
    /// answered it rather than showing it again on the next refresh.
    var onDismiss: (@MainActor (Insight) -> Void)?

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
                VStack(alignment: .leading, spacing: Space.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Text(insight.title).font(Theme.sans(.body, .medium))
                        Spacer(minLength: 0)
                        if let onDismiss {
                            Button {
                                Haptic.soft.play()
                                withAnimation(.snappy) { onDismiss(insight) }
                            } label: {
                                // A 44 pt target without pushing the row's text around.
                                Text(insight.kind.isDeadline ? "Done" : "Got it")
                                    .padding(Space.m)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(.secondary)
                            .fixedSize()
                            .padding(-Space.m)
                            .accessibilityHint(insight.kind.isDeadline
                                ? "Says it's handled. Runa stops showing it."
                                : "Hides this one. Runa remembers you've seen it.")
                        }
                    }
                    Text(insight.detail)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let onBlock, let only = insight.options.first, insight.options.count == 1 {
                        HStack {
                            Spacer()
                            PillButton(title: "Block it") { Haptic.success.play(); onBlock(insight, only) }
                        }
                        .padding(.top, Space.xs)
                    } else if let onBlock, insight.options.count > 1 {
                        SlotChoices(options: insight.options) { slot in
                            Haptic.success.play()
                            onBlock(insight, slot)
                        }
                        .padding(.top, Space.xs)
                    }
                }
                .padding(.vertical, Space.m + 2)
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
                    .foregroundStyle(Theme.accent)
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
                        .foregroundStyle(Theme.accent)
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
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(options, id: \.start) { slot in
                    Chip(title: label(slot, calendar: calendar), selected: false) { pick(slot) }
                        .accessibilityLabel("Block \(label(slot, calendar: calendar)) to \(Formats.time(slot.end, calendar: calendar))")
                }
            }
        }
        // Chips cast a soft shadow; clipping it at the scroll edge drew a grey band.
        .scrollClipDisabled()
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
                    .foregroundStyle(Theme.accent)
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
                Text("✦").foregroundStyle(Theme.accent)
                Theme.label("On-device model")
            }
            Text(model.intelligence.note)
                .font(Theme.sans(.subheadline))
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Space.s) {
                Job(text: "Reads event titles once, to spot private appointments and deadlines the word lists miss.")
                Job(text: "Reads your to-do lines when you pause typing, to fill in the day or size.")
                Job(text: "Writes the one sentence on the day card, checked against its facts.")
                Job(text: "Never scores your day, never decides how long something takes, and never chats. The rules place things; you decide.")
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
                            .foregroundStyle(Theme.accent)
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
