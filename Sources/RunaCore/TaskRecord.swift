import Foundation

/// One task, from the moment it starts to the moment it's rated.
///
/// Difficulty is recorded twice on purpose: `difficultyBefore` is the prediction,
/// `difficultyAfter` is the experience. The gap between them is the data we want.
public struct TaskRecord: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var category: String
    public var estimateMinutes: Int
    /// Predicted difficulty, 1 (easy) to 5 (hard), given before starting.
    public var difficultyBefore: Int
    public var start: Date
    public var end: Date?
    public var actualMinutes: Int?
    /// Experienced difficulty, 1 (easy) to 5 (hard), given after finishing.
    public var difficultyAfter: Int?

    public init(
        id: UUID = UUID(),
        name: String,
        category: String,
        estimateMinutes: Int,
        difficultyBefore: Int,
        start: Date,
        end: Date? = nil,
        actualMinutes: Int? = nil,
        difficultyAfter: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.estimateMinutes = estimateMinutes
        self.difficultyBefore = difficultyBefore
        self.start = start
        self.end = end
        self.actualMinutes = actualMinutes
        self.difficultyAfter = difficultyAfter
    }

    public var isRunning: Bool { end == nil }
    public var needsRating: Bool { end != nil && difficultyAfter == nil }

    /// After minus before. Negative means the task was easier than expected.
    public var difficultyGap: Int? {
        difficultyAfter.map { $0 - difficultyBefore }
    }

    /// Actual time divided by estimated time. Above 1 means it took longer than planned.
    public var timeRatio: Double? {
        guard let actualMinutes, estimateMinutes > 0 else { return nil }
        return Double(actualMinutes) / Double(estimateMinutes)
    }
}
