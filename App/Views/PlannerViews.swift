import SwiftUI

/// Week's planner (Dec 15). Testers asked for "a grid view of items like a planner",
/// and the owner chose to make Week that planner, with two ways to see it:
///
/// - By time: the days side by side, the hours down the side, what's booked as blocks.
///   Three days at a time on an iPhone (swipe for the rest), all seven on a wider
///   screen. Tap a free time to plan something there.
/// - By task: your open to-dos as tiles, in Today, This week and Later, each with its
///   planned time or "Find a time".
///
/// Home stays the calm glance at today; this is where you lay the week out. Neither
/// view scores a day or colours it by how busy it is: it shows what's on and what's
/// free, and you decide (Parasuraman, Sheridan & Wickens, 2000). The rules behind the
/// layout are in `Planner`, with tests.
enum WeekMode: String, CaseIterable {
    case byTime = "By time"
    case byTask = "By task"
}

/// The By time / By task switch: two halves of one control, the chosen one filled.
struct WeekModeSwitch: View {
    @Binding var mode: WeekMode

    var body: some View {
        HStack(spacing: 0) {
            ForEach(WeekMode.allCases, id: \.self) { option in
                let selected = option == mode
                Button {
                    Haptic.choice.play()
                    withAnimation(.snappy) { mode = option }
                } label: {
                    Text(option.rawValue)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(selected ? Theme.onAccent : Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if selected { ControlShape().fill(Theme.accentFill) }
                        }
                        .contentShape(ControlShape())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .overlay(ControlShape().strokeBorder(Theme.muted.opacity(0.45), lineWidth: 1))
    }
}

// MARK: - By time

/// The next seven days as columns on one clock. With a to-do picked above, the free
/// times it fits in (before it's due) light up, and a tap in one puts it there; with
/// nothing picked, a tap on a free time opens "Plan it yourself" from that time. A tap
/// on an event or a day's name opens the day.
struct TimeGrid: View {
    let model: RunaModel
    let week: Insights.Week
    let todo: Todo?
    let open: (Date) -> Void
    let place: (Todo, DateInterval) -> Void
    let pick: (Date) -> Void

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var shown: Int { sizeClass == .regular ? 7 : 3 }
    #else
    private let shown = 7
    #endif

    static let hourHeight: CGFloat = 44
    static let headerHeight: CGFloat = 58
    static let gutter: CGFloat = 46

    var body: some View {
        let calendar = Calendar.current
        let windows = week.days.map { model.line(for: $0.day) }
        let hours = Planner.hours(
            from: zip(week.days, windows).map { $1.start.timeIntervalSince(calendar.startOfDay(for: $0.day)) },
            to: zip(week.days, windows).map { $1.end.timeIntervalSince(calendar.startOfDay(for: $0.day)) })
        let height = CGFloat(hours.last - hours.first) * Self.hourHeight
        VStack(alignment: .leading, spacing: Space.s) {
            SectionHeader(title: "Next 7 days", trailing: shown < 7 ? "swipe for more" : nil)
            Text(hint)
                .font(Theme.sans(.caption))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 0) {
                HourGutter(first: hours.first, last: hours.last)
                    .frame(width: Self.gutter, height: height, alignment: .topLeading)
                    .padding(.top, Self.headerHeight)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                            let midnight = calendar.startOfDay(for: day.day)
                            DayColumn(
                                model: model,
                                day: midnight,
                                window: (windows[index].start, windows[index].end),
                                events: model.events(on: day.day),
                                from: midnight.addingTimeInterval(Double(hours.first) * 3600),
                                to: midnight.addingTimeInterval(Double(hours.last) * 3600),
                                bookedMinutes: day.bookedMinutes,
                                isToday: index == 0,
                                due: week.todos.filter { !$0.done && ($0.due.map { calendar.isDate($0, inSameDayAs: day.day) } ?? false) },
                                todo: todo,
                                open: { open(day.day) },
                                place: place,
                                pick: pick
                            )
                            .frame(height: Self.headerHeight + height)
                            .containerRelativeFrame(.horizontal, count: shown, spacing: 0)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }

    private var hint: String {
        if let todo {
            return "Tap a highlighted time to put “\(todo.name)” there, or any free time to pick it yourself."
        }
        return "Tap a free time to plan something there. Tap an event or a day to open it."
    }
}

/// The hours down the side of the grid: "9 AM" level with its line.
private struct HourGutter: View {
    let first: Int
    let last: Int

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(first...last, id: \.self) { hour in
                Text(Formats.hour(hour % 24, calendar: .current))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: TimeGrid.gutter - 8, alignment: .trailing)
                    .offset(y: CGFloat(hour - first) * TimeGrid.hourHeight - 7)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One day: its name and what's due at the top, then its hours.
private struct DayColumn: View {
    let model: RunaModel
    let day: Date
    /// Your day hours (stretched to fit an early or late event): outside them is shaded.
    let window: (start: Date, end: Date)
    let events: [DayLine.Event]
    /// The grid's first and last hour on this day.
    let from: Date
    let to: Date
    let bookedMinutes: Int
    let isToday: Bool
    let due: [Todo]
    let todo: Todo?
    let open: () -> Void
    let place: (Todo, DateInterval) -> Void
    let pick: (Date) -> Void

    var body: some View {
        let calendar = Calendar.current
        let stretches = model.freeStretches(on: day)
        let fitting = todo.map { todo in stretches.filter { Self.fits(todo, $0, calendar: calendar) } } ?? []
        VStack(spacing: 0) {
            header(calendar: calendar)
                .frame(height: TimeGrid.headerHeight)
            GeometryReader { geometry in
                ColumnHours(model: model, window: window, events: events, from: from, to: to,
                            isToday: isToday, fitting: fitting, size: geometry.size)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        let fraction = geometry.size.height > 0 ? Double(location.y / geometry.size.height) : 0
                        tapped(Planner.time(at: fraction, from: from, to: to), fitting: fitting)
                    }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summary(stretches: stretches, calendar: calendar))
            .accessibilityActions {
                ForEach(Array((todo == nil ? stretches : fitting).prefix(4).enumerated()), id: \.offset) { _, stretch in
                    Button(actionName(stretch.start, calendar: calendar)) { tapped(stretch.start, fitting: fitting) }
                }
            }
        }
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.muted.opacity(0.3)).frame(width: 0.5)
        }
    }

    /// The day's name and number; under them what's due, or how much is booked.
    private func header(calendar: Calendar) -> some View {
        Button {
            Haptic.choice.play()
            open()
        } label: {
            VStack(spacing: 1) {
                Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(Theme.mono(.caption2, .medium))
                    .foregroundStyle(isToday ? Theme.accent : Theme.muted)
                Text(day.formatted(.dateTime.day()))
                    .font(Theme.mono(.title3, isToday ? .medium : .light))
                    .foregroundStyle(Theme.text)
                Text(due.isEmpty ? (bookedMinutes > 0 ? Insights.hours(Double(bookedMinutes) / 60) + " booked" : "open") : "\(due.count) due")
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(due.isEmpty ? Theme.muted : Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(headerLabel)
        .accessibilityHint("Opens the day")
    }

    private var headerLabel: String {
        var parts = [day.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                     Insights.hours(Double(bookedMinutes) / 60) + " booked"]
        if !due.isEmpty { parts.append("due: " + due.map(\.name).joined(separator: ", ")) }
        return parts.joined(separator: ", ")
    }

    /// A free stretch a picked to-do can go in: one that starts before the end of the
    /// day it's due.
    private static func fits(_ todo: Todo, _ stretch: DateInterval, calendar: Calendar) -> Bool {
        guard let due = todo.due,
              let after = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: due)) else { return true }
        return stretch.start < after
    }

    /// On an event: open the day. In a highlighted stretch: put the picked to-do there,
    /// starting where you tapped. Anywhere else that's still ahead: plan it yourself
    /// from that time (a clash is said there, not blocked).
    private func tapped(_ time: Date, fitting: [DateInterval]) {
        if events.contains(where: { $0.start <= time && time < $0.end }) {
            Haptic.choice.play()
            open()
            return
        }
        if let todo, let stretch = fitting.first(where: { $0.start.addingTimeInterval(-15 * 60) <= time && time < $0.end }) {
            place(todo, Planner.block(at: time, minutes: max(30, min(todo.plannedMinutes, 120)), in: stretch))
            return
        }
        // The quarter hour you're in still counts; anything before it is gone.
        guard time.addingTimeInterval(15 * 60) > model.now else { return }
        Haptic.choice.play()
        pick(max(time, model.now))
    }

    private func actionName(_ start: Date, calendar: Calendar) -> String {
        let time = Formats.time(start, calendar: calendar)
        return todo.map { "Put \($0.name) at \(time)" } ?? "Plan something at \(time)"
    }

    /// For VoiceOver: what's on, then where it's free.
    private func summary(stretches: [DateInterval], calendar: Calendar) -> String {
        let on = events.prefix(6).map { event -> String in
            let name = event.title.hasPrefix("Focus · ") ? Todo.shownName(String(event.title.dropFirst("Focus · ".count))) : event.title
            return Formats.time(event.start, calendar: calendar) + " " + name
        }
        let free = stretches.prefix(4).map { Formats.range($0.start, $0.end, calendar: calendar) }
        var parts = [day.formatted(.dateTime.weekday(.wide))]
        parts.append(on.isEmpty ? "Nothing booked" : on.joined(separator: ", "))
        if !free.isEmpty { parts.append("Free " + free.joined(separator: ", ")) }
        return parts.joined(separator: ". ")
    }
}

/// The hours of one day: a line each hour, the time outside your day and behind you
/// shaded, the events as blocks (side by side where they overlap), free times a picked
/// to-do fits in lit up, and now as an accent line.
private struct ColumnHours: View {
    let model: RunaModel
    let window: (start: Date, end: Date)
    let events: [DayLine.Event]
    let from: Date
    let to: Date
    let isToday: Bool
    let fitting: [DateInterval]
    let size: CGSize

    var body: some View {
        let hourCount = max(Int((to.timeIntervalSince(from) / 3600).rounded()), 1)
        let lanes = Planner.lanes(events.map { DateInterval(start: $0.start, end: max($0.end, $0.start)) })
        let done = model.finishedNames
        ZStack(alignment: .topLeading) {
            ForEach(0...hourCount, id: \.self) { hour in
                Rectangle()
                    .fill(Theme.muted.opacity(hour == 0 ? 0.35 : 0.18))
                    .frame(width: size.width, height: 0.5)
                    .offset(y: CGFloat(hour) * TimeGrid.hourHeight)
            }
            shade(from, window.start, amount: 0.035)
            shade(window.end, to, amount: 0.035)
            if isToday { shade(from, min(model.now, to), amount: 0.05) }
            ForEach(Array(fitting.enumerated()), id: \.offset) { _, stretch in
                let top = y(stretch.start), bottom = y(stretch.end)
                RoundedRectangle(cornerRadius: Theme.corner(6), style: .continuous)
                    .fill(Theme.accent.opacity(0.14))
                    .overlay(RoundedRectangle(cornerRadius: Theme.corner(6), style: .continuous)
                        .strokeBorder(Theme.accent.opacity(0.6), lineWidth: 1))
                    .frame(width: max(size.width - 4, 0), height: max(bottom - top, 0))
                    .offset(x: 2, y: top)
            }
            ForEach(Array(events.enumerated()), id: \.offset) { index, event in
                let lane = lanes[index]
                let laneWidth = max(size.width - 4, 0) / CGFloat(max(lane.count, 1))
                let top = y(event.start)
                let tall = max(y(event.end) - top - 1, 14)
                EventBlock(event: event, plan: LoopFieldView.isPlan(event.title, done: done),
                           past: event.end <= model.now, height: tall)
                    .frame(width: max(laneWidth - 2, 4), height: tall)
                    .offset(x: 2 + CGFloat(lane.index) * laneWidth, y: top)
            }
            if isToday, model.now > from, model.now < to {
                let line = y(model.now)
                Rectangle()
                    .fill(Theme.accent)
                    .frame(width: size.width, height: 1.5)
                    .offset(y: line - 0.75)
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 7, height: 7)
                    .offset(x: -3.5, y: line - 3.5)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    private func y(_ time: Date) -> CGFloat {
        let span = max(to.timeIntervalSince(from), 60)
        return CGFloat(min(max(time.timeIntervalSince(from) / span, 0), 1)) * size.height
    }

    @ViewBuilder
    private func shade(_ start: Date, _ end: Date, amount: Double) -> some View {
        let top = y(start), bottom = y(end)
        if bottom > top {
            Rectangle()
                .fill(Theme.text.opacity(amount))
                .frame(width: size.width, height: bottom - top)
                .offset(y: top)
        }
    }
}

/// One event in the grid: its name, and its time when there's room. Planned to-dos in
/// the accent, like everywhere else; the rest in a light ink. Behind you, faded.
private struct EventBlock: View {
    let event: DayLine.Event
    let plan: Bool
    let past: Bool
    let height: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(Theme.corner(6), height / 2), style: .continuous)
        let name = event.title.hasPrefix("Focus · ") ? Todo.shownName(String(event.title.dropFirst("Focus · ".count))) : event.title
        ZStack(alignment: .topLeading) {
            shape.fill(plan ? Theme.accentFill : Theme.text.opacity(0.09))
            if height >= 18 {
                VStack(alignment: .leading, spacing: 0) {
                    Text(name)
                        .font(Theme.sans(.caption2, .medium))
                        .lineLimit(height >= 44 ? 2 : 1)
                    if height >= 36 {
                        Text(Formats.time(event.start, calendar: .current))
                            .font(Theme.mono(.caption2))
                            .opacity(0.7)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(plan ? Theme.onAccent : Theme.text)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
            }
        }
        .opacity(past ? 0.45 : 1)
    }
}

// MARK: - By task

/// Open to-dos as tiles in Today, This week and Later (see `Planner.groups`): two
/// across on an iPhone, more on a wider screen.
struct TaskTiles: View {
    let model: RunaModel
    let find: (Todo) -> Void

    var body: some View {
        let groups = Planner.groups(model.todos, planned: model.plannedTodos, now: model.now, calendar: .current)
        VStack(alignment: .leading, spacing: Space.l) {
            if groups.isEmpty {
                VStack(alignment: .leading, spacing: Space.s) {
                    SectionHeader(title: "To-dos")
                    Text("Nothing open. Add a to-do on Today and it shows up here to plan.")
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ForEach(groups, id: \.group) { entry in
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: entry.group.rawValue, trailing: "\(entry.todos.count)")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Space.s, alignment: .top)],
                              alignment: .leading, spacing: Space.s) {
                        ForEach(entry.todos) { todo in
                            TaskTile(model: model, todo: todo, find: find)
                        }
                    }
                }
            }
            WeekReceipt(model: model)
        }
        .animation(.snappy, value: model.todos.map(\.id))
    }
}

/// One to-do: tick it off, its name, how long and when it's due, then when it's
/// planned, or "Find a time".
private struct TaskTile: View {
    let model: RunaModel
    let todo: Todo
    let find: (Todo) -> Void

    var body: some View {
        let calendar = Calendar.current
        let planned = model.plannedTodos[todo.name]
        let tight = model.todoSlack[todo.id].map { Insights.isTight(todo, slack: $0) } ?? false
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top) {
                Button {
                    Haptic.success.play()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { model.toggleDone(todo) }
                } label: {
                    ControlShape.tick
                        .strokeBorder(Theme.muted.opacity(0.7), lineWidth: 1.2 * Theme.lineScale)
                        .frame(width: 22, height: 22)
                        .padding(11)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(-11)
                .accessibilityLabel("Mark \(todo.name) done")
                Spacer(minLength: Space.s)
                if tight {
                    Text("TIGHT")
                        .font(Theme.mono(.caption2, .medium))
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel("Tight: little free time before it's due")
                }
            }
            Text(todo.name)
                .font(Theme.sans(.subheadline, .medium))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Text(todo.summary(now: model.now, calendar: calendar))
                .font(Theme.mono(.caption2))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
            if let planned {
                Text(TodoLoad.dayText(planned, now: model.now, calendar: calendar).capitalizedFirst
                     + " " + Formats.time(planned, calendar: calendar))
                    .font(Theme.mono(.caption, .medium))
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Planned " + TodoLoad.dayText(planned, now: model.now, calendar: calendar)
                                        + " at " + Formats.time(planned, calendar: calendar))
            } else {
                Button {
                    Haptic.choice.play()
                    find(todo)
                } label: {
                    Text("Find a time")
                        .font(Theme.sans(.subheadline, .semibold))
                        .foregroundStyle(Theme.accent)
                        .padding(.vertical, Space.s)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -Space.s)
                .accessibilityHint("Opens a time Runa suggests, for you to keep or change")
            }
        }
        .padding(Space.m + 2)
        .frame(maxWidth: .infinity, minHeight: 136, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: Theme.corner(16), style: .continuous).fill(Theme.wash(0.04)))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner(16), style: .continuous)
            .strokeBorder(Theme.text.opacity(0.08), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .transition(.opacity)
    }
}

/// "Done: “Essay”" with Undo (and Free up, if its block is still ahead), for a few
/// seconds after you tick a tile: the tile leaves the list, so it needs a way back.
private struct WeekReceipt: View {
    let model: RunaModel

    var body: some View {
        Group {
            if let recent = model.recentTodo {
                HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                    Text(recent.summary)
                        .font(Theme.sans(.subheadline))
                        .lineLimit(2)
                    Spacer(minLength: Space.s)
                    if let block = recent.freeUp {
                        Button("Free up \(block.label(now: model.now))") {
                            Haptic.soft.play()
                            model.freeUp(block)
                        }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                    }
                    Button("Undo") {
                        Haptic.soft.play()
                        withAnimation(.snappy) { model.undoRecentTodo() }
                    }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accent)
                    .fixedSize()
                }
                .cardFrame()
                .transition(.opacity)
            }
        }
        .animation(.snappy(duration: 0.25), value: model.recentTodo)
    }
}
