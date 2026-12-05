import AppKit
import Foundation
import Observation
import RunaCore

/// App state and file storage. Everything is saved to a folder you choose
/// (ideally your Obsidian vault's Data folder) as tasks.csv plus one Markdown
/// page per day. Nothing leaves your Mac.
@MainActor
@Observable
final class RunaModel {
    private(set) var records: [TaskRecord] = []
    private(set) var folder: URL
    private(set) var lastError: String?
    /// If reading the CSV failed, never save: saving would overwrite your data with an empty list.
    private var loadFailed = false

    /// Updated every 15 seconds; drives the minute count in the menu bar.
    private(set) var now = Date()
    private var ticker: Timer?

    private static let folderKey = "dataFolderPath"

    init() {
        if let path = UserDefaults.standard.string(forKey: Self.folderKey) {
            folder = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            // Application Support needs no permission prompt. Documents, Desktop and
            // iCloud Drive trigger a macOS privacy dialog that blocks the app until
            // answered, and a menu bar app's dialog is easy to miss. Folders you pick
            // in the Change… panel are allowed automatically.
            folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Runa", isDirectory: true)
        }
        load()
        ticker = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.now = Date() }
        }
    }

    /// Whole minutes the running task has been going, for the menu bar.
    var runningMinutes: Int? {
        guard let task = running else { return nil }
        return max(0, Int(now.timeIntervalSince(task.start) / 60))
    }

    // MARK: Derived state

    var csvURL: URL { folder.appendingPathComponent("tasks.csv") }
    var running: TaskRecord? { records.last(where: \.isRunning) }
    var needsRating: TaskRecord? { records.last(where: \.needsRating) }
    var calibration: Calibration? { Calibration.summarize(records) }

    var today: [TaskRecord] {
        records
            .filter { Calendar.current.isDateInToday($0.start) }
            .sorted { $0.start < $1.start }
    }

    /// The last few task types you used, most recent first, so you rarely type one.
    var recentCategories: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for record in records.reversed() where !record.category.isEmpty && !seen.contains(record.category) {
            seen.insert(record.category)
            result.append(record.category)
            if result.count == 4 { break }
        }
        return result
    }

    // MARK: Actions

    func start(name: String, category: String, estimateMinutes: Int, difficultyBefore: Int) {
        guard running == nil, needsRating == nil else { return }
        let record = TaskRecord(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            estimateMinutes: estimateMinutes,
            difficultyBefore: difficultyBefore,
            start: Date()
        )
        records.append(record)
        save(days: [record.start])
    }

    func stop() {
        guard let index = records.lastIndex(where: \.isRunning) else { return }
        let end = Date()
        records[index].end = end
        records[index].actualMinutes = max(1, Int((end.timeIntervalSince(records[index].start) / 60).rounded()))
        save(days: [records[index].start])
    }

    func rate(_ id: UUID, difficulty: Int, actualMinutes: Int) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].difficultyAfter = difficulty
        records[index].actualMinutes = max(1, actualMinutes)
        save(days: [records[index].start])
    }

    func discard(_ id: UUID) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        let day = records[index].start
        records.remove(at: index)
        save(days: [day])
    }

    func openFolder() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folder)
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use This Folder"
        panel.message = "Choose where Runa saves your task data. Tip: the Data folder in your Runa Research vault."
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let destinationHasData = FileManager.default.fileExists(atPath: url.appendingPathComponent("tasks.csv").path)
        folder = url
        UserDefaults.standard.set(url.path, forKey: Self.folderKey)

        if destinationHasData {
            load()
        } else if !loadFailed {
            // Bring the tasks you already have into the new, empty folder.
            save(days: records.map(\.start))
        }
    }

    // MARK: Storage

    private func load() {
        loadFailed = false
        guard FileManager.default.fileExists(atPath: csvURL.path) else {
            records = []
            lastError = nil
            return
        }
        do {
            records = TaskCSV.decode(try String(contentsOf: csvURL, encoding: .utf8))
            lastError = nil
        } catch {
            loadFailed = true
            lastError = "Couldn't read tasks.csv, so saving is paused to protect it. \(error.localizedDescription)"
        }
    }

    private func save(days: [Date]) {
        guard !loadFailed else { return }
        do {
            let calendar = Calendar.current
            let daysFolder = folder.appendingPathComponent("Days", isDirectory: true)
            try FileManager.default.createDirectory(at: daysFolder, withIntermediateDirectories: true)
            try TaskCSV.encode(records, calendar: calendar).write(to: csvURL, atomically: true, encoding: .utf8)

            let uniqueDays = Set(days.map { Formats.day($0, calendar: calendar) })
            for dayKey in uniqueDays {
                guard let sample = days.first(where: { Formats.day($0, calendar: calendar) == dayKey }) else { continue }
                let dayRecords = records.filter { calendar.isDate($0.start, inSameDayAs: sample) }
                let page = DaySummary.markdown(for: sample, records: dayRecords, calendar: calendar)
                try page.write(to: daysFolder.appendingPathComponent("\(dayKey).md"), atomically: true, encoding: .utf8)
            }
            lastError = nil
        } catch {
            lastError = "Couldn't save: \(error.localizedDescription)"
        }
    }
}
