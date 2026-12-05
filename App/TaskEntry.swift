import Foundation
import RunaCore
import SwiftData

/// The stored, iCloud-synced copy of a task.
///
/// CloudKit has rules SwiftData models must follow: every property needs a default
/// value or must be optional, and unique constraints aren't allowed. That's why the
/// app works with the plain `TaskRecord` from RunaCore and converts at the edges.
@Model
final class TaskEntry {
    var uuid: UUID = UUID()
    var name: String = ""
    var category: String = ""
    var estimateMinutes: Int = 30
    var difficultyBefore: Int = 3
    var start: Date = Date()
    var end: Date?
    var actualMinutes: Int?
    var difficultyAfter: Int?

    init(_ record: TaskRecord) {
        uuid = record.id
        update(from: record)
    }

    func update(from record: TaskRecord) {
        name = record.name
        category = record.category
        estimateMinutes = record.estimateMinutes
        difficultyBefore = record.difficultyBefore
        start = record.start
        end = record.end
        actualMinutes = record.actualMinutes
        difficultyAfter = record.difficultyAfter
    }

    var record: TaskRecord {
        TaskRecord(
            id: uuid,
            name: name,
            category: category,
            estimateMinutes: estimateMinutes,
            difficultyBefore: difficultyBefore,
            start: start,
            end: end,
            actualMinutes: actualMinutes,
            difficultyAfter: difficultyAfter
        )
    }
}
