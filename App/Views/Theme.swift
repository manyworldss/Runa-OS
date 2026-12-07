import SwiftUI

/// Instrument style: monospaced readings, thin lines, one accent colour that
/// appears only on the thing that matters right now.
enum Theme {
    /// Salmon, Runa's only accent. It means "now": the running task and what you've
    /// picked. Lighter at night (#F0A08A), deeper by day (#B85A43) to keep contrast.
    static let accent = Color(light: (0.722, 0.353, 0.263), dark: (0.941, 0.627, 0.541))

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
                    Haptic.choice.play()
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
        Button(action: { Haptic.choice.play(); action() }) {
            Text(title)
                .font(.system(size: Metrics.chipFont, design: .monospaced))
                .padding(.horizontal, Metrics.chipPadding)
                .padding(.vertical, Metrics.chipPadding / 2)
                .chromeGlass(
                    tint: selected ? Theme.accent.opacity(0.35) : nil,
                    fallback: selected ? Theme.accent.opacity(0.2) : .clear,
                    outline: selected ? Theme.accent : Color.secondary.opacity(0.4)
                )
        }
        .buttonStyle(.plain)
    }
}

extension Color {
    /// A colour that follows light and dark mode, on both iOS and macOS.
    init(light: (Double, Double, Double), dark: (Double, Double, Double)) {
        #if os(iOS)
        self.init(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #else
        self.init(NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let c = isDark ? dark : light
            return NSColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #endif
    }
}

/// Progress toward the estimate. Going over doesn't change colour: a red-family
/// warning would add pressure, so the line simply stays full and the text says so.
struct ProgressLine: View {
    let fraction: Double
    let over: Bool

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.secondary.opacity(0.25)).frame(height: 1)
                Rectangle()
                    .fill(Theme.accent)
                    .frame(width: geometry.size.width * max(0, min(fraction, 1)), height: 2)
            }
        }
        .frame(height: 2)
    }
}

extension View {
    /// Liquid Glass for controls only (buttons, chips) on iOS 26 and macOS 26; content
    /// such as the day card and the loop field stays matte. Controls float, content
    /// stays solid, the same split Apple uses. Older systems get the flat capsule.
    /// Reduce Transparency is handled by the system.
    @ViewBuilder
    func chromeGlass(tint: Color?, fallback: Color, outline: Color? = nil) -> some View {
        if #available(iOS 26, macOS 26, *) {
            self
                .glassEffect(.regular.tint(tint).interactive(), in: Capsule())
                .contentShape(Capsule())
        } else {
            self
                .background(Capsule().fill(fallback))
                .overlay(Capsule().strokeBorder(outline ?? .clear, lineWidth: 1))
                .contentShape(Capsule())
        }
    }
}
