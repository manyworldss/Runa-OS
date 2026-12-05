import SwiftUI

/// Instrument style: monospaced readings, thin lines, one accent colour that
/// appears only on the thing that matters right now.
enum Theme {
    static let accent = Color(red: 0.86, green: 0.66, blue: 0.32)

    static func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: Metrics.label, weight: .medium, design: .monospaced))
            .kerning(1)
            .foregroundStyle(.secondary)
    }
}

/// Sizes per platform. On iPhone, touch targets follow Apple's ~44 pt guideline;
/// a mouse pointer can hit much smaller ones.
enum Metrics {
    #if os(iOS)
    static let dot: CGFloat = 40
    static let chipFont: CGFloat = 14
    static let chipPadding: CGFloat = 12
    static let title: CGFloat = 20
    static let label: CGFloat = 11
    static let row: CGFloat = 13
    #else
    static let dot: CGFloat = 20
    static let chipFont: CGFloat = 11
    static let chipPadding: CGFloat = 8
    static let title: CGFloat = 16
    static let label: CGFloat = 10
    static let row: CGFloat = 11
    #endif
}

/// Five dots, 1 (easy) to 5 (hard). Starts unselected on purpose: a default
/// value would nudge every rating toward it.
struct DifficultyPicker: View {
    @Binding var value: Int?

    var body: some View {
        HStack(spacing: 8) {
            Text("easy").font(.caption.monospaced()).foregroundStyle(.secondary)
            ForEach(1...5, id: \.self) { level in
                Button {
                    value = level
                } label: {
                    ZStack {
                        Circle().fill(value == level ? Theme.accent : Color.clear)
                        Circle().strokeBorder(Theme.accent, lineWidth: 1)
                        Text("\(level)")
                            .font(.system(size: Metrics.dot * 0.45, design: .monospaced))
                            .foregroundStyle(value == level ? Color.black : Color.secondary)
                    }
                    .frame(width: Metrics.dot, height: Metrics.dot)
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
                .font(.system(size: Metrics.chipFont, design: .monospaced))
                .padding(.horizontal, Metrics.chipPadding)
                .padding(.vertical, Metrics.chipPadding / 2)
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
