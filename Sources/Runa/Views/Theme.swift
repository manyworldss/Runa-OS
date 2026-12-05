import SwiftUI

/// Instrument style: monospaced readings, thin lines, one accent colour that
/// appears only on the thing that matters right now.
enum Theme {
    static let accent = Color(red: 0.86, green: 0.66, blue: 0.32)

    static func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .kerning(1)
            .foregroundStyle(.secondary)
    }
}

/// Five dots, 1 (easy) to 5 (hard). Starts unselected on purpose: a default
/// value would nudge every rating toward it.
struct DifficultyPicker: View {
    @Binding var value: Int?

    var body: some View {
        HStack(spacing: 10) {
            Text("easy").font(.caption.monospaced()).foregroundStyle(.secondary)
            ForEach(1...5, id: \.self) { level in
                Button {
                    value = level
                } label: {
                    ZStack {
                        Circle().fill(value == level ? Theme.accent : Color.clear)
                        Circle().strokeBorder(Theme.accent, lineWidth: 1)
                        Text("\(level)")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(value == level ? Color.black : Color.secondary)
                    }
                    .frame(width: 20, height: 20)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Difficulty \(level) of 5")
            }
            Text("hard").font(.caption.monospaced()).foregroundStyle(.secondary)
        }
    }
}

struct Chip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(selected ? Theme.accent.opacity(0.2) : Color.clear))
                .overlay(Capsule().strokeBorder(selected ? Theme.accent : Color.secondary.opacity(0.4), lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct ProgressLine: View {
    let fraction: Double
    let over: Bool

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.secondary.opacity(0.25)).frame(height: 1)
                Rectangle()
                    .fill(over ? Theme.accent : Color.primary)
                    .frame(width: geometry.size.width * max(0, min(fraction, 1)), height: 2)
            }
        }
        .frame(height: 2)
    }
}
