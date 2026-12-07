import Foundation

/// Today's tasks drawn as loops, the signature of Runa's screen (and of its icon).
///
/// Each task is one loop: longer tasks make longer loops, harder tasks make wider
/// ones, and every loop breathes slowly. The picture is your actual day, not
/// decoration: a heavy day looks dense, a light one sparse.
public enum LoopField {
    public struct Loop: Equatable, Sendable {
        public var minutes: Double
        public var difficulty: Int
        public var live: Bool

        public init(minutes: Double, difficulty: Int, live: Bool = false) {
            self.minutes = minutes
            self.difficulty = difficulty
            self.live = live
        }
    }

    /// One breath every 10 seconds: about six a minute, the pace of slow, calm breathing.
    public static let breathPeriod: TimeInterval = 10

    /// The loops for one day: finished tasks (most recent 8), plus the running one,
    /// which grows as time passes. An empty day still shows one faint loop.
    public static func loops(for records: [TaskRecord], now: Date) -> [Loop] {
        var loops = records.filter { !$0.isRunning }.suffix(8).map { record in
            Loop(
                minutes: Double(record.actualMinutes ?? record.estimateMinutes),
                difficulty: record.difficultyAfter ?? record.difficultyBefore
            )
        }
        if let running = records.last(where: \.isRunning) {
            let elapsed = max(1, now.timeIntervalSince(running.start) / 60)
            loops.append(Loop(minutes: elapsed, difficulty: running.difficultyBefore, live: true))
        }
        return loops.isEmpty ? [Loop(minutes: 20, difficulty: 2)] : loops
    }

    /// The outline of one loop, as points in a space 1 wide and `height` tall.
    /// All loops meet just past the right edge and fan out to the left.
    ///
    /// - Parameters:
    ///   - index: this loop's position among `count` loops, which sets its angle.
    ///   - phase: the breathing phase in radians; each loop breathes slightly out of step.
    public static func outline(
        of loop: Loop, index: Int, count: Int, phase: Double, height: Double = 0.4, samples: Int = 160
    ) -> [(x: Double, y: Double)] {
        let spread = count <= 1 ? 0 : -11 + Double(index) * (22 / Double(count - 1))
        let angle = spread * .pi / 180
        let difficulty = Double(min(max(loop.difficulty, 1), 5))
        let rx = min(0.44, 0.22 + loop.minutes * 0.0031)
        let breath = 0.85 + 0.15 * sin(phase + Double(index) * 1.3)
        let ry = (3 + difficulty * 5) * breath * 0.004
        let meetX = 1.0, meetY = height / 2
        return (0...samples).map { k in
            let a = Double(k) / Double(samples) * 2 * .pi
            let lx = -rx + rx * cos(a), ly = ry * sin(a)
            return (meetX + lx * cos(angle) - ly * sin(angle), meetY + lx * sin(angle) + ly * cos(angle))
        }
    }

    /// How strongly a finished loop is drawn: harder tasks are a little more present.
    public static func opacity(of loop: Loop) -> Double {
        loop.live ? 1 : 0.3 + Double(min(max(loop.difficulty, 1), 5)) * 0.1
    }
}
