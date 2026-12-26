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
    var source = Source.phone

    /// Whose work it was. An AI that isn't on the phone always says so.
    enum Source {
        case phone, gemini
    }

    @State private var showing = false

    var body: some View {
        Button {
            Haptic.choice.play()
            showing = true
        } label: {
            Text("✦")
                .font(Theme.sans(.caption))
                .foregroundStyle(Theme.accentText)
                .frame(minWidth: 24, minHeight: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel(source == .gemini ? "Gemini. What did it do?" : "On-device model. What did it do?")
        .popover(isPresented: $showing) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text(source == .gemini ? "✦ Gemini" : "✦ On-device model")
                    .font(Theme.sans(.footnote, .medium))
                    .foregroundStyle(Theme.accentText)
                Text(explanation)
                    .font(Theme.sans(.subheadline))
                    .fixedSize(horizontal: false, vertical: true)
                Text(source == .gemini ? "Google's model, asked with your key. Settings shows what's sent."
                     : "Apple's model, running on this device. Nothing you have leaves it.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let correction {
                    Button(correction.label) {
                        Haptic.firm.play()
                        correction.action()
                        showing = false
                    }
                    .buttonStyle(.press)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accentText)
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
    static let daySentence = "Wrote this sentence from what's on this card. Runa checks every time, length and name in it first."
    static let readLine = "Filled in what you left out, like the day."

    static func privateEvent(_ title: String) -> String {
        "Read “\(title)” as private, so Runa hides the name. Its time still counts."
    }

    static func deadline(_ title: String) -> String {
        "Read “\(title)” as something to finish by then."
    }
}
