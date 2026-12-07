import SwiftUI

/// Exactly one thing to do at a time: rate the task you just finished, watch the
/// one running, or start a new one. Shared by the Mac panel and the iPhone screen.
struct TaskStateView: View {
    let model: RunaModel

    var body: some View {
        if let task = model.needsRating {
            RateView(model: model, task: task).id(task.id)
        } else if let task = model.running {
            RunningView(model: model, task: task)
        } else {
            NewTaskView(model: model)
        }
    }
}

struct NewTaskView: View {
    let model: RunaModel
    @State private var name = ""
    @State private var category = ""
    @State private var estimate = 30
    @State private var difficulty: Int?
    @FocusState private var nameFocused: Bool

    private let estimates = [15, 30, 45, 60, 90, 120]

    private var canStart: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && difficulty != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Theme.label("New task")
            TextField("What are you about to do?", text: $name)
                .textFieldStyle(.plain)
                .font(.system(size: Metrics.title))
                .focused($nameFocused)

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("Type")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(model.recentCategories, id: \.self) { recent in
                            Chip(title: recent, selected: category == recent) { category = recent }
                        }
                        TextField("new type", text: $category)
                            .textFieldStyle(.plain)
                            .font(.system(size: Metrics.chipFont, design: .monospaced))
                            .frame(minWidth: 90)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("Estimate · minutes")
                HStack(spacing: 6) {
                    ForEach(estimates, id: \.self) { minutes in
                        Chip(title: "\(minutes)", selected: estimate == minutes) { estimate = minutes }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("How hard will it be?")
                DifficultyPicker(value: $difficulty)
            }

            HStack {
                Spacer()
                Button("Start", action: start)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canStart)
            }
        }
        .onAppear { nameFocused = true }
    }

    private func start() {
        guard canStart, let difficulty else { return }
        Haptic.firm.play()
        model.start(
            name: name,
            category: category.isEmpty ? "general" : category,
            estimateMinutes: estimate,
            difficultyBefore: difficulty
        )
        name = ""
        category = ""
        estimate = 30
        self.difficulty = nil
    }
}

struct RunningView: View {
    let model: RunaModel
    let task: TaskRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Theme.label("Now · \(task.category)")
            Text(task.name).font(.system(size: Metrics.title))

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let elapsed = context.date.timeIntervalSince(task.start)
                let estimate = Double(task.estimateMinutes * 60)
                let over = elapsed > estimate
                VStack(alignment: .leading, spacing: 8) {
                    Text(Formats.clock(elapsed))
                        .font(.system(size: 34, weight: .light, design: .monospaced))
                        .foregroundStyle(Color.primary)
                    ProgressLine(fraction: elapsed / estimate, over: over)
                    Text(over ? "Over by \(Int((elapsed - estimate) / 60) + 1) min · estimate \(task.estimateMinutes)" : "Estimate \(task.estimateMinutes) min")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Button("Discard") { Haptic.soft.play(); model.discard(task.id) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { Haptic.firm.play(); model.stop() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

/// Shown right after a task ends. Your earlier difficulty guess is deliberately
/// hidden here, so it can't anchor the rating of how hard it actually was.
struct RateView: View {
    let model: RunaModel
    let task: TaskRecord
    @State private var difficulty: Int?
    @State private var minutes: Int

    init(model: RunaModel, task: TaskRecord) {
        self.model = model
        self.task = task
        _minutes = State(initialValue: task.actualMinutes ?? task.estimateMinutes)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Theme.label("Done · \(task.category)")
            Text(task.name).font(.system(size: Metrics.title))

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("Actual minutes")
                HStack(spacing: 10) {
                    Text("\(minutes)").font(.system(size: 24, weight: .light, design: .monospaced))
                    Stepper("Actual minutes", value: $minutes, in: 1...720, step: 5).labelsHidden()
                    Text("estimated \(task.estimateMinutes)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Text("Forgot to stop the timer? Adjust it here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("How hard was it?")
                DifficultyPicker(value: $difficulty)
            }

            HStack {
                Spacer()
                Button("Save") {
                    if let difficulty {
                        Haptic.success.play()
                        model.rate(task.id, difficulty: difficulty, actualMinutes: minutes)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(difficulty == nil)
            }
        }
    }
}

struct TodayView: View {
    let model: RunaModel

    var body: some View {
        let tasks = model.today
        VStack(alignment: .leading, spacing: 8) {
            Theme.label("Today · \(tasks.count) task\(tasks.count == 1 ? "" : "s")  ·  est→actual  ·  diff before→after")
            if tasks.isEmpty {
                Text("Nothing logged yet.").font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(tasks) { task in
                    TaskRow(task: task)
                }
            }
            if let calibration = model.calibration {
                Text(calibration.sentence)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            if let note = model.syncNote {
                Text(note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let error = model.lastError {
                Text(error).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct TaskRow: View {
    let task: TaskRecord

    var body: some View {
        HStack(spacing: 8) {
            Text(Formats.time(task.start, calendar: .current)).foregroundStyle(.secondary)
            Text(task.name).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 4)
            Text(minutesText)
            Text(difficultyText).foregroundStyle(.secondary)
        }
        .font(.system(size: Metrics.row, design: .monospaced))
    }

    private var minutesText: String {
        if task.isRunning { return "\(task.estimateMinutes)→…" }
        return "\(task.estimateMinutes)→\(task.actualMinutes ?? 0)m"
    }

    private var difficultyText: String {
        "\(task.difficultyBefore)→\(task.difficultyAfter.map { String($0) } ?? "?")"
    }
}

/// The timer, now optional. Runa works from your calendar alone; timing a task is
/// there if you want it (with the Lock Screen timer on iPhone), tucked behind one button.
struct OptionalTimerView: View {
    let model: RunaModel
    @State private var open = false

    var body: some View {
        if model.running != nil || model.needsRating != nil {
            TaskStateView(model: model)
        } else if open {
            VStack(alignment: .leading, spacing: 10) {
                NewTaskView(model: model)
                Button("Close") { open = false }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            Button {
                open = true
            } label: {
                Label("Time something", systemImage: "timer")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }
}
