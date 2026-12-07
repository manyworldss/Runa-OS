import Foundation

/// Today's tasks drawn as loops of characters, the signature of Runa's screen.
///
/// Each task is one loop: longer tasks make longer loops, harder tasks make fatter
/// ones, and every loop breathes slowly. The running task is drawn separately so
/// the app can colour it with the accent. The picture is your actual day, not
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

    /// Characters from empty to dense.
    static let ramp = Array(" .·:-=+*#%@")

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

    /// Renders the loops as two layers of text rows, each exactly `columns` wide:
    /// `base` for finished tasks and `live` for the running one. Wherever the live
    /// loop draws, the base layer is blank, so the two can be stacked.
    public static func render(_ loops: [Loop], phase: Double, columns: Int = 56, rows: Int = 16) -> (base: [String], live: [String]) {
        // Work in units where a character is 1 wide and 2 tall (roughly a monospaced cell).
        let width = Double(columns), height = Double(rows) * 2
        var base = Array(repeating: Array(repeating: 0.0, count: columns), count: rows)
        var live = base
        // All loops meet just past the right edge and fan out to the left.
        let meetX = width * 1.02, meetY = height / 2
        let samples = 240, reach = 1.5, gain = 5.5

        for (index, loop) in loops.enumerated() {
            let spread = loops.count == 1 ? 0 : -26 + Double(index) * (52 / Double(loops.count - 1))
            let angle = spread * .pi / 180
            let difficulty = Double(min(max(loop.difficulty, 1), 5))
            let rx = min(0.47 * width, (0.23 + loop.minutes * 0.0033) * width)
            let breath = 0.82 + 0.18 * sin(phase + Double(index) * 1.3)
            let ry = (4 + difficulty * 6.5) * breath * 0.3
            let weight = loop.live ? 1 : 0.35 + difficulty * 0.13

            // Each loop marks a cell once (its closest pass), so lines stay thin and
            // only crossings between loops get denser.
            var marks: [Int: Double] = [:]
            for k in 0..<samples {
                let a = Double(k) / Double(samples) * 2 * .pi
                let lx = -rx + rx * cos(a), ly = ry * sin(a)
                let x = meetX + lx * cos(angle) - ly * sin(angle)
                let y = meetY + lx * sin(angle) + ly * cos(angle)
                let r0 = Int((y / 2).rounded(.down)), c0 = Int(x.rounded(.down))
                for r in r0...(r0 + 1) where r >= 0 && r < rows {
                    for c in c0...(c0 + 1) where c >= 0 && c < columns {
                        let distance = hypot(x - Double(c), (y / 2 - Double(r)) * 2)
                        let value = weight * max(0, 1 - distance / reach)
                        marks[r * columns + c] = max(marks[r * columns + c] ?? 0, value)
                    }
                }
            }
            for (cell, value) in marks {
                if loop.live { live[cell / columns][cell % columns] += value }
                else { base[cell / columns][cell % columns] += value }
            }
        }

        func character(_ value: Double) -> Character {
            ramp[min(ramp.count - 1, max(0, Int(value * gain)))]
        }
        var baseRows: [String] = [], liveRows: [String] = []
        for r in 0..<rows {
            var b = "", l = ""
            for c in 0..<columns {
                let lc = character(live[r][c])
                l.append(lc)
                b.append(lc == " " ? character(base[r][c]) : " ")
            }
            baseRows.append(b)
            liveRows.append(l)
        }
        return (baseRows, liveRows)
    }
}
