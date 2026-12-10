import SwiftUI

/// Instrument style: monospaced readings, thin lines, one accent colour that
/// appears only on the thing that matters right now.
enum Theme {
    /// Runa's only accent. It means "now": the running task and what you've picked.
    /// You choose the colour in Settings (salmon by default, see `Accent`); each has a
    /// lighter night shade and a deeper day shade to keep contrast. Read through
    /// `AccentStore`, which SwiftUI observes, so every screen repaints the moment it
    /// changes. Canvas drawings read it in `body` and pass it in, since a Canvas's
    /// drawing closure isn't observed.
    static var accent: Color { color(for: AccentStore.shared.accent) }

    static func color(for accent: Accent) -> Color {
        Color(light: accent.rgb.light, dark: accent.rgb.dark)
    }

    // The canvas palette. Night: warm matte near-black with khaki text.
    // Day: warm off-white, a touch below paper white so it never glares, with
    // near-black text. Both stay in one warm family (it was sage until build 12).
    /// #121110 at night, #EDEBE4 by day.
    static let background = Color(light: (0.929, 0.922, 0.894), dark: (0.071, 0.067, 0.063))
    /// #D8CCA6 at night, #1C1B19 by day (14:1 on the day background).
    static let text = Color(light: (0.110, 0.106, 0.098), dark: (0.847, 0.800, 0.651))
    /// #8F876F at night, #5F5C54 by day (5.6:1): labels, details, anything secondary.
    static let muted = Color(light: (0.373, 0.361, 0.329), dark: (0.561, 0.529, 0.435))

    static func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(Theme.mono(.caption2, .medium))
            .kerning(1.4)
            .foregroundStyle(.secondary)
    }
}

/// The chosen accent, observable so views that read `Theme.accent` update when it
/// changes. Saving goes through `Accent.current` (App Group, for the widget).
@Observable
final class AccentStore: @unchecked Sendable {
    static let shared = AccentStore()
    var accent: Accent = Accent.current { didSet { Accent.current = accent } }
}

extension View {
    /// Puts a screen on Runa's own surface: the matte background edge to edge, khaki
    /// (or near-black) text, salmon controls, Inter by default. `.secondary` text then
    /// derives from the khaki, so the whole screen stays in one warm family.
    func runaSurface() -> some View {
        self
            .font(Theme.sans())
            .foregroundStyle(Theme.text)
            .tint(Theme.accent)
            .background(Theme.background.ignoresSafeArea())
    }

    /// For a screen without a navigation bar: the background fills in behind the clock
    /// and battery and fades out just below them, so scrolled content doesn't run
    /// underneath them. Adds `Space.m` at the top; trim the screen's own top padding.
    func statusBarFade() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                Color.clear.frame(height: 0)
                    .background(Theme.background, ignoresSafeAreaEdges: .top)
                LinearGradient(colors: [Theme.background, Theme.background.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: Space.m)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Sizes per platform. On iPhone, touch targets follow Apple's ~44 pt guideline;
/// a mouse pointer can hit much smaller ones. Text uses system text styles (title3,
/// subheadline, caption2…) instead of fixed sizes, so it follows the person's
/// Text Size setting (Dynamic Type).
enum Metrics {
    #if os(iOS)
    static let dot: CGFloat = 40
    static let chipPadding: CGFloat = 12
    #else
    static let dot: CGFloat = 20
    static let chipPadding: CGFloat = 8
    #endif
}

/// Five dots, 1 (easy) to 5 (hard). Starts unselected on purpose: a default
/// value would nudge every rating toward it.
struct DifficultyPicker: View {
    @Binding var value: Int?

    var body: some View {
        HStack(spacing: 8) {
            Text("easy").font(Theme.mono(.caption)).foregroundStyle(.secondary)
            ForEach(1...5, id: \.self) { level in
                Button {
                    Haptic.choice.play()
                    value = level
                } label: {
                    ZStack {
                        Circle().fill(value == level ? Theme.accent : Color.clear)
                        Circle().strokeBorder(Theme.accent, lineWidth: 1)
                        Text("\(level)")
                            .font(.custom("MartianMono-Regular", fixedSize: Metrics.dot * 0.4))
                            .foregroundStyle(value == level ? Theme.background : Theme.muted)
                    }
                    .frame(width: Metrics.dot, height: Metrics.dot)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Difficulty \(level) of 5")
            }
            Text("hard").font(Theme.mono(.caption)).foregroundStyle(.secondary)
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
                .font(Theme.mono(.subheadline))
                .padding(.horizontal, Metrics.chipPadding)
                .padding(.vertical, Metrics.chipPadding / 2)
                .chromeGlass(
                    tint: selected ? Theme.accent.opacity(0.35) : nil,
                    fallback: selected ? Theme.accent.opacity(0.2) : .clear,
                    outline: selected ? Theme.accent : Theme.muted.opacity(0.4)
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
                Rectangle().fill(Theme.muted.opacity(0.25)).frame(height: 1)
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
