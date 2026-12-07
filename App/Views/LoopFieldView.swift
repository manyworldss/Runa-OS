import SwiftUI

/// Runa's signature: today's tasks as thin breathing loops, the same loops as the app
/// icon. Finished tasks are drawn in the text colour; the running task is the one
/// accent-coloured loop and grows as you work. With Reduce Motion on, they hold still.
struct LoopFieldView: View {
    let model: RunaModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Height as a fraction of width.
    private let aspect = 0.4

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let now = context.date
            let phase = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate * 2 * .pi / LoopField.breathPeriod
            let loops = LoopField.loops(for: model.today, now: now)
            Canvas { canvas, size in
                let scale = size.width
                // Finished loops first, so the running one sits on top.
                for (index, loop) in loops.enumerated().sorted(by: { !$0.element.live && $1.element.live }) {
                    let points = LoopField.outline(of: loop, index: index, count: loops.count, phase: phase, height: aspect)
                    var path = Path()
                    path.addLines(points.map { CGPoint(x: $0.x * scale, y: $0.y * scale) })
                    let color = loop.live ? Theme.accent : Color.secondary.opacity(LoopField.opacity(of: loop))
                    canvas.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: loop.live ? 1.5 : 1, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .aspectRatio(1 / aspect, contentMode: .fit)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        let done = model.today.filter { !$0.isRunning }.count
        let running = model.running.map { ", and \($0.name) running" } ?? ""
        return "Today's tasks drawn as loops: \(done) finished\(running)."
    }
}
