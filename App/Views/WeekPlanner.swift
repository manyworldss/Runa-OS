#if os(iOS)
import SwiftUI
import TipKit

/// The Week planner. Week opens on **Days**: the seven days as lines on one clock (in
/// WeekView), so the shape of the week reads first. Tapping a day opens `DayDetail`: that
/// day on an hour grid with a 7-day strip to move between days, events in lanes where they
/// overlap, so you can tap the time you want for a picked to-do. **To-dos** groups the
/// to-dos by when they're due, each with its time to take or pick.
///
/// Inside a day, one day at full width, not seven narrow columns: a phone can't hold seven
/// readable days, and one day can, with names and room to tap (Apple's iPhone Calendar makes
/// the same choice). The strip keeps the week comparable. The layout rules live in `Planner`
/// (tested), not here, and nothing goes on the calendar without a tap.
struct WeekPlanner: View {
    let model: RunaModel
    let week: Insights.Week
    @Binding var mode: Mode
    /// The to-do picked in the chips above, to place by tapping a time.
    let todo: Todo?
    let open: (Date) -> Void
    let commit: (Todo, DateInterval) -> Void
    /// A Runway draft being looked at: drawn dashed on the grid, marked on the strip.
    var draft: [Runway.Leg] = []
    /// Week draws the switch itself, above the to-do chips (`PlannerModePicker`).
    var showsPicker = true

    enum Mode: String, CaseIterable, Identifiable {
        // Days: the seven lines, with each day's hours one tap in (Dec 18).
        case time = "Days", task = "To-dos"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if showsPicker {
                PlannerModePicker(mode: $mode, hint: mode == .time && todo != nil ? "Tap a time" : nil)
            }
            Group {
                if mode == .time {
                    VStack(alignment: .leading, spacing: Space.m) {
                        if !model.plannedTodos.isEmpty {
                            TipView(DragBlockTip()).runaTip()
                        }
                        DayGrid(model: model, week: week, todo: todo, open: open, commit: commit, draft: draft)
                    }
                    .id(Mode.time)
                } else {
                    TaskGroups(model: model, week: week, open: open, commit: commit)
                        .id(Mode.task)
                }
            }
            .transaction { $0.animation = nil }
        }
    }
}

/// A day's hours, opened from its line on Week: the hour grid with the 7-day strip to
/// move between days. Drag your own blocks, tap a time to place a picked to-do, see a
/// Runway draft dashed. Tap an event or empty time for the day's details.
struct DayDetail: View {
    let model: RunaModel
    let week: Insights.Week
    let day: Date
    let todo: Todo?
    let commit: (Todo, DateInterval) -> Void
    var draft: [Runway.Leg] = []
    @Environment(\.dismiss) private var dismiss
    @State private var peek: PeekDay?

    var body: some View {
        let calendar = Calendar.current
        let index = week.days.firstIndex { calendar.isDate($0.day, inSameDayAs: day) } ?? 0
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let todo {
                            Theme.label("Hour by hour")
                            Text("Tap a time for “\(Todo.shownName(todo.name))”")
                                .font(Theme.sans(.title3, .semibold))
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("Hour by hour")
                                .font(Theme.sans(.title3, .semibold))
                        }
                    }
                    Spacer(minLength: Space.s)
                    Button("Done") { dismiss() }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.body, .semibold))
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: Metrics.target)
                }
                if !model.plannedTodos.isEmpty {
                    TipView(DragBlockTip()).runaTip()
                }
                DayGrid(model: model, week: week, todo: todo, open: { peek = PeekDay(day: $0) },
                        commit: { todo, block in commit(todo, block); dismiss() },
                        draft: draft, initialDay: index)
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.vertical, Space.l)
        }
        .runaSurface()
        .presentationDragIndicator(.visible)
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
    }
}

/// Days / To-dos, and a short hint beside it.
struct PlannerModePicker: View {
    @Binding var mode: WeekPlanner.Mode
    var hint: String? = nil
    @Namespace private var pill

    var body: some View {
        HStack(spacing: Space.s) {
            HStack(spacing: Space.xs) {
                ForEach(WeekPlanner.Mode.allCases) { option in
                    let selected = mode == option
                    Button {
                        guard mode != option else { return }
                        Haptic.choice.play()
                        // No withAnimation: what's below swaps atomically; only the pill slides.
                        mode = option
                    } label: {
                        Text(option.rawValue)
                            .font(Theme.sans(.subheadline, selected ? .medium : .regular))
                            .foregroundStyle(selected ? Theme.onAccent : Theme.muted)
                            .padding(.horizontal, Space.m)
                            .padding(.vertical, 8)
                            .background {
                                if selected {
                                    Capsule().fill(Theme.accentFill)
                                        .matchedGeometryEffect(id: "pill", in: pill)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.press)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(3)
            .animation(.snappy(duration: 0.26), value: mode)
            .background(Capsule().fill(Theme.text.opacity(0.055)))

            Spacer(minLength: Space.s)
            if let hint {
                Text(hint)
                    .font(Theme.sans(.footnote, .medium))
                    .foregroundStyle(Theme.accentText)
            }
        }
    }
}

// MARK: - Hour by hour (inside a day)

/// One day on an hour grid, with a 7-day strip above to move between days. The selected
/// day draws at full width, so events keep their names and there's room to tap a time.
/// The strip carries the week's shape (each day's booked load), so days stay comparable.
private struct DayGrid: View {
    let model: RunaModel
    let week: Insights.Week
    let todo: Todo?
    let open: (Date) -> Void
    let commit: (Todo, DateInterval) -> Void
    var draft: [Runway.Leg] = []
    /// The day to open on (its index in the week).
    var initialDay = 0

    @State private var selected = 0
    private let hourHeight: CGFloat = 52
    private let axisWidth: CGFloat = 34

    var body: some View {
        let calendar = Calendar.current
        let safeIndex = week.days.indices.contains(selected) ? selected : 0
        let day = week.days[safeIndex]
        // For today, include earlier events from the day (dimmed in the column) so evening
        // views still show the real shape of the day instead of a blank grid.
        let items: [CalendarItem] = safeIndex == 0
            ? model.calendarService.items(on: day.day, excluding: model.settings.excludedCalendarIDs, dayEndHour: model.settings.dayEndHour)
                .filter { !$0.isAllDay && !$0.isMedicine }
            : week.itemsByDay[safeIndex]
        let range = Planner.hours(items, day: day.day, dayStartHour: model.settings.dayStartHour,
                                  dayEndHour: model.settings.dayEndHour, calendar: calendar)
        let height = CGFloat(range.end - range.start) * hourHeight
        VStack(alignment: .leading, spacing: Space.m) {
            DayStrip(week: week, selected: $selected,
                     drafted: week.days.map { day in draft.filter { calendar.isDate($0.slot.start, inSameDayAs: day.day) }.count })
            HStack(alignment: .top, spacing: Space.s) {
                HourAxis(start: range.start, end: range.end, hourHeight: hourHeight)
                    .frame(width: axisWidth)
                DayColumn(model: model, day: day.day, items: items,
                          startHour: range.start, endHour: range.end, hourHeight: hourHeight,
                          isToday: safeIndex == 0, todo: todo,
                          open: { open(day.day) }, commit: commit,
                          draft: draft.filter { calendar.isDate($0.slot.start, inSameDayAs: day.day) })
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
            .frame(height: height)
            .padding(Space.m)
            .background(RoundedRectangle(cornerRadius: Theme.corner(20), style: .continuous)
                .fill(Theme.look.usesGlass ? Theme.cardBackground : Theme.wash(0.04)))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(20), style: .continuous)
                .strokeBorder(Theme.text.opacity(0.08), lineWidth: 1))
            // A new day is a new grid, not the last day's events sliding into this one's.
            .id(selected)
            .transaction { $0.animation = nil }
        }
        .onAppear { selected = initialDay }
        #if DEBUG && targetEnvironment(simulator)
        .onAppear {
            if let text = UserDefaults.standard.string(forKey: "RunaPlannerDay"),
               let index = Int(text), week.days.indices.contains(index) { selected = index }
        }
        #endif
    }
}

/// The seven days as a strip: weekday, date, and a column of how full the day is.
/// Today is marked in the accent; the selected day is picked. Tap to move the grid.
///
/// The columns stand on one baseline, so the week reads as a skyline (Dec 17): until
/// then each day had its own thin bar, and comparing seven separate lengths is much
/// harder than comparing heights on a common scale (Cleveland & McGill, 1984).
private struct DayStrip: View {
    let week: Insights.Week
    @Binding var selected: Int
    /// How many Runway draft blocks each day has.
    var drafted: [Int] = []

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.xs) {
                ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                    DayStripCell(day: day, isToday: index == 0, isSelected: index == selected,
                                 drafted: drafted.indices.contains(index) ? drafted[index] : 0) {
                        // The grid below swaps atomically to the new day; only the strip animates.
                        selected = index
                    }
                }
            }
            .animation(.snappy(duration: 0.2), value: selected)
            HStack(spacing: Space.m) {
                key("Booked", Theme.text.opacity(LoadColumn.booked))
                if week.days.contains(where: { $0.todoMinutes >= 15 }) {
                    key("To-dos", Theme.accent.opacity(LoadColumn.todos))
                }
            }
            .padding(.leading, Space.xs)
            .accessibilityHidden(true)
        }
    }

    private func key(_ label: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Capsule().fill(color).frame(width: 10, height: 6)
            Text(label).font(Theme.sans(.caption, .medium)).foregroundStyle(Theme.muted)
        }
    }
}

/// One day's column: booked time in ink with the day's share of to-do work stacked on
/// top in the accent, as parts of the hours you're awake. The to-do share is the effort
/// Runa spreads over the days before each due date (`TodoLoad`), the same as the day's
/// level counts.
private struct LoadColumn: View {
    let day: DayForecast
    let strong: Bool

    static let height: CGFloat = 30
    static let booked = 0.55
    static let todos = 0.55

    var body: some View {
        let (bookedHeight, todoHeight) = heights
        ZStack(alignment: .bottom) {
            Capsule().fill(Theme.text.opacity(0.055))
            VStack(spacing: 1.5) {
                if todoHeight > 0 {
                    Capsule().fill(Theme.accent.opacity(Self.todos)).frame(height: todoHeight)
                }
                if bookedHeight > 0 {
                    Capsule().fill(Theme.text.opacity(strong ? 0.8 : Self.booked)).frame(height: bookedHeight)
                }
            }
        }
        .frame(width: 10, height: Self.height)
    }

    /// Each part at least 4 points (a sliver still shows), together never over the top.
    /// Uses at least an 8-hour floor for the to-do denominator so late-evening views of
    /// today don't blow up to a 100% solid accent bar.
    private var heights: (CGFloat, CGFloat) {
        guard day.availableMinutes > 0 else { return (0, 0) }
        let available = Double(day.availableMinutes)
        let booked = min(1, Double(day.bookedMinutes) / available)
        let todoBase = day.bookedMinutes == 0 ? max(available, 8 * 60) : available
        let todos = min(1 - booked, Double(day.todoMinutes) / todoBase)
        var bookedHeight = day.bookedMinutes > 0 ? max(4, Self.height * booked) : 0
        var todoHeight = day.todoMinutes >= 15 ? max(4, Self.height * todos) : 0
        if bookedHeight + todoHeight + 1.5 > Self.height, todoHeight > 0 {
            todoHeight = max(4, Self.height - bookedHeight - 1.5)
            bookedHeight = min(bookedHeight, Self.height - todoHeight - 1.5)
        }
        return (bookedHeight, todoHeight)
    }
}

private struct DayStripCell: View {
    let day: DayForecast
    let isToday: Bool
    let isSelected: Bool
    var drafted = 0
    let pick: () -> Void

    var body: some View {
        Button(action: { Haptic.choice.play(); pick() }) {
            VStack(spacing: Space.xs) {
                Text(day.day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(Theme.mono(.caption2, .medium))
                    .foregroundStyle(isToday ? Theme.accentText : .secondary)
                Text(day.day.formatted(.dateTime.day()))
                    .font(Theme.mono(.subheadline, isSelected ? .medium : .light))
                    .foregroundStyle(isSelected ? Theme.text : .secondary)
                LoadColumn(day: day, strong: isSelected)
                    .padding(.top, 2)
            }
            .padding(.vertical, Space.s)
            .padding(.horizontal, Space.xs)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: Theme.corner(14), style: .continuous)
                .fill(isSelected ? (Theme.look.usesGlass ? Theme.cardBackground : Theme.wash(0.08)) : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(14), style: .continuous)
                .strokeBorder(isSelected ? Theme.text.opacity(0.14) : Color.clear, lineWidth: 1))
            // A Runway draft has something on this day: a small dashed accent mark.
            .overlay(alignment: .top) {
                if drafted > 0 {
                    Capsule()
                        .strokeBorder(Theme.accentFill, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                        .background(Capsule().fill(Theme.accentFill.opacity(0.25)))
                        .frame(width: 16, height: 6)
                        .offset(y: -3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(day.day.formatted(.dateTime.weekday(.wide).day().month(.wide))), \(Insights.hours(Double(day.bookedMinutes) / 60)) booked\(day.todoMinutes >= 15 ? ", about \(Insights.hours(Double(day.todoMinutes) / 60)) of to-dos" : "")\(drafted > 0 ? ", \(drafted) in the runway draft" : "")\(isToday ? ", today" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
/// picked to-do where you tap (or opens the day when nothing is picked). Your own focus
/// blocks can be dragged to a new time; while you drag, Runa says what the time runs
/// into (calm words, one accent, no alarm). The drag rule lives in `Planner.moved`.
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
    var draft: [Runway.Leg] = []

    /// The block under the finger: its id, title, original interval, and how far it's moved.
    @State private var dragging: (id: String, title: String, interval: DateInterval, dy: CGFloat)?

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
                    let active = dragging?.id == block.id
                    let past = isToday && block.interval.end <= model.now
                    let movable = todo(for: block) != nil
                    EventBlock(block: block, calendar: calendar, past: past)
                        .frame(width: max(6, width / CGFloat(block.lanes) - 3),
                               height: max(16, CGFloat(block.interval.duration / 3600) * hourHeight - 3))
                        .offset(x: CGFloat(block.lane) * width / CGFloat(block.lanes) + 1.5,
                                y: CGFloat(block.interval.start.timeIntervalSince(from) / 3600) * hourHeight + 1 + (active ? (dragging?.dy ?? 0) : 0))
                        .scaleEffect(active ? 1.03 : 1)
                        .shadow(color: .black.opacity(active ? 0.18 : 0), radius: 6, y: 2)
                        .zIndex(active ? 1 : 0)
                        .onTapGesture { Haptic.choice.play(); open() }
                        .gesture(dragGesture(for: block, from: from, to: to), including: movable ? .all : .none)
                        .contextMenu {
                            // Runa's own blocks only: your real meetings aren't Runa's to change.
                            if block.item.title.hasPrefix("Focus · ") {
                                let name = String(block.item.title.dropFirst("Focus · ".count))
                                if let todo = model.todos.first(where: { $0.name == name && !$0.done }) {
                                    Button("Done", systemImage: "checkmark") {
                                        DragBlockTip().invalidate(reason: .actionPerformed)
                                        Haptic.success.play(); model.toggleDone(todo)
                                    }
                                }
                                Button("Take off calendar", systemImage: "calendar.badge.minus", role: .destructive) {
                                    DragBlockTip().invalidate(reason: .actionPerformed)
                                    Haptic.soft.play()
                                    model.freeUp(FreeUp(title: block.item.title, start: block.item.start))
                                }
                            }
                        }
                }
                // The Runway draft, dashed: where each to-do would go, not on the calendar yet.
                ForEach(draft.filter { $0.slot.end > from && $0.slot.start < to }) { leg in
                    DraftBlock(leg: leg, calendar: calendar)
                        .frame(width: max(6, width - 2),
                               height: max(16, CGFloat(leg.slot.duration / 3600) * hourHeight - 1))
                        .offset(x: 1, y: CGFloat(leg.slot.start.timeIntervalSince(from) / 3600) * hourHeight)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
                if isToday, model.now >= from, model.now <= to {
                    Rectangle().fill(Theme.accent)
                        .frame(height: 1.5)
                        .offset(y: CGFloat(model.now.timeIntervalSince(from) / 3600) * hourHeight)
                        .allowsHitTesting(false)
                }
                if let drag = dragging {
                    let target = Planner.moved(drag.interval, by: Double(drag.dy / hourHeight) * 3600, from: from, to: to)
                    DragNote(time: Formats.time(target.start, calendar: calendar),
                             clash: OwnTime.clashNote(target, with: items, ignoring: drag.title, calendar: calendar))
                        .frame(maxWidth: .infinity, alignment: .center)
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

    /// Drag a focus block to a new time after a brief hold so vertical scrolling inside
    /// the day sheet is never stolen. `Planner.moved` decides the snapped, clamped landing.
    private func dragGesture(for block: Planner.Block, from: Date, to: Date) -> some Gesture {
        LongPressGesture(minimumDuration: 0.16)
            .sequenced(before: DragGesture(minimumDistance: 4))
            .onChanged { value in
                guard todo(for: block) != nil else { return }
                if case .second(true, let drag) = value {
                    let dy = drag?.translation.height ?? 0
                    if dragging == nil { Haptic.choice.play() }
                    dragging = (block.id, block.item.title, block.interval, dy)
                }
            }
            .onEnded { value in
                guard let todo = todo(for: block) else { dragging = nil; return }
                let dy: CGFloat
                if case .second(true, let drag) = value {
                    dy = drag?.translation.height ?? 0
                } else {
                    dy = 0
                }
                let target = Planner.moved(block.interval, by: Double(dy / hourHeight) * 3600, from: from, to: to)
                dragging = nil
                if target.start != block.interval.start {
                    Haptic.success.play()
                    DragBlockTip().invalidate(reason: .actionPerformed)
                    model.push(todo, to: target)
                }
            }
    }

    /// A focus block Runa can move: it belongs to a to-do that's planned. Other events
    /// open the day instead of moving; Runa doesn't drag your real meetings around.
    private func todo(for block: Planner.Block) -> Todo? {
        guard block.item.title.hasPrefix("Focus · ") else { return nil }
        let name = String(block.item.title.dropFirst("Focus · ".count))
        return model.todos.first { $0.name == name && model.plannedTodos[$0.name] != nil }
    }
}

/// What the time you're dragging to runs into, in calm words: the landing time and either
/// "free" or the overlap. A solid matte capsule (no glass), one accent, no red alarm.
private struct DragNote: View {
    let time: String
    let clash: String?

    var body: some View {
        HStack(spacing: Space.s) {
            Text(time).font(Theme.mono(.caption, .medium))
            Text(clash ?? "free")
                .font(Theme.sans(.caption))
                .foregroundStyle(clash == nil ? Color.secondary : Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(Capsule().fill(Theme.background))
        .overlay(Capsule().strokeBorder(Theme.text.opacity(0.12), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
        .padding(.top, Space.s)
    }
}

/// A Runway draft block: a dashed accent outline on a light accent wash, so it reads as
/// "would go here", not as something already on the calendar (solid accent).
private struct DraftBlock: View {
    let leg: Runway.Leg
    let calendar: Calendar

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(8), style: .continuous)
        shape
            .fill(Theme.accentFill.opacity(0.14))
            .overlay(shape.strokeBorder(Theme.accentFill, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3])))
            .overlay {
                if leg.slot.duration >= 25 * 60 {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(leg.todo.name)
                            .font(Theme.sans(.caption, .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if leg.slot.duration >= 45 * 60 {
                            Text("Runway · " + Formats.range(leg.slot.start, leg.slot.end, calendar: calendar))
                                .font(Theme.mono(.caption2))
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, Space.s)
                    .padding(.vertical, Space.xs)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .accessibilityLabel("Runway draft: \(leg.todo.name), \(Formats.range(leg.slot.start, leg.slot.end, calendar: calendar))")
    }
}

/// One event on the day grid: a raised block with its name (and its time, when tall
/// enough). Runa's own focus blocks are the accent, other events a raised ink, private
/// time a quiet dashed block named only "Private". A block too short for words stays a
/// plain mark; the name is always a tap away and in VoiceOver.
private struct EventBlock: View {
    let block: Planner.Block
    let calendar: Calendar
    var past: Bool = false

    var body: some View {
        let focus = block.item.title.hasPrefix("Focus · ")
        let deadline = block.item.looksLikeDeadline
        let name = block.isPrivate ? "Private" : (focus ? Todo.shownName(String(block.item.title.dropFirst("Focus · ".count))) : block.item.title)
        let tall = block.interval.duration >= 25 * 60
        let shape = RoundedRectangle(cornerRadius: Theme.corner(9), style: .continuous)
        let barColor: Color = focus ? Theme.onAccent.opacity(0.6) : (deadline ? Theme.accent : Theme.text.opacity(past ? 0.25 : 0.45))
        shape
            .fill(focus ? AnyShapeStyle(Theme.accentFill)
                        : AnyShapeStyle(Theme.text.opacity(block.isPrivate ? 0.04 : (past ? 0.045 : 0.085))))
            .overlay(alignment: .leading) {
                if !block.isPrivate {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(barColor)
                        .frame(width: 3)
                        .padding(.vertical, 5)
                        .padding(.leading, 4)
                }
            }
            .overlay {
                if tall {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(name)
                            .font(Theme.sans(.caption, .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .truncationMode(.tail)
                        if block.interval.duration >= 45 * 60 {
                            Text(Formats.range(block.interval.start, block.interval.end, calendar: calendar))
                                .font(Theme.mono(.caption2))
                                .foregroundStyle(focus ? Theme.onAccent.opacity(0.85) : Theme.muted)
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(focus ? Theme.onAccent : (past ? Theme.muted : Theme.text))
                    .padding(.leading, block.isPrivate ? Space.s : Space.m - 1)
                    .padding(.trailing, Space.s)
                    .padding(.vertical, Space.xs + 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .overlay(shape.strokeBorder(Theme.text.opacity(block.isPrivate ? 0.14 : (past ? 0.06 : 0.10)),
                                        style: StrokeStyle(lineWidth: 0.75, dash: block.isPrivate ? [3, 2] : [])))
            .accessibilityLabel("\(name), \(Formats.range(block.interval.start, block.interval.end, calendar: calendar))")
    }
}

// MARK: - To-dos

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
        let sortedOpen = open.sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }
        // Assign distinct preview slots across open to-dos so consecutive rows don't all
        // claim the exact same opening ("fits Today 7:45 PM").
        let suggestedByID: [UUID: DateInterval] = {
            var map: [UUID: DateInterval] = [:]
            var used: [DateInterval] = []
            for todo in sortedOpen where model.plannedTodos[todo.name] == nil {
                if let slot = model.slots(for: todo, avoiding: used).first {
                    map[todo.id] = slot
                    used.append(model.block(for: todo, in: slot))
                }
            }
            return map
        }()
        let groups: [(title: String, todos: [Todo])] = [
            ("Today", sortedOpen.filter { gap($0, today: today, calendar: calendar) <= 0 }),
            ("This week", sortedOpen.filter { (1...6).contains(gap($0, today: today, calendar: calendar)) }),
            ("Later", sortedOpen.filter { gap($0, today: today, calendar: calendar) >= 7 }),
        ].filter { !$0.todos.isEmpty }
        VStack(alignment: .leading, spacing: Space.l) {
            if groups.isEmpty {
                Text("Nothing to plan. Tap the mic to add a to-do.")
                    .font(Theme.sans(.subheadline)).foregroundStyle(.secondary)
            }
            ForEach(groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: Space.s) {
                    SectionHeader(title: group.title, send: SharedList.text(group.todos, calendar: calendar))
                    ForEach(group.todos) { todo in
                        TaskRow(model: model, todo: todo, suggestedSlot: suggestedByID[todo.id], commit: commit)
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
    var suggestedSlot: DateInterval? = nil
    let commit: (Todo, DateInterval) -> Void
    @State private var picking = false
    @State private var editing = false

    var body: some View {
        let calendar = Calendar.current
        let planned = model.plannedTodos[todo.name]
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(todo.name).font(Theme.sans(.body, .medium))
                Spacer(minLength: Space.s)
                if let due = todo.due {
                    Text(TodoLoad.isPastDue(due, now: model.now, calendar: calendar)
                         ? TodoLoad.dueLabel(due, now: model.now, calendar: calendar)
                         : "Due " + TodoLoad.dayText(due, now: model.now, calendar: calendar))
                        .font(Theme.sans(.caption, .medium)).foregroundStyle(.secondary)
                }
                // In sight, not only behind a hold (owner, Dec 18: delete in all areas).
                Menu {
                    actions(planned: planned)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 36, height: 28)
                        .contentShape(Rectangle())
                }
                .menuIndicator(.hidden)
                .accessibilityLabel("More for \(todo.name)")
            }
            if let planned {
                HStack(spacing: Space.s) {
                    Text("● \(TodoLoad.dayText(planned, now: model.now, calendar: calendar).capitalizedFirst) \(Formats.time(planned, calendar: calendar))")
                        .font(Theme.mono(.caption)).foregroundStyle(Theme.accentText)
                    Spacer(minLength: Space.s)
                    Button("Move…") { picking = true }
                        .buttonStyle(.plain).font(Theme.sans(.subheadline, .medium)).foregroundStyle(.secondary)
                }
            } else if let slot = suggestedSlot ?? model.slots(for: todo, avoiding: []).first {
                HStack(spacing: Space.s) {
                    Text("fits \(TodoLoad.dayText(slot.start, now: model.now, calendar: calendar).capitalizedFirst) \(Formats.time(slot.start, calendar: calendar))")
                        .font(Theme.mono(.caption)).foregroundStyle(.secondary)
                    Spacer(minLength: Space.s)
                    Button("Pick…") { picking = true }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: Metrics.target)
                    Button { commit(todo, model.block(for: todo, in: slot)) } label: {
                        Text("Plan")
                            .font(Theme.sans(.subheadline, .semibold))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, Space.l)
                            .frame(minHeight: 36)
                            .accentGlass(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Plan \(todo.name)")
                }
            } else {
                HStack {
                    // A to-do that was due Wed is looked for today, so "before it's due"
                    // made no sense on it; and with 1h 45m free tonight, "no free
                    // stretch" read as false when the stretch was only too short (owner's
                    // recording, Dec 18).
                    Text(noRoomText(calendar: calendar)).font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                    Spacer(minLength: Space.s)
                    Button("Pick…") { picking = true }
                        .buttonStyle(.plain).font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.accentText)
                        .frame(minHeight: Metrics.target)
                }
            }
        }
        .padding(Space.l)
        .background(RoundedRectangle(cornerRadius: Theme.corner(18), style: .continuous)
            .fill(Theme.look.usesGlass ? Theme.cardBackground : Theme.wash(0.04)))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner(18), style: .continuous)
            .strokeBorder(Theme.text.opacity(0.08), lineWidth: 1))
        .contextMenu { actions(planned: planned) }
        .sheet(isPresented: $editing) { TodoEditor(model: model, todo: todo, focusName: false) }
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

    /// Why there's no time to offer, for where `Insights.slots` looked: the week (no due
    /// date), today (due today or past due), or the days before it's due.
    private func noRoomText(calendar: Calendar) -> String {
        guard let due = todo.due else { return "Not enough free time this week." }
        return calendar.startOfDay(for: due) > calendar.startOfDay(for: model.now)
            ? "Not enough free time before it's due."
            : "Not enough free time left today."
    }

    /// The same actions in the ••• menu and on a hold.
    @ViewBuilder
    private func actions(planned: Date?) -> some View {
        Button("Edit", systemImage: "pencil") { editing = true }
        Button("Done", systemImage: "checkmark") { Haptic.success.play(); model.toggleDone(todo) }
        ShareLink(item: SharedList.line(todo, calendar: .current), preview: SharePreview(todo.name)) {
            Label("Send…", systemImage: "square.and.arrow.up")
        }
        if let planned {
            Button("Take off calendar", systemImage: "calendar.badge.minus") {
                Haptic.soft.play()
                model.freeUp(FreeUp(title: Todo.blockTitle(for: todo.name), start: planned))
            }
        }
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) { model.deleteTodo(todo) }
    }
}
#endif
