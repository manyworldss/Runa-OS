import Foundation

/// How well your predictions match reality, across finished and rated tasks.
///
/// Deliberately simple and honest: a median for time (robust to the one task
/// where you forgot to stop the timer), a mean for difficulty, and nothing shown
/// until there are enough tasks to say anything.
public struct Calibration: Equatable, Sendable {
    public static let minimumSample = 5

    public let sampleSize: Int
    /// Median of actual ÷ estimated minutes. 1.3 means tasks usually take 30% longer.
    public let medianTimeRatio: Double
    /// Mean of (difficulty after − difficulty before). Negative means easier than expected.
    public let meanDifficultyGap: Double

    public static func summarize(_ records: [TaskRecord]) -> Calibration? {
        let rated = records.filter { $0.difficultyGap != nil && $0.timeRatio != nil }
        guard rated.count >= minimumSample else { return nil }

        let ratios = rated.compactMap(\.timeRatio).sorted()
        let middle = ratios.count / 2
        let median = ratios.count % 2 == 1
            ? ratios[middle]
            : (ratios[middle - 1] + ratios[middle]) / 2

        let gaps = rated.compactMap(\.difficultyGap)
        let mean = Double(gaps.reduce(0, +)) / Double(gaps.count)

        return Calibration(sampleSize: rated.count, medianTimeRatio: median, meanDifficultyGap: mean)
    }

    public var sentence: String {
        let ratio = String(format: "%.1f", medianTimeRatio)
        let size = abs(meanDifficultyGap)
        let feel: String
        if size < 0.25 {
            feel = "they feel about as hard as you expect"
        } else {
            let direction = meanDifficultyGap < 0 ? "easier" : "harder"
            feel = "they feel \(String(format: "%.1f", size)) points \(direction) than you expect"
        }
        return "So far (\(sampleSize) tasks): tasks usually take \(ratio)× your estimate, and \(feel)."
    }
}
