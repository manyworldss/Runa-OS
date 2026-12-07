import SwiftUI

/// Runa's signature: today's tasks as breathing loops of characters. Finished tasks
/// are drawn in the text colour; the running task is the one accent-coloured loop and
/// grows as you work. With Reduce Motion on, the loops hold still.
struct LoopFieldView: View {
    let model: RunaModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    #if os(iOS)
    private let fontSize: CGFloat = 9
    #else
    private let fontSize: CGFloat = 8.5
    #endif

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 12, paused: reduceMotion)) { context in
            let now = context.date
            let phase = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate * 2 * .pi / LoopField.breathPeriod
            let field = LoopField.render(LoopField.loops(for: model.today, now: now), phase: phase)
            ZStack(alignment: .topLeading) {
                Text(field.base.joined(separator: "\n")).foregroundStyle(.secondary)
                Text(field.live.joined(separator: "\n")).foregroundStyle(Theme.accent)
            }
            .font(.system(size: fontSize, design: .monospaced))
            .lineSpacing(0)
            .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        let done = model.today.filter { !$0.isRunning }.count
        let running = model.running.map { ", and \($0.name) running" } ?? ""
        return "Today's tasks drawn as loops: \(done) finished\(running)."
    }
}
