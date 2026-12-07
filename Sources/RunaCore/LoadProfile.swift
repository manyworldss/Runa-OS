import Foundation

/// What Runa has learned about how load feels to you, from optional one-tap ratings.
///
/// Two things are learned:
/// - **Your thresholds.** Each evening you can rate how heavy the day felt (1–5, a
///   single-item rating of mental effort in the style of Paas, 1992). Runa compares
///   those ratings with each day's calendar score and moves the light / steady / heavy
///   cut-offs to where *your* days change, so "heavy" means heavy for you.
/// - **Event weights.** After an event you can rate it too. A kind of event you keep
///   rating as heavy (say, a weekly lab) counts for more of the day; one you rate as
///   light counts for less.
///
/// Both start from general values and move toward yours as ratings arrive, so a few
/// odd days can't swing them (the same shrinkage idea as `TimeMultiplier`).
public struct LoadProfile: Equatable, Sendable {
    public static let generalSteadyFrom = 0.40
    public static let generalHeavyFrom = 0.65
    /// How many days the general thresholds count as.
    public static let thresholdPriorWeight = 7.0
    /// How many ratings the general event weight (1.0) counts as.
    public static let eventPriorWeight = 2.0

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

    /// - Parameters:
    ///   - days: each rated day's calendar score and how heavy it felt (1–5).
    ///   - events: each rated event's kind and how heavy it felt (1–5).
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

        // Event weights: average rating per kind, 3 meaning "normal", shrunk toward 1.0.
        var grouped: [String: [Int]] = [:]
        for event in events where (1...5).contains(event.rating) && !event.kind.isEmpty {
            grouped[event.kind, default: []].append(event.rating)
        }
        var weights: [String: Double] = [:]
        for (kind, ratings) in grouped {
            let count = Double(ratings.count)
            let mean = Double(ratings.reduce(0, +)) / count
            weights[kind] = 1 + (mean - 3) * 0.15 * count / (count + eventPriorWeight)
        }

        return LoadProfile(steadyFrom: steady, heavyFrom: heavy, ratedDays: valid.count, eventWeights: weights)
    }

    /// One line for the card, so you know what the level is based on.
    public var note: String {
        switch ratedDays {
        case 0: return "Using general thresholds. Rate a few evenings and Runa tunes them to you."
        case 1..<7: return "Tuning to you: \(ratedDays) days rated so far, mixed with general thresholds."
        default: return "Tuned to you from \(ratedDays) days you've rated."
        }
    }
}
