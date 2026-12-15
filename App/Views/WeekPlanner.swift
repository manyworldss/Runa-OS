#if os(iOS)
import SwiftUI

/// The Week planner (build 21): two ways into the same week. **By time** draws the seven
/// days as hour columns, events in lanes where they overlap, so you can tap the time you
/// want for a picked to-do. **By task** groups the to-dos by when they're due, each with
/// its time to take or pick. The old seven-lines view stays on the Mac.
///
/// The grid is for acting on a day; the lines were for comparing days. Both keep the
/// rule that nothing goes on the calendar without a tap, and the layout rules live in
/// `Planner` (tested), not here.
struct WeekPlanner: View {
    let model: RunaModel
    let week: Insights.Week
    /// The to-do picked in the chips above, to place by tapping a time.
    let todo: Todo?
    let open: (Date) -> Void
    let commit: (Todo, DateInterval) -> Void

    enum Mode: String, CaseIterable, Identifiable {
        case time = "By time", task = "By task"
        var id: String { rawValue }
    }
    @State private var mode: Mode = .time

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.s) {
                ForEach(Mode.allCases) { option in
                    Chip(title: option.rawValue, selected: mode == option) {
                        withAnimation(.snappy(duration: 0.2)) { mode = option }
                    }
                }
                Spacer(minLength: Space.s)
                if mode == .time, todo != nil {
                    Text("tap a time")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(.secondary)
                }
            }
            if mode == .time {
                TimeGrid(model: model, week: week, todo: todo, open: open, commit: commit)
            } else {
                TaskGroups(model: model, week: week, open: open, commit: commit)
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .onAppear { if UserDefaults.standard.string(forKey: "RunaPlanner") == "task" { mode = .task } }
        #endif
    }
}

// MARK: - By time

/// Seven day columns on one hour axis. Events sit where they fall, side by side when
/// they overlap; a tap on free time fits the picked to-do there. Tapping an event opens
/// the day. The hour range is shared, so the days line up hour for hour.
private struct TimeGrid: View {
    let model: RunaModel
    let week: Insights.Week
    let todo: Todo?
    let open: (Date) -> Void
    let commit: (Todo, DateInterval) -> Void

    private let hourHeight: CGFloat = 48
    private let axisWidth: CGFloat = 34

    var body: some View {
        let calendar = Calendar.current
        let range = sharedRange(calendar: calendar)
        let height = CGFloat(range.end - range.start) * hourHeight
        VStack(alignment: .leading, spacing: Space.s) {
            headers(calendar: calendar)
            HStack(alignment: .top, spacing: 0) {
                HourAxis(start: range.start, end: range.end, hourHeight: hourHeight)
                    .frame(width: axisWidth)
                ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                    DayColumn(
                        model: model, day: day.day,
                        items: week.itemsByDay[index],
                        startHour: range.start, endHour: range.end, hourHeight: hourHeight,
                        isToday: index == 0, todo: todo,
                        open: { open(day.day) }, commit: commit
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                }
            }
            .frame(height: height)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
        }
    }

    /// One clock for every column: the earliest start and latest end of the week,
    /// widened to whole hours (see `Planner.hours`).
    private func sharedRange(calendar: Calendar) -> (start: Int, end: Int) {
        let hours = week.days.enumerated().map { index, day in
            Planner.hours(week.itemsByDay[index], day: day.day,
                          dayStartHour: model.settings.dayStartHour, dayEndHour: model.settings.dayEndHour,
                          calendar: calendar)
        }
        return (hours.map(\.start).min() ?? 8, hours.map(\.end).max() ?? 22)
    }

    private func headers(calendar: Calendar) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: axisWidth)
            ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                VStack(spacing: 0) {
                    Text(day.day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                        .font(Theme.mono(.caption2, .medium))
                        .foregroundStyle(index == 0 ? Theme.text : .secondary)
                    Text(day.day.formatted(.dateTime.day()))
                        .font(Theme.mono(.subheadline, index == 0 ? .medium : .light))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// The hour labels down the left, one per hour, aligned to the grid lines.
private struct HourAxis: View {
    let start: Int
    let end: Int
    let hourHeight: CGFloat

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(start..<end, id: \.self) { hour in
                Text(label(hour))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(height: hourHeight, alignment: .top)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    /// "8a", "12p", "1p": compact, so the axis stays narrow and never wraps.
    private func label(_ hour: Int) -> String {
        let h = hour % 24
        let twelve = h % 12 == 0 ? 12 : h % 12
        return "\(twelve)\(h < 12 ? "a" : "p")"
    }
}

/// One day's column: hour lines, events in lanes, a now mark, and a tap that fits the
/// picked to-do where you tap (or opens the day when nothing is picked).
private struct DayColumn: View {
    let model: RunaModel
    let day: Date
    let items: [CalendarItem]
    let startHour: Int
    let endHour: Int
    let hourHeight: CGFloat
    let isToday: Bool
    let todo: Todo?
    let open: () -> Void
    let commit: (Todo, DateInterval) -> Void

    var body: some View {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: day)
        let from = midnight.addingTimeInterval(Double(startHour) * 3600)
        let to = midnight.addingTimeInterval(Double(endHour) * 3600)
        let blocks = Planner.blocks(items, from: from, to: to)
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                if isToday { Theme.wash(0.05).allowsHitTesting(false) }
                gridLines
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { point in
                        tap(at: point, from: from, to: to, calendar: calendar)
                    }
                ForEach(blocks) { block in
                    EventBlock(block: block, calendar: calendar)
                        .frame(width: max(6, width / CGFloat(block.lanes) - 2),
                               height: max(16, CGFloat(block.interval.duration / 3600) * hourHeight - 1))
                        .offset(x: CGFloat(block.lane) * width / CGFloat(block.lanes) + 1,
                                y: CGFloat(block.interval.start.timeIntervalSince(from) / 3600) * hourHeight)
                        .onTapGesture { Haptic.choice.play(); open() }
                }
                if isToday, model.now >= from, model.now <= to {
                    Rectangle().fill(Theme.accent)
                        .frame(height: 1.5)
                        .offset(y: CGFloat(model.now.timeIntervalSince(from) / 3600) * hourHeight)
                        .allowsHitTesting(false)
                }
            }
        }
        .overlay(alignment: .leading) { Rectangle().fill(Theme.muted.opacity(0.15)).frame(width: 1) }
    }

    private var gridLines: some View {
        VStack(spacing: 0) {
            ForEach(startHour..<endHour, id: \.self) { _ in
                Rectangle().fill(Theme.muted.opacity(0.12)).frame(height: 1)
                    .frame(height: hourHeight, alignment: .top)
            }
        }
        .allowsHitTesting(false)
    }

    private func tap(at point: CGPoint, from: Date, to: Date, calendar: Calendar) {
        let tapped = from.addingTimeInterval(Double(point.y / hourHeight) * 3600)
        guard let todo else { Haptic.choice.play(); open(); return }
        if let fit = Planner.fit(minutes: Int(todo.blockMinutes), at: tapped, items: items,
                                 from: from, to: to, notBefore: isToday ? model.now : nil) {
            commit(todo, fit)
        } else {
            Haptic.soft.play()
        }
    }
}

/// One event on the grid, as a mark rather than a label: a column this narrow can't
/// hold a readable name, and a truncated one ("Stat…") reads as broken. The shape is
/// the point (where the week is busy and free); the name is a tap away, and VoiceOver
/// hears it. Runa's own focus blocks are the accent, other events a raised ink, private
/// time a quiet dashed mark: busy, but never named.
private struct EventBlock: View {
    let block: Planner.Block
    let calendar: Calendar

    var body: some View {
        let focus = block.item.title.hasPrefix("Focus · ")
        let name = block.isPrivate ? "Private" : (focus ? Todo.shownName(String(block.item.title.dropFirst("Focus · ".count))) : block.item.title)
        let shape = RoundedRectangle(cornerRadius: Theme.corner(5), style: .continuous)
        shape
            .fill(focus ? AnyShapeStyle(Theme.accentFill) : AnyShapeStyle(Theme.wash(block.isPrivate ? 0.05 : 0.12)))
            .overlay(shape.strokeBorder(Theme.text.opacity(block.isPrivate ? 0.10 : 0.14),
                                        style: StrokeStyle(lineWidth: 0.5, dash: block.isPrivate ? [2, 2] : [])))
            .accessibilityLabel("\(name), \(Formats.range(block.interval.start, block.interval.end, calendar: calendar))")
    }
}

// MARK: - By task

/// The open to-dos grouped by when they're due: Today (and overdue), This week, Later.
/// Each takes Runa's time in one tap, or a time you pick.
private struct TaskGroups: View {
    let model: RunaModel
    let week: Insights.Week
    let open: (Date) -> Void
    let commit: (Todo, DateInterval) -> Void

    private func gap(_ todo: Todo, today: Date, calendar: Calendar) -> Int {
        todo.due.map { calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: $0)).day ?? 0 } ?? 99
    }

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: model.now)
        let open = model.todos.filter { !$0.done }
        let groups: [(title: String, todos: [Todo])] = [
            ("Today", open.filter { gap($0, today: today, calendar: calendar) <= 0 }),
            ("This week", open.filter { (1...6).contains(gap($0, today: today, calendar: calendar)) }),
            ("Later", open.filter { gap($0, today: today, calendar: calendar) >= 7 }),
        ].filter { !$0.todos.isEmpty }
        VStack(alignment: .leading, spacing: Space.l) {
            if groups.isEmpty {
                Text("Nothing to plan. Add a to-do below.")
                    .font(Theme.sans(.subheadline)).foregroundStyle(.secondary)
            }
            ForEach(groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: Space.s) {
                    SectionHeader(title: group.title)
                    ForEach(group.todos.sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }) { todo in
                        TaskRow(model: model, todo: todo, commit: commit)
                    }
                }
            }
        }
    }
}

/// One to-do in the task list: its name and due, then its time to take or pick.
private struct TaskRow: View {
    let model: RunaModel
    let todo: Todo
    let commit: (Todo, DateInterval) -> Void
    @State private var picking = false

    var body: some View {
        let calendar = Calendar.current
        let planned = model.plannedTodos[todo.name]
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(todo.name).font(Theme.sans(.body, .medium))
                Spacer(minLength: Space.s)
                if let due = todo.due {
                    Text(TodoLoad.dayText(due, now: model.now, calendar: calendar).uppercased())
                        .font(Theme.mono(.caption2, .medium)).foregroundStyle(.secondary)
                }
            }
            if let planned {
                HStack(spacing: Space.s) {
                    Text("● \(TodoLoad.dayText(planned, now: model.now, calendar: calendar).capitalizedFirst) \(Formats.time(planned, calendar: calendar))")
                        .font(Theme.mono(.caption)).foregroundStyle(Theme.accent)
                    Spacer(minLength: Space.s)
                    Button("Move…") { picking = true }
                        .buttonStyle(.plain).font(Theme.sans(.subheadline, .medium)).foregroundStyle(.secondary)
                }
            } else if let slot = model.slots(for: todo, avoiding: []).first {
                HStack(spacing: Space.s) {
                    Text("fits \(TodoLoad.dayText(slot.start, now: model.now, calendar: calendar).capitalizedFirst) \(Formats.time(slot.start, calendar: calendar))")
                        .font(Theme.mono(.caption)).foregroundStyle(.secondary)
                    Spacer(minLength: Space.s)
                    Button("Pick…") { picking = true }
                        .buttonStyle(.plain).font(Theme.sans(.subheadline, .medium)).foregroundStyle(.secondary)
                    PillButton(title: "Plan it") { commit(todo, model.block(for: todo, in: slot)) }
                }
            } else {
                HStack {
                    Text("No free stretch before it's due.").font(Theme.sans(.caption)).foregroundStyle(.secondary)
                    Spacer(minLength: Space.s)
                    Button("Pick…") { picking = true }
                        .buttonStyle(.plain).font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.accent)
                }
            }
        }
        .padding(Space.m)
        .background(RoundedRectangle(cornerRadius: Theme.corner(14), style: .continuous).fill(Theme.wash(0.04)))
        .sheet(isPresented: $picking) {
            PickTimeSheet(model: model, choices: [todo], chosen: todo,
                          suggested: planned ?? model.slots(for: todo, avoiding: []).first?.start,
                          day: planned ?? model.now,
                          moving: planned == nil ? nil : Todo.blockTitle(for: todo.name),
                          confirmTitle: planned == nil ? "Put it on my calendar" : "Move it here") { _, interval in
                if planned == nil { commit(todo, interval) } else { model.push(todo, to: interval) }
            }
        }
    }
}
#endif
