import SwiftUI

/// How a list is doing, under its name wherever it shows, and one tap to open it. Groceries
/// kept in Reminders have their own line (`GroceryLine`).
struct ListLine: View {
    let model: RunaModel
    let name: String

    var body: some View {
        if model.isInReminders(name) {
            GroceryLine(model: model, name: name)
        } else if let todo = model.openTodo(named: name), let line = model.listLine(for: todo) {
            #if os(iOS)
            Button { Haptic.choice.play(); model.openTodo = OpenTodo(todo: todo) } label: {
                HStack(spacing: Space.s) {
                    Text(line).contentTransition(.numericText())
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                }
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .padding(.vertical, -10)
            .accessibilityHint("Opens \(name)")
            #else
            Text(line).font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
            #endif
        }
    }
}

#if os(iOS)
/// What's on a list, on its to-do's page. Tap a thing to tick it; the last one finishes the
/// to-do.
struct ListSection: View {
    let model: RunaModel
    let todo: Todo
    /// The last thing was ticked, so the to-do is done.
    let finished: () -> Void
    @State private var text = ""
    /// The one whose name you're changing.
    @State private var changing: String?
    @State private var newName = ""
    /// You asked for a list on an ordinary to-do.
    @State private var started = false
    @FocusState private var adding: Bool
    @FocusState private var renaming: Bool
    /// A tapped idea glides from its chip to its row.
    @Namespace private var places
    private static let ideasShown = 8

    var body: some View {
        let items = model.list(of: todo)
        let isTheirs = model.isInReminders(todo.name)
        let ideas = model.packIdeas(for: todo)
        let open = started || !items.isEmpty || isTheirs || EventNeeds.isPacking(todo.name) || todo.isList
        VStack(alignment: .leading, spacing: 0) {
            if open {
                HStack(alignment: .center) {
                    Theme.label(Lists.progress(items) ?? (isTheirs ? "Your list in Reminders" : "What's on it"))
                        .contentTransition(.numericText())
                    Spacer()
                    if !items.isEmpty {
                        ShareLink(item: SharedList.list(model.withList(todo), calendar: .current), preview: SharePreview(todo.name)) {
                            Text("Send").font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.accentText)
                                .frame(minHeight: Metrics.target).contentShape(Rectangle())
                        }
                        .buttonStyle(.press)
                    }
                }
                .frame(minHeight: Metrics.target)
                if !items.isEmpty {
                    // Over the first row's own line, and it takes no room.
                    FillRule(done: items.filter(\.done).count, of: items.count).frame(height: 0).zIndex(1)
                }
                ForEach(items) { item in row(item).transition(.landing) }
                field(first: items.isEmpty)
                if isTheirs {
                    Text("Kept in your list in Reminders.")
                        .font(Theme.sans(.footnote)).foregroundStyle(Theme.muted)
                        .padding(.top, Space.s)
                }
                if !ideas.items.isEmpty { suggestions(ideas.from, Array(ideas.items.prefix(Self.ideasShown)), ideas.gemini) }
                if items.contains(where: { !$0.done }) { LockScreenButton(model: model, todo: todo).padding(.top, Space.s) }
            } else {
                Button("Make it a list") {
                    Haptic.choice.play()
                    withAnimation(.snappy(duration: 0.25)) { started = true }
                    adding = true
                }
                .buttonStyle(.press)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: Metrics.target)
            }
        }
        .animation(Motion.settle, value: items)
        #if DEBUG && targetEnvironment(simulator)
        .task { await tour() }
        #endif
    }

    // MARK: A thing on it

    @ViewBuilder private func row(_ item: ListItem) -> some View {
        Group {
            if changing == item.id {
                TextField("Name", text: $newName)
                    .textFieldStyle(.plain)
                    .font(Theme.sans(.body))
                    .focused($renaming)
                    .submitLabel(.done)
                    .onSubmit { finishChanging(item) }
                    .onChange(of: renaming) { _, now in if !now { finishChanging(item) } }
                    .frame(minHeight: Metrics.target)
                    .task { renaming = true }
            } else {
                // The whole row, not just the circle: you're in a shop with one hand free.
                Button { tick(item) } label: {
                    HStack(spacing: Space.m) {
                        Text(item.name)
                            .font(Theme.sans(.body))
                            .foregroundStyle(item.done ? Theme.muted : Theme.text)
                            .strikethrough(item.done, color: Theme.muted)
                            .multilineTextAlignment(.leading)
                            .layoutPriority(1)
                            .glides(item.name, in: places)
                        RunLine(done: item.done)
                        FillCircle(done: item.done)
                    }
                    .frame(minHeight: Metrics.target)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press)
                .accessibilityLabel(item.name)
                .accessibilityValue(item.done ? "Done" : "")
                .accessibilityAddTraits(item.done ? .isSelected : [])
                .contextMenu {
                    if RunaModel.reminderID(item) == nil {
                        Button("Rename", systemImage: "pencil") { newName = item.name; changing = item.id }
                        Button("Remove", systemImage: "trash", role: .destructive) { Haptic.soft.play(); model.remove(item, from: todo) }
                    }
                }
            }
        }
        .hairlineAbove()
    }

    private func tick(_ item: ListItem) {
        (item.done ? Haptic.soft : Haptic.success).play()
        if model.tick(item, on: todo) { finished() }
    }

    private func finishChanging(_ item: ListItem) {
        guard changing == item.id else { return }
        changing = nil
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty, name != item.name { model.rename(item, to: name, on: todo) }
    }

    // MARK: Adding

    /// Return adds it and stays for the next one. Commas split, so a whole list can go in at once.
    private func field(first: Bool) -> some View {
        HStack(spacing: Space.s) {
            TextField(first ? "Ice, plates, candles" : "Add something", text: $text)
                .textFieldStyle(.plain)
                .font(Theme.sans(.body))
                .focused($adding)
                .submitLabel(.next)
                .onSubmit(add)
                .frame(minHeight: Metrics.target)
                .accessibilityLabel("Add to \(todo.name)")
            if !text.trimmingCharacters(in: .whitespaces).isEmpty {
                Button("Add", action: add)
                    .buttonStyle(.press)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(minWidth: Metrics.target, minHeight: Metrics.target, alignment: .trailing)
                    .contentShape(Rectangle())
            }
        }
        .hairlineAbove()
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
    }

    private func add() {
        let said = text
        text = ""
        guard !said.trimmingCharacters(in: .whitespaces).isEmpty else { adding = false; return }
        Haptic.firm.play()
        model.add(said, to: todo)
        adding = true
    }

    /// What you might want, one tap each. Nothing goes on by itself.
    private func suggestions(_ from: String?, _ names: [String], _ gemini: [String]) -> some View {
        let theirs = names.filter(gemini.contains)
        return VStack(alignment: .leading, spacing: Space.s) {
            // It says where it got them: "From your Boston list".
            HStack(spacing: Space.xs) {
                Theme.label(from.map { "From your \($0 == "last" ? "last" : $0) list, and this trip" } ?? "You might want")
                if !theirs.isEmpty {
                    ModelMark(explanation: "Gemini's ideas for this trip: \(theirs.joined(separator: ", ").lowercased()).", source: .gemini)
                }
            }
            WrapRow {
                ForEach(names, id: \.self) { name in
                    Chip(title: "+ \(name)", selected: false) { withAnimation(Motion.settle) { _ = model.put([name], on: todo) } }
                        .glides(name, in: places)
                        .accessibilityLabel("Add \(name)")
                }
            }
        }
        .padding(.top, Space.l)
    }

    #if DEBUG && targetEnvironment(simulator)
    /// `-RunaOpen editor:<name> -RunaTick all`: ticks everything on it, one by one.
    private func tour() async {
        guard DebugTour.argument("editor") == todo.name, UserDefaults.standard.string(forKey: "RunaTick") == "all" else { return }
        for item in model.list(of: todo) where !item.done {
            try? await Task.sleep(for: .seconds(1.5))
            tick(item)
        }
    }
    #endif
}

/// Keeps the list where you can tick it without unlocking the phone, for the shop. Only when
/// you ask: a thing you put on your own Lock Screen isn't a notification.
private struct LockScreenButton: View {
    let model: RunaModel
    let todo: Todo

    var body: some View {
        if LockScreenList.isAllowed {
            let isOn = model.lockScreenList == todo.id
            Button {
                Haptic.firm.play()
                if isOn { LockScreenList.stop(model) } else { LockScreenList.start(todo, model) }
            } label: {
                HStack(spacing: Space.s) {
                    // Its colour lands when it's there.
                    LandingIcon(glyph: .phone, size: 18, picked: isOn)
                    Text(isOn ? "Take off the Lock Screen" : "Keep on the Lock Screen")
                        .contentTransition(.opacity)
                }
                .animation(.easeOut(duration: 0.2), value: isOn)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
        }
    }
}
#endif
