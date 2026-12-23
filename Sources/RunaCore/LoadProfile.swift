import Foundation

/// What Runa has learned about how load feels to you, from optional one-tap ratings.
///
/// Two things are learned:
/// - **Your thresholds.** Each evening you can rate how heavy the day felt (1–5, a
///   single-item rating of mental effort in the style of Paas, 1992). Runa compares
///   those ratings with each day's calendar score and moves the light / steady / heavy
///   cut-offs to where *your* days change, so "heavy" means heavy for you.
/// - **Event weights.** Tap an event and say how hard it is (easy, medium, hard). Runa
///   takes your word: that kind of event (say, a weekly lab) counts for more of the day
///   straight away, or less if you say it's easy. The last thing you said wins.
///
/// Thresholds start from general values and move toward yours as ratings arrive, so a
/// few odd days can't swing them.
///
/// Off since Dec 23: Runa asks neither, so the app uses `general` for everyone.
public struct LoadProfile: Equatable, Sendable {
    public static let generalSteadyFrom = 0.40
    public static let generalHeavyFrom = 0.65
    /// How many days the general thresholds count as.
    public static let thresholdPriorWeight = 7.0

    public let steadyFrom: Double
    public let heavyFrom: Double
    public let ratedDays: Int
    public let eventWeights: [String: Double]

    public static let general = LoadProfile(
        steadyFrom: generalSteadyFrom, heavyFrom: generalHeavyFrom, ratedDays: 0, eventWeights: [:]
    )

    public init(steadyFrom: Double, heavyFrom: Double, ratedDays: Int, eventWeights: [String: Double]) {
        self.steadyFrom = steadyFrom
        self.heavyFrom = heavyFrom
        self.ratedDays = ratedDays
        self.eventWeights = eventWeights
    }

    public func level(for score: Double) -> LoadLevel {
        score >= heavyFrom ? .heavy : score >= steadyFrom ? .steady : .light
    }

    /// 1.0 for events you haven't rated. Between 0.7 and 1.3 otherwise.
    public func weight(for kindKey: String) -> Double {
        eventWeights[kindKey] ?? 1
    }

    /// What a rating (1–5) makes an event count for: 0.7 for 1, 1.0 for 3, 1.3 for 5.
    public static func weight(rating: Int) -> Double {
        1 + (Double(rating) - 3) * 0.15
    }

    /// What saying easy, medium or hard makes an event count for (0.7, 1.0, 1.3).
    public static func weight(for difficulty: Todo.Difficulty) -> Double {
        weight(rating: EventDifficulty.rating(for: difficulty))
    }

    /// - Parameters:
    ///   - days: each rated day's calendar score and how heavy it felt (1–5).
    ///   - events: each event difficulty you've set (1–5, 0 = cleared), oldest first.
    public static func learn(days: [(score: Double, rating: Int)], events: [(kind: String, rating: Int)]) -> LoadProfile {
        // Thresholds: fit "rating ≈ a + b × score" and find where the fitted line crosses
        // 2.5 (light → steady) and 3.5 (steady → heavy).
        var steady = generalSteadyFrom, heavy = generalHeavyFrom
        let valid = days.filter { (1...5).contains($0.rating) }
        let n = Double(valid.count)
        if valid.count >= 3 {
            let meanX = valid.reduce(0) { $0 + $1.score } / n
            let meanY = valid.reduce(0) { $0 + Double($1.rating) } / n
            let covariance = valid.reduce(0) { $0 + ($1.score - meanX) * (Double($1.rating) - meanY) }
            let variance = valid.reduce(0) { $0 + pow($1.score - meanX, 2) }
            // Only learn if busier days really did feel heavier; otherwise keep the general values.
            if variance > 1e-4, covariance > 0 {
                let b = covariance / variance, a = meanY - b * meanX
                let personalSteady = min(max((2.5 - a) / b, 0.10), 0.80)
                let personalHeavy = min(max((3.5 - a) / b, personalSteady + 0.10), 1.20)
                let w = n / (n + thresholdPriorWeight)
                steady = (1 - w) * generalSteadyFrom + w * personalSteady
                heavy = (1 - w) * generalHeavyFrom + w * personalHeavy
            }
        }

        // Event weights: what you last said about each kind of event, taken as given.
        // No averaging or shrinkage: if you say the weekly lab is hard, it counts as hard
        // from now on. 0 (cleared, or skipped) removes the weight.
        var latest: [String: Int] = [:]
        for event in events where !event.kind.isEmpty {
            latest[event.kind] = event.rating
        }
        var weights: [String: Double] = [:]
        for (kind, rating) in latest where (1...5).contains(rating) {
            weights[kind] = weight(rating: rating)
        }

        return LoadProfile(steadyFrom: steady, heavyFrom: heavy, ratedDays: valid.count, eventWeights: weights)
    }

    /// Rated days after which Runa calls the levels tuned to you: by then your own fit
    /// counts for two thirds (14 / (14 + `thresholdPriorWeight`)). The Week screen's ring
    /// counts toward the same number.
    public static let tunedAfter = 14

    /// Whether your ratings have moved the cut-offs at all. They don't with fewer than
    /// three rated days, or while busier days haven't felt heavier (see `learn`): then
    /// the levels are still the general ones, however many days you've rated.
    public var isPersonal: Bool {
        steadyFrom != Self.generalSteadyFrom || heavyFrom != Self.generalHeavyFrom
    }

    public enum Tuning: Equatable, Sendable {
        case general
        case tuning
        case tuned
    }

    /// What the levels are based on right now, said only as strongly as it's true.
    public var tuning: Tuning {
        guard isPersonal else { return .general }
        return ratedDays >= Self.tunedAfter ? .tuned : .tuning
    }

    /// One line for the card, so you know what the level is based on.
    public var note: String {
        switch tuning {
        case .general where ratedDays == 0:
            return "Using general thresholds. Rate a few evenings and Runa tunes them to you."
        case .general:
            return "Using general thresholds. \(ratedDays) day\(ratedDays == 1 ? "" : "s") rated so far."
        case .tuning:
            return "Tuning to you: \(ratedDays) of \(Self.tunedAfter) days rated, mixed with general thresholds."
        case .tuned:
            return "Tuned to you from \(ratedDays) days you've rated."
        }
    }
}
