import SwiftUI

/// A day picked from the week bars, for the sheet.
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
            Theme.label("Coming up")
            Text(headline(calendar: calendar))
                .font(Theme.sans(.body, .medium))
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(Theme.sans(.subheadline))
                .foregroundStyle(.secondary)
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
            return "The week of \(week) looks \(String(format: "%.1f", crunch.change))× your usual."
        }
        return "\(crunch.due.count) things are due the week of \(week)."
    }

    private var detail: String {
        let booked = Insights.hours(crunch.bookedHours)
        let todo = crunch.todoHours > 0 ? " plus \(Insights.hours(crunch.todoHours)) of to-dos" : ""
        return "\(booked) booked\(todo). Doing some of it this week keeps that week from piling up."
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
            VStack(alignment: .leading, spacing: 1) {
                Text(todo.name).font(Theme.sans(.subheadline, .medium))
                if let due = todo.due {
                    Text("due \(due.formatted(.dateTime.weekday(.abbreviated).day()))")
                        .font(Theme.mono(.caption2)).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let planned = placedAt ?? model.plannedTodos[todo.name] {
                Text("Planned \(Formats.time(planned, calendar: calendar)) \(planned.formatted(.dateTime.weekday(.abbreviated)))")
                    .font(Theme.mono(.caption)).foregroundStyle(.secondary)
            } else if let slot = model.slots(for: todo, avoiding: []).first {
                Button("Plan \(slot.start.formatted(.dateTime.weekday(.abbreviated))) \(Formats.time(slot.start, calendar: calendar))") {
                    if model.place(todo, at: slot) != nil {
                        Haptic.success.play()
                        placedAt = slot.start
                    }
                }
                .buttonStyle(.plain)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accent)
            }
        }
    }
}

/// "Planned: 5 of 6 done. Not planned: 2 of 7." Your own evidence for Runa's main idea.
struct FollowThroughCard: View {
    let result: FollowThrough

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Theme.label("Last 4 weeks")
            HStack(alignment: .top, spacing: Space.l) {
                column("WITH A TIME", done: result.plannedDone, of: result.planned)
                column("WITHOUT", done: result.unplannedDone, of: result.unplanned)
            }
            Text(sentence)
                .font(Theme.sans(.subheadline))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardFrame()
        .accessibilityElement(children: .combine)
    }

    private func column(_ label: String, done: Int, of total: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(Theme.sans(.caption2)).foregroundStyle(.secondary)
            Text(total == 0 ? "–" : "\(done) of \(total)").font(Theme.mono(.title2, .light))
            Text("done").font(Theme.sans(.caption2)).foregroundStyle(.secondary)
        }
    }

    private var sentence: String {
        guard result.planned > 0, result.unplanned > 0 else {
            return "To-dos you gave a time to, and how many got done."
        }
        let planned = Double(result.plannedDone) / Double(result.planned)
        let unplanned = Double(result.unplannedDone) / Double(result.unplanned)
        if planned > unplanned + 0.15 { return "Giving a to-do a time works for you: more of those got done." }
        if unplanned > planned + 0.15 { return "Planned to-dos aren't getting done more often. Maybe the times Runa suggests don't suit you." }
        return "About the same either way so far."
    }
}

/// One day from the week: its line, and every free stretch with a way to put an open
/// to-do in it. Undo for a few seconds after placing, like everywhere else.
struct DayPeek: View {
    let model: RunaModel
    let day: Date
    @Environment(\.dismiss) private var dismiss
    @State private var placed: (todo: String, eventID: String, start: Date)?

    var body: some View {
        let calendar = Calendar.current
        let line = model.line(for: day)
        let stretches = model.freeStretches(on: day)
        let open = model.todos.filter { !$0.done && model.plannedTodos[$0.name] == nil }
        let isToday = calendar.isDate(day, inSameDayAs: model.now)
        // Read so the sheet redraws the moment the calendar changes (a block freed up).
        let _ = model.calendarService.version
        let items = model.calendarService.items(on: day, excluding: model.settings.excludedCalendarIDs)
            .filter { !$0.isAllDay && (!isToday || $0.end > model.now) }
            .sorted { $0.start < $1.start }
        let blocks = items.filter { $0.title.hasPrefix("Focus · ") }
        let events = items.filter { !$0.title.hasPrefix("Focus · ") }
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Theme.label(day.formatted(.dateTime.weekday(.wide)))
                        Text(day.formatted(.dateTime.day().month(.wide))).font(Theme.sans(.title2))
                    }
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.body, .semibold))
                        .foregroundStyle(Theme.accent)
                }

                // The day in a sentence, with the way through it if it's packed: the
                // card's headline, when the card is about this day.
                if let card = model.currentCard, calendar.isDate(card.forecast.day, inSameDayAs: day) {
                    Text(model.brief(for: card).headline)
                        .font(Theme.sans(.body, .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }

                // The hours sit on the line's own frame, as on the home screen.
                PeekLine(line: line, now: calendar.isDate(day, inSameDayAs: model.now) ? model.now : nil)
                    .overlay(alignment: .bottom) {
                        HStack {
                            Text(Formats.time(line.start, calendar: calendar))
                            Spacer()
                            Text(Formats.time(line.end, calendar: calendar))
                        }
                        .font(Theme.mono(.caption2)).foregroundStyle(.secondary)
                    }

                if let placed {
                    HStack {
                        Text("Put “\(placed.todo)” at \(Formats.time(placed.start, calendar: calendar))")
                            .font(Theme.sans(.subheadline))
                        Spacer()
                        Button("Undo") {
                            Haptic.soft.play()
                            model.unplace(eventID: placed.eventID)
                            withAnimation(.snappy) { self.placed = nil }
                        }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.subheadline, .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(minHeight: 44)
                    }
                    .cardFrame()
                    .transition(.opacity.combined(with: .offset(y: -6)))
                }

                if !blocks.isEmpty {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Theme.label("Your focus blocks")
                        ForEach(blocks, id: \.start) { block in
                            FocusBlockRow(model: model, block: block)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: Space.s) {
                    Theme.label("Free time")
                    if stretches.isEmpty {
                        Text("No free half hour left in your day.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(stretches, id: \.start) { stretch in
                        HStack {
                            Text(Formats.range(stretch.start, stretch.end, calendar: calendar))
                                .font(Theme.mono(.subheadline))
                            Text(Insights.hours(stretch.duration / 3600))
                                .font(Theme.mono(.caption)).foregroundStyle(.secondary)
                            Spacer()
                            if !open.isEmpty {
                                Menu {
                                    ForEach(open) { todo in
                                        Button(todo.name) { place(todo, in: stretch) }
                                    }
                                } label: {
                                    // In the accent, like every other action, so it reads as one.
                                    Text("Plan…")
                                        .font(Theme.sans(.subheadline, .semibold))
                                        .foregroundStyle(Theme.accent)
                                        .frame(minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .menuStyle(.button)
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, Space.xs)
                    }
                    if open.isEmpty && !stretches.isEmpty {
                        Text("No open to-dos to plan. Add one from the home screen.")
                            .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 0) {
                    Theme.label(isToday ? "Still to come" : "On your calendar")
                        .padding(.bottom, Space.s)
                    if events.isEmpty {
                        Text("Nothing booked.").foregroundStyle(.secondary)
                    }
                    ForEach(Array(events.enumerated()), id: \.offset) { _, item in
                        EventRow(model: model, item: item)
                            .padding(.vertical, Space.s + 2)
                            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
                    }
                }
            }
            .padding(Space.l + Space.xs)
        }
        .runaSurface()
        #if os(macOS)
        .frame(width: 380, height: 520)
        #else
        // Half height first, like the to-do editor: the week stays in view behind it.
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        #endif
    }

    private func place(_ todo: Todo, in stretch: DateInterval) {
        let block = model.block(for: todo, in: stretch)
        guard let eventID = model.place(todo, at: block) else { return }
        Haptic.success.play()
        withAnimation(.snappy) { placed = (todo.name, eventID, block.start) }
        let mine = placed?.eventID
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            if placed?.eventID == mine { withAnimation(.snappy) { placed = nil } }
        }
    }
}

/// A focus block Runa put on your calendar, with what you can do about it now: say the
/// to-do is done, or free up the time (the block comes off your calendar, with Undo on
/// the home screen).
private struct FocusBlockRow: View {
    let model: RunaModel
    let block: CalendarItem

    var body: some View {
        let calendar = Calendar.current
        let name = String(block.title.dropFirst("Focus · ".count))
        let todo = model.todos.first { $0.name == name && !$0.done }
        let finished = todo == nil && model.finishedNames.contains(name)
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(Theme.sans(.body, .medium))
                    .foregroundStyle(finished ? Theme.muted : Theme.accent)
                    .strikethrough(finished)
                Text(Formats.range(block.start, block.end, calendar: calendar))
                    .font(Theme.mono(.caption))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: Space.s)
            if let todo {
                Button("Done") { Haptic.success.play(); model.toggleDone(todo) }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(minHeight: 44)
            }
            Button("Free up") { Haptic.soft.play(); model.freeUp(FreeUp(title: block.title, start: block.start)) }
                .buttonStyle(.plain)
                .font(Theme.sans(.subheadline))
                .foregroundStyle(.secondary)
                .frame(minHeight: 44)
        }
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .contain)
    }
}

/// The day's line, still (no breathing): past solid, ahead dashed, a dot at now if
/// it's today. Drawn like the home screen's so it reads the same.
private struct PeekLine: View {
    let line: (events: [DayLine.Event], start: Date, end: Date)
    let now: Date?

    var body: some View {
        let accent = Theme.accent
        let text = Theme.text
        let muted = Theme.muted
        let background = Theme.background
        let look = Theme.look
        Canvas { canvas, size in
            let points = DayLine.points(line.events, from: line.start, to: line.end, phase: 0,
                                        width: size.width, height: size.height, mark: look.mark)
            guard !points.isEmpty else { return }
            func path(_ slice: ArraySlice<DayLine.Point>) -> Path {
                var path = Path()
                path.addLines(slice.map { CGPoint(x: $0.x, y: $0.y) })
                return path
            }
            let split = now.map { now in points.firstIndex { $0.time > now } ?? points.count } ?? 0
            canvas.stroke(path(points[max(split - 1, 0)...]), with: .color(muted),
                          style: StrokeStyle(lineWidth: 1.5 * look.lineScale, lineCap: .round, lineJoin: look.lineJoin, dash: [3, 4]))
            if split > 0 {
                canvas.stroke(path(points[..<split]), with: .color(text.opacity(0.9)),
                              style: StrokeStyle(lineWidth: 2 * look.lineScale, lineCap: .round, lineJoin: look.lineJoin))
            }
            if let now, let bead = DayLine.bead(in: points, at: now) {
                canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 7, y: bead.y - 7, width: 14, height: 14)), with: .color(background))
                canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 5, y: bead.y - 5, width: 10, height: 10)), with: .color(accent))
            }
        }
        .aspectRatio(1 / 0.34, contentMode: .fit)
        .accessibilityLabel(DayLine.summary(line.events, now: now ?? line.start, from: line.start, to: line.end, calendar: .current))
    }
}
