import SwiftUI

/// ✦ — the one mark for "the on-device model did this". It goes on everything the
/// model wrote or decided, and nowhere else, so it keeps meaning something. Tap it and
/// Runa says what the model did there and what it was checked against.
///
/// Why: people should be able to tell what the system did and why (Amershi et al.,
/// 2019, guidelines 1, 2 and 11), so they can trust each part as much as it deserves
/// (Lee & See, 2004). A mark on every model touch, not a badge on the app.
struct ModelMark: View {
    /// What the model did here, in one or two plain sentences.
    let explanation: String
    var correction: (label: String, action: () -> Void)?
    @State private var showing = false

    var body: some View {
        Button {
            Haptic.choice.play()
            showing = true
        } label: {
            Text("✦")
                .font(Theme.sans(.caption))
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 24, minHeight: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("On-device model. What did it do?")
        .popover(isPresented: $showing) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("✦ ON-DEVICE MODEL")
                    .font(Theme.mono(.caption2, .medium))
                    .kerning(1.4)
                    .foregroundStyle(Theme.accent)
                Text(explanation)
                    .font(Theme.sans(.subheadline))
                    .fixedSize(horizontal: false, vertical: true)
                Text("Apple's model, running on this device. Nothing you have leaves it.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let correction {
                    Button(correction.label) {
                        Haptic.firm.play()
                        correction.action()
                        showing = false
                    }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, Space.xs)
                }
            }
            .padding(Space.l)
            .frame(width: 290)
            .runaSurface()
            .presentationCompactAdaptation(.popover)
        }
    }
}

extension ModelMark {
    static let daySentence = "Wrote this sentence from the facts on this card. Runa checks it before showing it: every time, length and name has to be in those facts, and it can't talk about health or how you feel. If it fails, you see no sentence."
    static let readLine = "Read what you typed and filled in what the plain rules missed, like the day or how long it takes. It never picks how hard: that's yours."

    static func privateEvent(_ title: String) -> String {
        "Read the title “\(title)” as a private appointment, so Runa hides the name and never asks how hard it is. Its time still counts toward your day."
    }

    static func deadline(_ title: String) -> String {
        "Read the title “\(title)” as something being due, so Runa treats it as a deadline."
    }
}
