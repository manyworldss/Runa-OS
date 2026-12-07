import SwiftUI

/// At most one optional question at a time, answered with a single tap:
/// "How heavy was it?" after an event, or "How heavy did today feel?" in the evening.
/// Skipping is always one tap too, and Runa never asks about the same thing twice.
struct CheckInView: View {
    let model: RunaModel

    var body: some View {
        if let event = model.eventToRate {
            Prompt(
                label: "Just ended",
                question: "How heavy was “\(event.title)”?",
                onRate: { model.rateEvent(event, $0) }
            )
        } else if let day = model.dayToRate {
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
                Button("Skip") { Haptic.soft.play(); onRate(0) }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
            }
            Text(question).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { value in
                    Button {
                        Haptic.choice.play()
                        onRate(value)
                    } label: {
                        Text("\(value)")
                            .font(Theme.mono(.subheadline))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Metrics.chipPadding / 2)
                            .chromeGlass(tint: nil, fallback: .clear, outline: Color.secondary.opacity(0.4))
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
