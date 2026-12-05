import AppKit
import RunaCore
import SwiftUI

/// The panel that opens from the menu bar. It shows exactly one thing to do:
/// rate the task you just finished, watch the one running, or start a new one.
struct PanelView: View {
    let model: RunaModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let task = model.needsRating {
                RateView(model: model, task: task).id(task.id)
            } else if let task = model.running {
                RunningView(model: model, task: task)
            } else {
                NewTaskView(model: model)
            }
            Divider()
            TodayView(model: model)
            if let error = model.lastError {
                Text(error).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            FooterView(model: model)
        }
        .padding(16)
        .frame(width: 340)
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
                .font(.system(size: 16))
                .focused($nameFocused)

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("Type")
                HStack(spacing: 6) {
                    ForEach(model.recentCategories, id: \.self) { recent in
                        Chip(title: recent, selected: category == recent) { category = recent }
                    }
                    TextField("new type", text: $category)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11, design: .monospaced))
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
            Text(task.name).font(.system(size: 16))

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let elapsed = context.date.timeIntervalSince(task.start)
                let estimate = Double(task.estimateMinutes * 60)
                let over = elapsed > estimate
                VStack(alignment: .leading, spacing: 8) {
                    Text(Formats.clock(elapsed))
                        .font(.system(size: 34, weight: .light, design: .monospaced))
                        .foregroundStyle(over ? Theme.accent : Color.primary)
                    ProgressLine(fraction: elapsed / estimate, over: over)
                    Text(over ? "Past your \(task.estimateMinutes) min estimate" : "Estimate \(task.estimateMinutes) min")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Button("Discard") { model.discard(task.id) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { model.stop() }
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
            Text(task.name).font(.system(size: 16))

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
        .font(.system(size: 11, design: .monospaced))
    }

    private var minutesText: String {
        if task.isRunning { return "\(task.estimateMinutes)→…" }
        return "\(task.estimateMinutes)→\(task.actualMinutes ?? 0)m"
    }

    private var difficultyText: String {
        "\(task.difficultyBefore)→\(task.difficultyAfter.map { String($0) } ?? "?")"
    }
}

struct FooterView: View {
    let model: RunaModel

    var body: some View {
        HStack(spacing: 12) {
            Button {
                model.openFolder()
            } label: {
                Text((model.folder.path as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .buttonStyle(.plain)
            .help("Open the data folder")

            Spacer()
            Button("Change…") { model.chooseFolder() }.buttonStyle(.plain)
            Button("Quit") { NSApplication.shared.terminate(nil) }.buttonStyle(.plain)
        }
        .font(.system(size: 10, design: .monospaced))
        .foregroundStyle(.secondary)
    }
}
