import SwiftUI

/// A day picked from the week bars, for the sheet.
/// Where "At a time I pick…" starts: the free stretch it was chosen from.
struct PickFrom: Identifiable {
    let id = UUID()
    let start: Date
}

struct PeekDay: Identifiable {
    let day: Date
    var id: Date { day }
}

/// A heavy week further ahead, while there's still room to move things: what's due
/// in it, each with the first free time Runa would suggest now.
struct CrunchCard: View {
    let model: RunaModel
    let crunch: Insights.Crunch

    var body: some View {
        let calendar = Calendar.current
        VStack(alignment: .leading, spacing: Space.s) {
            // "Coming up" is the big things (`ComingUp`), so this has its own words.
            Theme.label("Further ahead")
            Text(headline(calendar: calendar))
                .font(Theme.sans(.body, .medium))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(crunch.due.prefix(4)) { todo in
                DueRow(model: model, todo: todo)
            }
        }
        .cardFrame()
    }

    private func headline(calendar: Calendar) -> String {
        let week = crunch.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        if crunch.change >= 1.3 {
            return "The week of \(week) looks heavier than usual."
        }
        return "The week of \(week) has \(crunch.due.count) things to finish."
    }
}

/// One to-do from the crunch: planned (and when), or the first free time with a tap
/// to put it there.
private struct DueRow: View {
    let model: RunaModel
    let todo: Todo
    @State private var placedAt: Date?

    var body: some View {
        let calendar = Calendar.current
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Space.hair) {
                Text(todo.name).font(Theme.sans(.subheadline, .medium))
                if let due = todo.due {
                    Text("by \(due.formatted(.dateTime.weekday(.abbreviated).day()))")
                        .font(Theme.mono(.caption2)).foregroundStyle(Theme.muted)
                }
            }
            Spacer()
            if let planned = placedAt ?? model.plannedTodos[todo.name] {
                Text("Planned \(Formats.time(planned, calendar: calendar)) \(planned.formatted(.dateTime.weekday(.abbreviated)))")
                    .font(Theme.mono(.caption)).foregroundStyle(Theme.muted)
            } else if let slot = model.todoTimes[todo.id] {
                Button("Plan \(slot.start.formatted(.dateTime.weekday(.abbreviated))) \(Formats.time(slot.start, calendar: calendar))") {
                    if model.place(todo, at: slot) != nil {
                        Haptic.success.play()
                        placedAt = slot.start
                    }
                }
                .buttonStyle(.press)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accentText)
            }
        }
    }
}

/// One day from the week, as one list in the order it happens (`DayEntry`): what's on, what you gave a
/// time, and the free stretches between, each to plan into. What you read is on the left and what
/// you tap is on the right. Each has its picture in its own colour, so you can find the flight
/// without reading the list. The receipt says what went where, with Undo.
struct DayPeek: View {
    let model: RunaModel
    let day: Date
    @Environment(\.dismiss) private var dismiss
    /// Planning it yourself, from a free stretch.
    @State private var pickFrom: PickFrom?
    /// Moving one of yours to a time you pick.
    @State private var moving: Todo?

    private var isToday: Bool { Calendar.current.isDate(day, inSameDayAs: model.now) }
    private var open: [Todo] { model.todos.filter { !$0.done && !$0.noRush && model.plannedTodos[$0.name] == nil } }

    private var rows: [DayEntry] {
        // Read so the sheet redraws the moment the calendar changes (a block freed up).
        _ = model.calendarService.version
        // Medicine is listed here, though the line leaves it out: it takes no time.
        let items = model.calendarService.items(on: day, excluding: model.settings.excludedCalendarIDs,
                                                dayEndHour: model.settings.dayEndHour, includingMedicine: true).filter { !$0.isAllDay }
        return DayEntry.make(items: items, work: model.workKeptClear(on: day), free: model.freeStretches(on: day), now: isToday ? model.now : day)
    }

    private var allDay: [CalendarItem] {
        model.calendarService.items(on: day, excluding: model.settings.excludedCalendarIDs).filter(\.isAllDay)
    }

    var body: some View {
        let rows = rows
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                top(rows)
                #if os(macOS)
                PeekLine(line: model.line(for: day), now: isToday ? model.now : nil, done: model.finishedNames,
                         free: model.freeStretches(on: day).reduce(0.0) { $0 + $1.duration })
                #endif
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(allDay, id: \.title) { item in
                        event(item, time: "All day", isOn: false)
                    }
                    ForEach(rows) { row in
                        self.row(row).transition(.opacity)
                    }
                }
                .animation(.snappy, value: rows)
            }
            .padding(Space.words)
            // So the last rows can come up over the receipt.
            .padding(.bottom, Metrics.target)
        }
        // The sheet covers the page's own receipt, so it has one too.
        .overlay(alignment: .bottom) { ReceiptBar(model: model).padding(Space.m) }
        .runaSurface()
        #if os(macOS)
        .frame(width: 380, height: 520)
        #else
        // Half height first, like the to-do editor: the week stays in view behind it.
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(item: $pickFrom) { from in
            PickTimeSheet(model: model, choices: open, allowsFocus: true, chosen: open.first,
                          suggested: from.start, day: day) { todo, interval in
                guard let eventID = model.place(todo, at: interval) else { return }
                model.sayPlanned(todo?.name ?? Todo.plainFocus, eventID: eventID, start: interval.start)
            }
        }
        .sheet(item: $moving) { todo in
            PickTimeSheet(model: model, choices: [todo], chosen: todo, suggested: model.plannedTodos[todo.name], day: day,
                          moving: Todo.blockTitle(for: todo.name), confirmTitle: "Move it") { _, interval in model.push(todo, to: interval) }
        }
        #endif
    }

    // MARK: The top

    private func top(_ rows: [DayEntry]) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(Theme.said(.title2))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                FigureLine(text: isToday ? "Still to come: " + DayEntry.summary(rows).prefix(1).lowercased() + DayEntry.summary(rows).dropFirst() : DayEntry.summary(rows))
            }
            Spacer(minLength: Space.m)
            Button("Close") { dismiss() }
                .buttonStyle(.press)
                .font(Theme.sans(.body, .semibold))
                .foregroundStyle(Theme.accentText)
        }
    }

    // MARK: Rows

    @ViewBuilder private func row(_ row: DayEntry) -> some View {
        switch row {
        case .event(let item):
            event(item, time: time(row), isOn: isToday && row.isOn(at: model.now))
        case .yours(let item, let name):
            yours(item, name, isOn: isToday && row.isOn(at: model.now))
        case .work:
            DayLineRow(name: "Work", time: time(row), isQuiet: true) { DayTile(glyph: .work, kind: nil) } trailing: { EmptyView() }
        case .free(let stretch):
            free(stretch)
        }
    }

    private func time(_ row: DayEntry) -> String { Formats.range(row.start, row.end, calendar: .current) }

    private func event(_ item: CalendarItem, time: String, isOn: Bool) -> some View {
        let picture = item.picture
        return Menu { EventActions(model: model, item: item, leave: { dismiss() }) } label: {
            DayLineRow(name: item.title, time: time, isOn: isOn) { DayTile(glyph: picture.glyph, kind: picture.kind) } trailing: {
                EventMark(model: model, item: item)
            }
        }
        .menuStyle(.button)
        .buttonStyle(.press)
    }

    private func yours(_ block: CalendarItem, _ name: String, isOn: Bool) -> some View {
        let kind = ThingKind.of(name), todo = model.todos.first { $0.name == name && !$0.done }
        let finished = todo == nil && model.finishedNames.contains(name)
        return HStack(spacing: 0) {
            Menu { choices(block, todo) } label: {
                DayLineRow(name: Todo.shownName(name), time: Formats.range(block.start, block.end, calendar: .current), isOn: isOn && !finished, isDone: finished, hasLine: false) {
                    DayTile(glyph: kind.glyph, kind: kind)
                } trailing: { EmptyView() }
            }
            .menuStyle(.button)
            .buttonStyle(.press)
            if let todo {
                Tick(name: todo.name, color: Theme.line(for: kind)) { model.toggleDone(todo) }
            }
        }
        .hairlineAbove()
    }

    @ViewBuilder private func choices(_ block: CalendarItem, _ todo: Todo?) -> some View {
        if let todo {
            Button("Done", systemImage: "checkmark") { Haptic.success.play(); model.toggleDone(todo) }
            Menu("Another time", systemImage: "clock") {
                ForEach(model.pushOptions(for: todo).prefix(3), id: \.start) { slot in
                    Button(model.whenText(slot.start).capitalizedFirst) { Haptic.success.play(); model.push(todo, to: slot) }
                }
                #if os(iOS)
                Button("Pick a time") { moving = todo }
                #endif
            }
            #if os(iOS)
            Button("Open", systemImage: "square.and.pencil") {
                dismiss()
                Task { @MainActor in
                    // Once this sheet is down: iOS shows one at a time.
                    try? await Task.sleep(for: .milliseconds(500))
                    model.openTodo = OpenTodo(todo: todo)
                }
            }
            #endif
        }
        Button("Take it off my calendar", systemImage: "calendar.badge.minus") {
            Haptic.soft.play()
            model.freeUp(FreeUp(title: block.title, start: block.start))
        }
    }

    private func free(_ stretch: DateInterval) -> some View {
        DayLineRow(name: "\(DayEntry.length(stretch.duration)) free", time: Formats.range(stretch.start, stretch.end, calendar: .current), isQuiet: true) {
            DayTile(glyph: .plan, kind: nil, isOpen: true)
        } trailing: {
            let open = fitting(stretch)
            if !open.isEmpty {
                Menu {
                    ForEach(open) { todo in
                        Button(todo.name) { place(todo, in: stretch) }
                    }
                    #if os(iOS)
                    Divider()
                    Button("At a time I pick…") { pickFrom = PickFrom(start: stretch.start) }
                    #endif
                } label: {
                    Text("Plan")
                        .font(Theme.sans(.subheadline, .semibold))
                        .foregroundStyle(Theme.accentText)
                        .padding(.horizontal, Space.l)
                        .frame(minHeight: 36)
                        .overlay { Capsule().strokeBorder(Theme.text.opacity(0.22), lineWidth: 1) }
                        .frame(minHeight: Metrics.target)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.press)
                .accessibilityLabel("Plan something \(Formats.range(stretch.start, stretch.end, calendar: .current))")
            }
        }
    }

    /// What could go in it, with whatever Runa is holding a time there for first.
    private func fitting(_ stretch: DateInterval) -> [Todo] {
        func isHeld(_ todo: Todo) -> Bool { model.todoTimes[todo.id].map { stretch.contains($0.start) } ?? false }
        return open.filter(isHeld) + open.filter { !isHeld($0) }
    }

    private func place(_ todo: Todo, in stretch: DateInterval) {
        let block = model.block(for: todo, in: stretch)
        guard let eventID = model.place(todo, at: block) else { return }
        Haptic.success.play()
        model.sayPlanned(todo.name, eventID: eventID, start: block.start)
    }
}

/// A picture, a name with its time under it, and room on the right for what you can tap.
private struct DayLineRow<Tile: View, Trailing: View>: View {
    let name: String
    let time: String
    var isOn = false
    var isDone = false
    /// Work, and time that's free: there to read past.
    var isQuiet = false
    /// Off when there's something beside it that the line goes over too.
    var hasLine = true
    @ViewBuilder let tile: Tile
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: Space.m) {
            tile
            VStack(alignment: .leading, spacing: Space.hair) {
                Text(name)
                    .font(Theme.sans(.body, isQuiet ? .regular : .semibold))
                    .foregroundStyle(isQuiet || isDone ? Theme.muted : Theme.text)
                    .strikethrough(isDone)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Space.s) {
                    if isOn { Text("Now").font(Theme.sans(.footnote, .semibold)).foregroundStyle(Theme.accentText) }
                    Text(time).font(Theme.sans(.footnote)).monospacedDigit().foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: Space.s)
            trailing
        }
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .overlay(alignment: .top) { if hasLine { Color.clear.frame(height: 1).hairlineAbove() } }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// The picture on a tile in the colour of what it is. Time that's free has only an outline.
struct DayTile: View {
    let glyph: Glyph
    /// Nil for what has no colour: work, and free time.
    let kind: ThingKind?
    var isOpen = false
    var side: CGFloat = 38
    @ScaledMetric private var scale = 1.0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11 * scale, style: .continuous)
        RunaIcon(glyph, size: side * 0.56, tint: kind == nil ? Theme.muted : nil, strength: kind == nil ? 0.18 : 0.42, kind: kind)
            .foregroundStyle(kind == nil ? Theme.muted : Theme.text)
            .frame(width: side * scale, height: side * scale)
            .background {
                if isOpen {
                    shape.strokeBorder(Theme.text.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                } else {
                    shape.fill(kind.map { Theme.iconGlow(for: $0).opacity(0.2) } ?? Theme.text.opacity(0.07))
                }
            }
            .accessibilityHidden(true)
    }
}

extension CalendarItem {
    /// What it's drawn as: the picture for what it plainly is, or a page of a calendar in the colour
    /// for people when somebody's at the other end of it.
    var picture: (glyph: Glyph, kind: ThingKind) {
        let kind = ThingKind.of(title)
        guard kind == .other else { return (kind.glyph, kind) }
        let hasCompany = Self.isMeeting(title) || title.range(of: #"\bwith\b|\bw/|birthday"#, options: [.regularExpression, .caseInsensitive]) != nil
        return (.calendar, hasCompany ? .call : .other)
    }
}

/// The circle that ticks a planned to-do off, filling as it lands.
struct Tick: View {
    let name: String
    var color: Color? = nil
    let act: () -> Void
    @State private var filled = false

    var body: some View {
        let fill = color ?? Theme.accent
        Button {
            guard !filled else { return }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { filled = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(220))
                Haptic.success.play()
                act()
                filled = false
            }
        } label: {
            ZStack {
                ControlShape.tick.strokeBorder(filled || color != nil ? fill : Theme.muted.opacity(0.7), lineWidth: (color == nil ? 1.2 : 1.8) * Theme.lineScale)
                ControlShape.tick.fill(fill).padding(4).scaleEffect(filled ? 1 : 0.01)
            }
            .frame(width: color == nil ? 22 : 26, height: color == nil ? 22 : 26)
            .frame(width: Metrics.target, height: Metrics.target, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel("Mark \(name) done")
    }
}

#if os(macOS)
/// The day, still (no breathing), in the form you picked: past darker, a mark at now
/// if it's today, drawn like the home screen's so it reads the same.
private struct PeekLine: View {
    let line: DayWindow
    let now: Date?
    var done: Set<String> = []
    /// Free time in stretches of half an hour or more (from now, if it's today), for
    /// the middle of the ring.
    var free: TimeInterval = 0

    var body: some View {
        let ink = DayInk.current
        let calendar = Calendar.current
        Group {
            switch Theme.graphic {
            case .arc:
                let arcData = DayArc.make(events: line.events, from: line.start, to: line.end,
                                          now: now, finishedNames: done, closed: line.closed, calendar: calendar)
                VStack(spacing: Space.xs) {
                    Canvas { canvas, size in
                        DayDrawing.arc(arcData, in: &canvas, rect: CGRect(origin: .zero, size: size), ink: ink)
                    }
                    .frame(height: 148)
                    .overlay(alignment: .bottom) {
                        ArcCentre(big: arcData.primaryFigure, small: arcData.primaryLabel, note: arcData.statusLine)
                            .padding(.bottom, Space.xs)
                    }
                    HStack {
                        Text(Formats.time(line.start, calendar: calendar)).fixedSize()
                        Spacer()
                        Text(Formats.time(line.end, calendar: calendar)).fixedSize()
                    }
                    .font(Theme.mono(.caption2, .medium))
                    .foregroundStyle(Theme.muted)
                }
                .cardFrame()
            case .bar:
                Canvas { canvas, size in
                    let track = DayDrawing.barTrack(width: size.width, y: 14)
                    DayDrawing.bar(line, in: &canvas, track: track, now: now, marker: now != nil, done: done, ink: ink, open: true)
                    DayDrawing.hours(line, in: &canvas, track: track, y: track.maxY + 16, ink: ink)
                }
                .frame(height: 56)
            case .ring:
                Canvas { canvas, size in
                    DayDrawing.ring(line, in: &canvas, rect: CGRect(origin: .zero, size: size), now: now,
                                    marker: now != nil, done: done, ink: ink)
                }
                .frame(height: 204)
                .overlay {
                    RingCentre(big: DayForecast.duration(Int(free / 60)), small: now == nil ? "OPEN" : "OPEN LEFT")
                }
            case .line:
                Canvas { canvas, size in
                    DayDrawing.line(line, in: &canvas, size: size, now: now, done: done, ink: ink)
                }
                .aspectRatio(1 / 0.34, contentMode: .fit)
                // The hours sit on the line's own frame, as on the home screen.
                .overlay(alignment: .bottom) {
                    HStack {
                        Text(Formats.time(line.start, calendar: calendar))
                        Spacer()
                        Text(Formats.time(line.end, calendar: calendar))
                    }
                    .font(Theme.mono(.caption2)).foregroundStyle(Theme.muted)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(DayLine.summary(line.events, now: now ?? line.start, from: line.start, to: line.end, calendar: .current))
    }
}
#endif
