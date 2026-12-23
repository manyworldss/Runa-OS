#if os(macOS)
import SwiftUI

/// One optional evening question, answered with a single tap: "How heavy did today
/// feel?" It's the only thing Runa asks after the fact, and only because it's how the
/// light / steady / heavy thresholds tune to you. Skipping is one tap too.
/// (Events aren't asked about afterwards: you say how hard they are ahead of time.)
///
/// Mac only since Dec 22. On the iPhone all it did that you could see was count toward
/// "0/14 rated", and the owner called that pointless.
struct CheckInView: View {
    let model: RunaModel

    var body: some View {
        if let day = model.dayToRate {
            Prompt(
                label: "Today",
                question: "How heavy did today feel?",
                onRate: { model.rateDay(day, $0) }
            )
        }
    }
}

private struct Prompt: View {
    let label: String
    let question: String
    /// 1–5, or 0 for skip.
    let onRate: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Theme.label(label)
                Spacer()
                Button { Haptic.soft.play(); onRate(0) } label: {
                    Text("Skip")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(.secondary)
                        // 44 pt to tap without making the label row taller: the
                        // extra reaches into the card's padding and the gap below.
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                        .padding(.vertical, -Space.m - 2)
                }
                .buttonStyle(.plain)
            }
            Text(question).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Space.s) {
                ForEach(1...5, id: \.self) { value in
                    Button {
                        Haptic.choice.play()
                        onRate(value)
                    } label: {
                        // As tall as the add bar's easy / medium / hard (44 pt on
                        // iPhone); they were about 30.
                        Text("\(value)")
                            .font(Theme.mono(.subheadline))
                            .frame(maxWidth: .infinity, minHeight: Metrics.target)
                            .background(ControlShape().fill(Theme.look.usesGlass ? Theme.text.opacity(0.045) : Theme.wash(0.05)))
                            .overlay(ControlShape().strokeBorder(Theme.text.opacity(0.14), lineWidth: 1))
                            .contentShape(ControlShape())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(value) of 5")
                }
            }
            HStack {
                Text("light").font(Theme.sans(.caption2))
                Spacer()
                Text("heavy").font(Theme.sans(.caption2))
            }
            .foregroundStyle(.secondary)
        }
        .cardFrame()
    }
}
#endif
