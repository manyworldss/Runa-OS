import SwiftUI

/// Under Groceries, wherever it shows: how your list in Reminders is doing, and one tap to
/// add to it. Said right where you'd need it instead of as a notification: a cue works best
/// at the moment it's for (McDaniel & Einstein, 2000).
struct GroceryLine: View {
    let model: RunaModel
    let name: String
    @State private var adding = false

    var body: some View {
        if let line = model.groceryLine(for: name) {
            Button {
                Haptic.choice.play()
                #if os(iOS)
                // On a to-do, its page has the list, to tick as well as to add to.
                if let todo = model.openTodo(named: name) { model.openTodo = OpenTodo(todo: todo); return }
                #endif
                adding = true
            } label: {
                HStack(spacing: Space.s) {
                    Text(line).contentTransition(.numericText())
                    Image(systemName: "plus.circle").font(.system(size: 14, weight: .medium))
                }
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            // A full-size target without the row growing to fit it.
            .padding(.vertical, -10)
            .accessibilityHint("Opens your grocery list")
            .sheet(isPresented: $adding) { GrocerySheet(model: model) }
            #if DEBUG && os(iOS) && targetEnvironment(simulator)
            .task { if DebugTour.open == "groceries" { try? await Task.sleep(for: .seconds(2)); adding = true } }
            #endif
        }
    }
}

/// What you need from the shop, written down in one go. It goes straight to your list in
/// Reminders, which is where you'll look at it in the shop.
struct GrocerySheet: View {
    let model: RunaModel
    @State private var text = ""
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let known = model.groceries
        let empty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                Text(known.isEmpty ? "What do you need?" : "Anything else?")
                    .font(Theme.said(.title2))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: Space.xs) {
                    TextField("Milk, eggs, bread", text: $text, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(Theme.sans(.title3))
                        .lineLimit(2...8)
                        .focused($focused)
                    Rectangle()
                        .fill(focused ? Theme.accent : Theme.text.opacity(0.15))
                        .frame(height: focused ? 2 : 1)
                }
                HStack(alignment: .center) {
                    Text("Goes to your list in Reminders.")
                        .font(Theme.sans(.footnote))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Space.m)
                    PillButton(title: "Add") {
                        Haptic.success.play()
                        model.addGroceries(text)
                        dismiss()
                    }
                    .disabled(empty)
                    .opacity(empty ? 0.4 : 1)
                }
                if !known.isEmpty {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text("On it now")
                            .font(Theme.sans(.footnote, .medium))
                            .foregroundStyle(Theme.muted)
                        Text(known.joined(separator: ", "))
                            .font(Theme.sans(.body))
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, Space.words)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.l)
        }
        .runaSurface()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task {
            // Once the sheet is up: focusing sooner drops the keyboard on the way.
            try? await Task.sleep(for: .milliseconds(350))
            focused = true
        }
    }
}

#if os(iOS)
/// One from Reminders, with the same tick as a to-do.
struct ReminderRow: View {
    let model: RunaModel
    let reminder: AppleReminder

    var body: some View {
        let when = AppleReminders.when(reminder, now: model.now, calendar: .current)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: Space.s) {
                Menu {
                    Button("Done", systemImage: "checkmark") { Haptic.success.play(); finish() }
                    // One with its own time has one already.
                    if !reminder.hasTime || (reminder.due ?? model.now) < model.now, model.calendarService.hasAccess {
                        Button("Find a time", systemImage: "calendar.badge.plus") { Haptic.success.play(); model.plan(reminder) }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(reminder.name)
                            .font(Theme.sans(.body, .medium))
                            .foregroundStyle(Theme.text)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if let when {
                            Text(when).font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.press)
                Tick(name: reminder.name, act: finish)
            }
            GroceryLine(model: model, name: reminder.name)
        }
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .contain)
    }

    private func finish() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { model.finish(reminder) }
    }
}
#endif

/// The switch in Settings. iOS asks the first time you turn it on; if it's refused, the
/// switch goes back off and says where to change it.
struct RemindersSetting: View {
    let model: RunaModel
    @Bindable var settings: RunaSettings
    @State private var refused = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        let service = model.reminders
        VStack(alignment: .leading, spacing: Space.m) {
            Toggle(isOn: Binding(get: { service.isOn || service.connecting }, set: turn)) {
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text("Use Apple's Reminders")
                    Text("Today's reminders show with your to-dos. Tick one off here and it's done there too. Runa never sends them anywhere.")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .disabled(service.connecting)
            if refused {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Reminders is off for Runa. Turn it on in Settings, then try again.")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open Settings") { if let url = CalendarDeniedNote.settingsURL { openURL(url) } }
                        .buttonStyle(.press)
                        .font(Theme.sans(.subheadline, .semibold))
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: Metrics.target)
                        .contentShape(Rectangle())
                }
            }
            if service.isOn, service.lists.count > 1 {
                Rectangle().fill(Theme.muted.opacity(0.18)).frame(height: 1)
                ForEach(service.lists) { list in
                    Toggle(list.name, isOn: shows(list.id))
                }
            }
        }
    }

    private func turn(_ on: Bool) {
        refused = false
        guard on else { return model.turnOffReminders() }
        Task { refused = await !model.turnOnReminders() }
    }

    /// On unless you've turned it off, so a list you add later shows.
    private func shows(_ id: String) -> Binding<Bool> {
        Binding(get: { !settings.hiddenReminderLists.contains(id) },
                set: { on in if on { settings.hiddenReminderLists.remove(id) } else { settings.hiddenReminderLists.insert(id) } })
    }
}
