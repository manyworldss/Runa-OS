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

    /// Shut until you open it, and then it stays the way you left it.
    @AppStorage("showsNoRush") private var showsNoRush = false

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: model.now)
        let open = model.todos.filter { !$0.done && !$0.noRush && !$0.isKept }
        let kept = model.todos.filter(\.isKept)
        let waiting = model.todos.filter { !$0.done && $0.noRush }
        let sortedOpen = open.sorted { (model.todoSlack[$0.id] ?? .infinity) < (model.todoSlack[$1.id] ?? .infinity) }
        let groups: [(title: String, todos: [Todo])] = [
            ("Today", sortedOpen.filter { gap($0, today: today, calendar: calendar) <= 0 }),
            ("This week", sortedOpen.filter { (1...6).contains(gap($0, today: today, calendar: calendar)) }),
            ("Later", sortedOpen.filter { gap($0, today: today, calendar: calendar) >= 7 }),
        ].filter { !$0.todos.isEmpty }
        // The same block and the same rows as Today: when it's due, the name, the tick.
        VStack(alignment: .leading, spacing: Space.m) {
            if groups.isEmpty, waiting.isEmpty, kept.isEmpty {
                Text("Nothing to plan. Tap the mic and say what you need to do.")
                    .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                    .padding(Space.inside)
                    .dayBlock()
            }
            ForEach(groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: group.title, send: SharedList.text(group.todos, calendar: calendar), prominent: true)
                    ForEach(group.todos) { todo in
                        TodoCard(model: model, todo: todo, quiet: true, saysDay: group.title != "Today", planning: true)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, Space.inside)
                .padding(.top, Space.l)
                .padding(.bottom, Space.s)
                .dayBlock()
            }
            if !kept.isEmpty { MakingTimeFor(model: model, todos: kept) }
            if !waiting.isEmpty { noRush(waiting) }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: sortedOpen + kept + waiting)
    }

    /// What can wait, last and folded away. The owner, Dec 27: "It's not that important, but at
    /// the same time, it's still worth mentioning… It's just not something that I want popping in
    /// front of my face." The heading says how many, so nothing on it is out of mind.
    private func noRush(_ todos: [Todo]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptic.choice.play()
                withAnimation(.snappy(duration: 0.3)) { showsNoRush.toggle() }
            } label: {
                HStack(spacing: Space.s) {
                    Text("No rush").font(Theme.said(.headline)).foregroundStyle(Theme.text)
                    Spacer(minLength: Space.s)
                    Text("\(todos.count)")
                        .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                        .contentTransition(.numericText())
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .rotationEffect(.degrees(showsNoRush ? 90 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel("No rush, \(todos.count) to-do\(todos.count == 1 ? "" : "s")")
            .accessibilityValue(showsNoRush ? "Open" : "Closed")
            .accessibilityAddTraits(.isHeader)
            if showsNoRush {
                ForEach(todos) { todo in
                    TodoCard(model: model, todo: todo, quiet: true, saysDay: false)
                        .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, Space.inside)
        .padding(.vertical, Space.s)
        .dayBlock()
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
                            .padding(.vertical, Space.s)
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
            .padding(Space.xs)
            .animation(.snappy(duration: 0.26), value: mode)
            .background(ControlShape().fill(Theme.text.opacity(0.055)))

            Spacer(minLength: Space.s)
        }
    }
}
#endif
