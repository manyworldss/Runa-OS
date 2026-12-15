import SwiftUI

/// Instrument style: monospaced readings, a line for the day, one accent colour that
/// appears only on the thing that matters right now. How heavy, how rounded and in
/// which palette comes from the look you pick (`Look`).
enum Theme {
    /// Runa's only accent. It means "now": the running task and what you've picked.
    /// You choose the colour in setup or Settings (each look brings one, see `Accent`); each has a
    /// lighter night shade and a deeper day shade to keep contrast. Read through
    /// `AccentStore`, which SwiftUI observes, so every screen repaints the moment it
    /// changes. Canvas drawings read it in `body` and pass it in, since a Canvas's
    /// drawing closure isn't observed.
    static var accent: Color { color(for: AccentStore.shared.accent) }

    static func color(for accent: Accent) -> Color {
        Color(accent.shade)
    }

    /// Filled controls (Plan it, Continue): the accent, solid, never tinted glass.
    static var accentFill: Color { Color(AccentStore.shared.accent.fill) }

    /// The words on a filled control: the background colour.
    static var onAccent: Color {
        AccentStore.shared.accent.inkOnFill.map { Color($0) } ?? background
    }

    /// The look you picked (see `Look`): palette, type weight, corners, line. Read
    /// through `LookStore`, which SwiftUI observes, so the whole app changes the
    /// moment you pick another, setup included.
    static var look: Look { LookStore.shared.look }

    // The canvas palette, from the look. Soft (Runa until build 13): warm matte
    // near-black with khaki text at night, warm off-white by day. The others are
    // neutral, blue-grey, and black and white; numbers in `Palette.swift`.
    static var background: Color { palette.background }
    static var text: Color { palette.text }
    /// Labels, details, anything secondary.
    static var muted: Color { palette.muted }

    private static var palette: (background: Color, text: Color, muted: Color) {
        palettes[look] ?? palettes[.soft]!
    }

    /// Made once per look: views read these many times a frame.
    private static let palettes: [Look: (background: Color, text: Color, muted: Color)] = Dictionary(
        uniqueKeysWithValues: Look.allCases.map { look in
            (look, (background: Color(look.background), text: Color(look.text), muted: Color(look.muted)))
        })

    /// A corner, given as Soft's (the same in every look since build 16; see
    /// `Look.cornerScale`).
    static func corner(_ soft: CGFloat) -> CGFloat {
        (soft * look.cornerScale).rounded()
    }

    /// A raised surface (a card, a row, an unpicked chip) taking `amount` of the page:
    /// lifted toward white by day (`Look.dayLift`) and washed with the light text
    /// colour at night, so it's a step lighter than the page either way. Volt keeps a
    /// wash of the text colour by day (its page is already white). Translucent, so
    /// surfaces inside surfaces still step. `Look.surface` gives the colour this makes,
    /// for the contrast tests.
    static func wash(_ amount: Double) -> Color {
        guard let lift = look.dayLift else { return text.opacity(amount) }
        return Color(light: (1, 1, 1), lightAlpha: min(amount * lift, 1),
                     dark: look.text.dark, darkAlpha: amount)
    }

    /// Framed surfaces (the day card and the like): `wash` at the look's strength. In
    /// Carbon it's lit from above, lighter along the top and fading down, so panels
    /// read as grey metal on black rather than flat grey.
    static var cardFill: AnyShapeStyle {
        let fill = look.card.fill
        guard look.sheen else { return AnyShapeStyle(wash(fill)) }
        return AnyShapeStyle(LinearGradient(colors: [wash(fill * 1.6), wash(fill * 0.5)],
                                            startPoint: .top, endPoint: .bottom))
    }

    /// The edge of a framed surface: in Carbon, a highlight along the top that fades
    /// out down the sides, the way light catches a machined edge.
    static var cardEdge: AnyShapeStyle {
        let edge = look.card.edge
        guard look.sheen else { return AnyShapeStyle(text.opacity(edge)) }
        return AnyShapeStyle(LinearGradient(colors: [text.opacity(edge * 2), text.opacity(edge * 0.35)],
                                            startPoint: .top, endPoint: .bottom))
    }

    /// How much thicker the day line is drawn in this look.
    static var lineScale: CGFloat { look.lineScale }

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

/// The chosen look, observable the same way.
@Observable
final class LookStore: @unchecked Sendable {
    static let shared = LookStore()
    var look: Look = Look.current { didSet { Look.current = look } }
}

/// Buttons, chips and tags: a capsule in every look. `corner` nil means a capsule
/// (and a circle when it's square).
struct ControlShape: InsettableShape {
    var corner: CGFloat? = Theme.look.controlCorner.map { CGFloat($0) }
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let rect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let round = min(rect.width, rect.height) / 2
        return RoundedRectangle(cornerRadius: min(corner ?? round, round), style: .continuous).path(in: rect)
    }

    func inset(by amount: CGFloat) -> ControlShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }

    /// The to-do tick: a circle.
    static var tick: ControlShape { ControlShape(corner: Theme.look.tickCorner.map { CGFloat($0) }) }
}

extension Look {
    /// The shape events take on the day line (see `DayLine.Mark`). Loops in every look
    /// since build 15. Until then each look had its own (Graphite and Carbon pulses,
    /// Steel arcs, Volt spikes), and switching looks reshaped your day, which read as
    /// something broken. To bring them back, return them here: every line asks this.
    var mark: DayLine.Mark { .loops }

    /// Corners where the line turns: rounded in every look (sharp in Volt until build 16).
    var lineJoin: CGLineJoin { .round }
}

extension View {
    /// Puts a screen on Runa's own surface: the look's background edge to edge, its
    /// text colour, accent controls, Inter by default. `.secondary` text then derives
    /// from the text colour, so the whole screen stays in one family.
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
    /// The smallest a tap target should be (Apple: 44 pt on iPhone).
    static let target: CGFloat = 44
    #else
    static let dot: CGFloat = 20
    static let chipPadding: CGFloat = 8
    /// A click target in the menu bar panel.
    static let target: CGFloat = 28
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
                        Circle().fill(value == level ? Theme.accentFill : Color.clear)
                        Circle().strokeBorder(Theme.accent, lineWidth: 1)
                        Text("\(level)")
                            .font(.custom("MartianMono-Regular", fixedSize: Metrics.dot * 0.4))
                            .foregroundStyle(value == level ? Theme.onAccent : Theme.muted)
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
            let label = Text(title)
                .font(Theme.mono(.subheadline))
                .padding(.horizontal, Metrics.chipPadding)
                .padding(.vertical, Metrics.chipPadding / 2)
            // Picked: solid accent with the background colour for the words, the same
            // accent as everywhere else. (A 20–35% accent tint read as a paler, second
            // version of the colour, and as a weak "selected".)
            if selected {
                label
                    .foregroundStyle(Theme.onAccent)
                    .background(ControlShape().fill(Theme.accentFill))
                    .contentShape(ControlShape())
            } else {
                label.chromeGlass(fallback: .clear, outline: Theme.muted.opacity(0.4))
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension Color {
    /// A palette colour (see `Palette.swift`), following light and dark mode.
    init(_ shade: Shade) {
        self.init(light: shade.light, dark: shade.dark)
    }

    /// A colour that follows light and dark mode, on both iOS and macOS.
    init(light: (Double, Double, Double), dark: (Double, Double, Double)) {
        self.init(light: light, lightAlpha: 1, dark: dark, darkAlpha: 1)
    }

    /// The same, with its own opacity by day and by night.
    init(light: (Double, Double, Double), lightAlpha: Double, dark: (Double, Double, Double), darkAlpha: Double) {
        #if os(iOS)
        self.init(UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let c = isDark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: isDark ? darkAlpha : lightAlpha)
        })
        #else
        self.init(NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let c = isDark ? dark : light
            return NSColor(red: c.0, green: c.1, blue: c.2, alpha: isDark ? darkAlpha : lightAlpha)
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
    /// Liquid Glass for plain controls (unpicked chips, secondary buttons) on iOS 26
    /// and macOS 26; content such as the day card and the day graphic stays matte.
    /// Controls float, content stays solid, the same split Apple uses. Older systems
    /// get the flat capsule, and so does anyone who asks for Reduce Transparency or
    /// Increase Contrast: a solid opaque control with a crisp hairline, never glass.
    ///
    /// Never tinted with the accent: tinted glass shows the accent through the
    /// backdrop, a different, lighter shade of it on every screen, and the words on it
    /// lose contrast. Accent controls are solid (`PillButton`, a picked `Chip`).
    func chromeGlass(fallback: Color, outline: Color? = nil) -> some View {
        modifier(ChromeGlass(fallback: fallback, outline: outline))
    }
}

private struct ChromeGlass: ViewModifier {
    let fallback: Color
    let outline: Color?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *), !reduceTransparency {
            content
                .glassEffect(.regular.interactive(), in: ControlShape())
                .contentShape(ControlShape())
        } else {
            content
                .background(ControlShape().fill(fallback))
                .overlay(ControlShape().strokeBorder(outline ?? .clear, lineWidth: 1))
                .contentShape(ControlShape())
        }
    }
}
