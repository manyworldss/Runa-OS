#if os(iOS)
import SwiftUI

/// Week's **To-dos**: what's open, grouped by when it's for, each with the time Runa has
/// for it. **Days**, the other half of the switch, is the seven lines in `WeekView`.
///
/// Until Dec 22 a day opened on an hour grid you could drag to-dos around on. The owner:
/// "it just doesn't work". A day opens on `DayPeek` now, the same page as from Today. The
/// grid's rules are still in RunaCore (`Planner`), tested, if it comes back.
struct WeekPlanner: View {
    let model: RunaModel

    enum Mode: String, CaseIterable, Identifiable {
        case time = "Days", task = "To-dos"
        var id: String { rawValue }
    }

    private func gap(_ todo: Todo, today: Date, calendar: Calendar) -> Int {
        todo.due.map { calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: $0)).day ?? 0 } ?? 99
    }

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: model.now)
        let open = model.todos.filter { !$0.done }
        let sortedOpen = open.sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }
        let groups: [(title: String, todos: [Todo])] = [
            ("Today", sortedOpen.filter { gap($0, today: today, calendar: calendar) <= 0 }),
            ("This week", sortedOpen.filter { (1...6).contains(gap($0, today: today, calendar: calendar)) }),
            ("Later", sortedOpen.filter { gap($0, today: today, calendar: calendar) >= 7 }),
        ].filter { !$0.todos.isEmpty }
        // The same block and the same rows as Today: when it's due, the name, the tick.
        VStack(alignment: .leading, spacing: Space.s) {
            if groups.isEmpty {
                Text("Nothing to plan. Tap the mic and say what you need to do.")
                    .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                    .padding(Space.l + Space.xs)
                    .dayBlock()
            }
            ForEach(groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: group.title, send: SharedList.text(group.todos, calendar: calendar), prominent: true)
                        .padding(.bottom, Space.xs)
                    ForEach(group.todos) { todo in
                        TodoCard(model: model, todo: todo, quiet: true, saysDay: group.title != "Today", planning: true)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, Space.l + Space.xs)
                .padding(.top, Space.l + 2)
                .padding(.bottom, Space.s)
                .dayBlock()
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: sortedOpen)
    }
}

/// Days / To-dos.
struct PlannerModePicker: View {
    @Binding var mode: WeekPlanner.Mode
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
                                    ControlShape().fill(Theme.accentFill)
                                        .matchedGeometryEffect(id: "pill", in: pill)
                                }
                            }
                            .contentShape(ControlShape())
                    }
                    .buttonStyle(.press)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(3)
            .animation(.snappy(duration: 0.26), value: mode)
            .background(ControlShape().fill(Theme.text.opacity(0.055)))

            Spacer(minLength: Space.s)
        }
    }
}
#endif
