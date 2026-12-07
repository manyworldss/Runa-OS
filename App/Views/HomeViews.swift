import SwiftUI

/// The pieces of the home screen, shared by the iPhone and the Mac panel. Every section
/// has the same shape: a small label, then hairline rows. One rhythm down the screen is
/// what makes it feel balanced; the day card is the only filled surface.

/// A section label with an optional reading on the right ("3 open").
struct SectionHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Theme.label(title)
            Spacer()
            if let trailing {
                Text(trailing).font(Theme.mono(.caption2)).foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, Space.s)
    }
}

/// A row with a hairline above it, the same as the Insights list.
private struct Row<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
    }
}

// MARK: - Coming up

/// The rest of today (or tomorrow, from your evening hour), each event with how hard
/// you've said it is. Tap to say: it counts that way straight away, for every event
/// with that title. Private appointments show as "Private" and are never asked about.
struct ScheduleView: View {
    let model: RunaModel
    private let limit = 6

    var body: some View {
        let upcoming = model.upcomingEvents
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: upcoming.title, trailing: upcoming.items.isEmpty ? nil : "\(upcoming.items.count) event\(upcoming.items.count == 1 ? "" : "s")")
            if upcoming.items.isEmpty {
                Row { Text("Nothing else booked.").foregroundStyle(.secondary) }
            }
            ForEach(Array(upcoming.items.prefix(limit).enumerated()), id: \.offset) { _, item in
                Row { EventRow(model: model, item: item) }
            }
            if upcoming.items.count > limit {
                Row {
                    Text("and \(upcoming.items.count - limit) more")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                }
            }
            if !upcoming.items.isEmpty {
                Text("Tap how hard to set it. Runa counts it the way you say, for every event with that name.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.s)
            }
        }
    }
}

private struct EventRow: View {
    let model: RunaModel
    let item: CalendarItem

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
            Spacer(minLength: Space.s)
            if !item.isPrivate {
                DifficultyMenu(current: model.eventDifficulty[item.kindKey]) { choice in
                    Haptic.choice.play()
                    model.setDifficulty(choice, for: item)
                }
            }
        }
        .accessibilityElement(children: .contain)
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
                .foregroundStyle(current == .hard ? Theme.accent : (current == nil ? Theme.muted : Theme.text))
                .padding(.horizontal, Space.s + 2)
                .padding(.vertical, Space.xs)
                .overlay(Capsule().strokeBorder(Theme.muted.opacity(current == nil ? 0.35 : 0.7), lineWidth: 1))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(current.map { "Difficulty: \($0.label). Change" } ?? "Set how hard this is")
    }
}

// MARK: - To-dos

/// What you need to do that isn't on the calendar. Say how hard and how big once;
/// Runa spreads it over the days before it's due and suggests when to do it.
struct TodoListView: View {
    let model: RunaModel
    @State private var adding = false

    var body: some View {
        let open = model.todos.filter { !$0.done }.count
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "To-dos", trailing: open == 0 ? nil : "\(open) open")
            ForEach(model.todos) { todo in
                Row { TodoRow(model: model, todo: todo) }
            }
            Row {
                if adding {
                    AddTodoForm(model: model) { adding = false }
                } else {
                    Button {
                        adding = true
                    } label: {
                        HStack(spacing: Space.s) {
                            Text("+").font(Theme.mono(.body))
                            Text(model.todos.isEmpty ? "Add something you need to do" : "Add a to-do")
                        }
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: adding)
    }
}

private struct TodoRow: View {
    let model: RunaModel
    let todo: Todo

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Button {
                Haptic.success.play()
                model.toggleDone(todo)
            } label: {
                Image(systemName: todo.done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(todo.done ? Theme.accent : Theme.muted)
                    .font(.body)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(todo.done ? "Mark not done" : "Mark done")

            VStack(alignment: .leading, spacing: 2) {
                Text(todo.name)
                    .strikethrough(todo.done)
                    .foregroundStyle(todo.done ? HierarchicalShapeStyle.secondary : HierarchicalShapeStyle.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(todo.summary(now: model.now, calendar: .current))
                    .font(Theme.mono(.caption))
                    .foregroundStyle(todo.difficulty == .hard && !todo.done ? Theme.accent : Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button("Delete", role: .destructive) { model.deleteTodo(todo) }
        }
    }
}

/// Three quick choices and a name. Difficulty starts unselected on purpose: a default
/// would nudge every answer toward it.
private struct AddTodoForm: View {
    let model: RunaModel
    let close: () -> Void

    enum DueChoice: Hashable { case noDate, today, tomorrow, pick }

    @State private var name = ""
    @State private var difficulty: Todo.Difficulty?
    @State private var size: Todo.Size = .medium
    @State private var dueChoice: DueChoice = .noDate
    @State private var picked = Calendar.current.date(byAdding: .day, value: 2, to: Date()) ?? Date()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            TextField("What do you need to do?", text: $name)
                .textFieldStyle(.plain)
                .font(Theme.sans(.body))
                .focused($focused)
                .submitLabel(.done)

            ChoiceRow(label: "How hard") {
                ForEach(Todo.Difficulty.allCases, id: \.self) { level in
                    Chip(title: level.label, selected: difficulty == level) { difficulty = level }
                }
            }
            ChoiceRow(label: "How big") {
                ForEach(Todo.Size.allCases, id: \.self) { option in
                    Chip(title: option.label, selected: size == option) { size = option }
                }
            }
            ChoiceRow(label: "Due") {
                Chip(title: "no date", selected: dueChoice == .noDate) { dueChoice = .noDate }
                Chip(title: "today", selected: dueChoice == .today) { dueChoice = .today }
                Chip(title: "tomorrow", selected: dueChoice == .tomorrow) { dueChoice = .tomorrow }
                Chip(title: "pick", selected: dueChoice == .pick) { dueChoice = .pick }
            }
            if dueChoice == .pick {
                DatePicker("Due", selection: $picked, in: Date()..., displayedComponents: .date)
                    .font(Theme.sans(.callout))
            }
            if dueChoice == .noDate {
                Text("Without a date it's on your list but doesn't count toward any day.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button("Cancel") { close() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                Spacer()
                PillButton(title: "Add") { add() }
                    .disabled(!canAdd)
                    .opacity(canAdd ? 1 : 0.4)
            }
        }
        .onAppear { focused = true }
    }

    private var canAdd: Bool {
        difficulty != nil && !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func add() {
        guard let difficulty, canAdd else { return }
        Haptic.firm.play()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let due: Date? = switch dueChoice {
        case .noDate: nil
        case .today: today
        case .tomorrow: calendar.date(byAdding: .day, value: 1, to: today)
        case .pick: calendar.startOfDay(for: picked)
        }
        model.addTodo(name: name, difficulty: difficulty, size: size, due: due)
        close()
    }
}

private struct ChoiceRow<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs + 2) {
            Theme.label(label)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s) { content }
            }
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
            Text(error).font(Theme.sans(.caption)).foregroundStyle(Theme.accent)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
