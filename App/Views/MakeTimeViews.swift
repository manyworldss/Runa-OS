#if os(iOS)
import SwiftUI

// What you're making time for (`MakeTime`): the two questions about it, its page, and its place on
// Week. There's no streak, count or score on any of them.

/// How often, and the best time. The same two on the card after you say it and on its page.
struct MakeTimeChoices: View {
    @Binding var kept: MakeTime

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            ChoiceRow(label: "How often") {
                ForEach(MakeTime.Often.allCases, id: \.self) { often in
                    Chip(title: often.label, selected: kept.often == often) { kept.often = often }
                }
            }
            ChoiceRow(label: "Best time") {
                ForEach(MakeTime.Best.allCases, id: \.self) { best in
                    Chip(title: best.label, selected: kept.best == best) { kept.best = best }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A to-do's page, or the page of something you're making time for. It follows the to-do, so
/// changing it from one to the other changes the page you're on.
struct TodoSheet: View {
    let model: RunaModel
    let open: OpenTodo

    var body: some View {
        let todo = model.todos.first { $0.id == open.todo.id } ?? open.todo
        if todo.isKept, let kept = todo.makeTime {
            MakeTimePage(model: model, todo: todo, kept: kept)
        } else {
            TodoEditor(model: model, todo: open.todo, focusName: open.renaming)
        }
    }
}

/// When you did it, when's next, and how Runa looks for time.
struct MakeTimePage: View {
    let model: RunaModel
    let todo: Todo
    let kept: MakeTime
    @Environment(\.dismiss) private var dismiss
    @State private var choosing = false
    @State private var showsAll = false
    private static let atFirst = 6

    var body: some View {
        let now = model.now, calendar = Calendar.current
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                heading(now, calendar)
                block { next(now) }
                block { MakeTimeChoices(kept: Binding(get: { kept }, set: { new in model.changeMakeTime(todo) { $0 = new } })) }
                days(now, calendar)
                if !kept.did(on: now, calendar: calendar) { doneToday(now) }
                HStack {
                    quiet("Just a to-do") { Haptic.choice.play(); model.stopMakingTime(todo) }
                    Spacer()
                    quiet("Let it go") { Haptic.soft.play(); model.letGo(todo); dismiss() }
                }
            }
            .padding(.horizontal, Space.edge)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.l)
            .animation(.snappy(duration: 0.25), value: todo)
        }
        .runaSurface()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $choosing) {
            let planned = model.plannedTodos[todo.name]
            PickTimeSheet(model: model, choices: [todo], chosen: todo, suggested: planned ?? model.heldTimes.todos[todo.id]?.start, day: planned ?? now,
                          moving: planned == nil ? nil : Todo.blockTitle(for: todo.name),
                          confirmTitle: planned == nil ? "Put it on my calendar" : "Move it here") { _, slot in give(slot) }
        }
    }

    private func heading(_ now: Date, _ calendar: Calendar) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.m) {
                RunaIcon(ThingKind.of(todo.name).glyph, size: 28, kind: ThingKind.of(todo.name)).foregroundStyle(Theme.text)
                EditableName(name: todo.name, font: Theme.said(.title2)) { name in
                    var renamed = todo
                    renamed.name = name
                    model.updateTodo(renamed)
                }
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Space.s)
                Button("Done") { dismiss() }
                    .buttonStyle(.press)
                    .font(Theme.sans(.body, .semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: Metrics.target)
            }
            Text(Pastime.lastTime(kept, now: now, calendar: calendar) ?? "Runa brings it up when there's room for it.")
                .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Space.inside)
    }

    // MARK: Next

    @ViewBuilder private func next(_ now: Date) -> some View {
        Theme.label("Next")
        switch model.nextTime(for: todo) {
        case .planned(let start):
            line(when(start), "On your calendar")
            WrapRow {
                QuietPillButton(title: "Another time") { choosing = true }
                QuietPillButton(title: "Take it off") { Haptic.soft.play(); model.freeUp(FreeUp(title: Todo.blockTitle(for: todo.name), start: start)) }
            }
        case .held(let slot):
            line(when(slot.start) + "?", "Runa is holding this")
            WrapRow {
                PillButton(title: "Plan it") { Haptic.success.play(); give(slot) }
                QuietPillButton(title: "Another time") { choosing = true }
            }
        case .from(let day):
            Text("Runa looks for the next time from \(TodoLoad.dayText(day, now: now, calendar: .current)).").modifier(Said())
            WrapRow { QuietPillButton(title: "Pick a time") { choosing = true } }
        case .none:
            Text("Nothing that fits is free in the next week.").modifier(Said())
            WrapRow { QuietPillButton(title: "Pick a time") { choosing = true } }
        }
    }

    private struct Said: ViewModifier {
        func body(content: Content) -> some View {
            content.font(Theme.sans(.body)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func when(_ date: Date) -> String { (model.opening?.spoken(date) ?? model.whenText(date)).capitalizedFirst }

    private func line(_ words: String, _ note: String) -> some View {
        HStack(spacing: Space.m) {
            RunaIcon(.clock, size: 24).foregroundStyle(Theme.text)
            VStack(alignment: .leading, spacing: Space.hair) {
                Text(words).font(Theme.sans(.body, .medium)).foregroundStyle(Theme.text).contentTransition(.numericText())
                Text(note).font(Theme.sans(.footnote)).foregroundStyle(Theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func give(_ slot: DateInterval) {
        choosing = false
        if model.plannedTodos[todo.name] != nil {
            model.push(todo, to: slot)
        } else if let eventID = model.place(todo, at: slot) {
            model.sayPlanned(todo.name, eventID: eventID, start: slot.start)
        }
    }

    // MARK: The days

    /// Dates, the newest first, and nothing that adds them up: counting something you enjoy makes
    /// it feel like work (Etkin, 2016).
    @ViewBuilder private func days(_ now: Date, _ calendar: Calendar) -> some View {
        let dates = kept.dates(calendar: calendar)
        if !dates.isEmpty {
            block {
                Theme.label(Pastime.whenLabel(todo.name))
                ForEach(dates.prefix(showsAll ? dates.count : Self.atFirst), id: \.self) { day in
                    HStack {
                        Text(Pastime.line(day, now: now, calendar: calendar)).font(Theme.sans(.body)).foregroundStyle(Theme.text)
                        Spacer(minLength: Space.s)
                        if calendar.isDate(day, inSameDayAs: now) {
                            quiet("Undo") { Haptic.soft.play(); model.forget(todo, on: day) }.accessibilityLabel("Take today off")
                        }
                    }
                    .frame(minHeight: Space.xl)
                    .transition(.opacity)
                }
                if dates.count > Self.atFirst, !showsAll { quiet("Show all") { withAnimation(.snappy) { showsAll = true } } }
            }
        }
    }

    private func doneToday(_ now: Date) -> some View {
        Button { Haptic.success.play(); model.note(todo, on: now) } label: {
            Text((Pastime.did(todo.name) ?? "Did it") + " today")
                .font(Theme.sans(.body, .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity, minHeight: Metrics.target + Space.xs)
                .background(ControlShape().fill(Theme.accentFill))
                .contentShape(ControlShape())
        }
        .buttonStyle(.press)
    }

    // MARK: Pieces

    private func block(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.m, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.inside)
            .dayBlock(corner: 20)
    }

    private func quiet(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(title).font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.muted)
                .frame(minHeight: Metrics.target).contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .padding(.horizontal, Space.inside)
    }
}

/// On a to-do's page, when it's something people keep up ("Go for a run") or was one before. Not
/// on one with a day: that day would be lost.
struct MakeTimeOffer: View {
    let model: RunaModel
    let todo: Todo

    var body: some View {
        if todo.due == nil, todo.makeTime != nil || Pastime.couldBe(todo.name) {
            Button {
                Haptic.choice.play()
                model.makeTime(for: todo, todo.makeTime ?? MakeTime(since: model.now, calendar: .current))
            } label: {
                Text(todo.makeTime == nil ? "Make time for this regularly" : "Make time for this again")
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.accentText)
                    .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press)
        }
    }
}

/// On Week, under what has a day.
struct MakingTimeFor: View {
    let model: RunaModel
    let todos: [Todo]

    var body: some View {
        ThingBlock(title: "Making time for") {
            ForEach(Array(todos.enumerated()), id: \.element.id) { index, todo in
                Button { Haptic.choice.play(); model.openTodo = OpenTodo(todo: todo) } label: {
                    ThingLine(name: todo.name, note: todo.makeTime?.summary, time: time(todo), isSet: model.plannedTodos[todo.name] != nil, isFirst: index == 0) {
                        RunaIcon(ThingKind.of(todo.name).glyph, size: 24, kind: ThingKind.of(todo.name)).foregroundStyle(Theme.text)
                    }
                }
                .buttonStyle(.press)
                .accessibilityHint("Opens it")
            }
        }
    }

    private func time(_ todo: Todo) -> String? {
        switch model.nextTime(for: todo) {
        case .planned(let start): Opening.short(start, now: model.now, calendar: .current)
        case .held(let slot): Opening.short(slot.start, now: model.now, calendar: .current) + "?"
        case .from, .none: nil
        }
    }
}
#endif
