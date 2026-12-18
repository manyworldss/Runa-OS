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
    ///
    /// This is the colour itself (`Accent.fill`): for drawings, rings, dots, outlines
    /// and swatches. Words use `accentText`.
    static var accent: Color { color(for: AccentStore.shared.accent) }

    static func color(for accent: Accent) -> Color {
        Color(accent.fill)
    }

    /// Words in the accent ("Due tomorrow", "Pick time"): readable at 4.5:1 on every look.
    /// Gold and Volt use the text colour by day (`Accent.dayWordsInInk`).
    static var accentText: Color { Color(AccentStore.shared.accent.words(on: look)) }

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

    /// Framed surfaces (the day card and the like): pure elevated `cardSurface` on Slate,
    /// `wash` at the look's strength on matte looks, and top-lit sheen on Carbon.
    static var cardBackground: Color { Color(look.cardSurface) }

    static var cardFill: AnyShapeStyle {
        if look.usesGlass { return AnyShapeStyle(cardBackground) }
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

    /// The small label over a section or a figure ("Next step", "Events"). Sentence case
    /// in the sans since Dec 17: letter-spaced uppercase mono on every label made Runa
    /// read like a terminal or a dashboard (the owner: "feels like I'm on a website"),
    /// and it wrapped first at large text sizes. Martian Mono stays for readings: times,
    /// durations and counts.
    static func label(_ text: String) -> some View {
        Text(text.sentenceCased)
            .font(Theme.sans(.footnote, .medium))
            .foregroundStyle(Theme.muted)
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
    /// text colour, accent controls, Inter by default. On Slate (glass-capable), adds an
    /// ultra-faint pure-neutral top skylight aura when transparency and standard contrast
    /// are active (never accent-tinted, so monochrome stays pure black/white/grey).
    func runaSurface() -> some View {
        modifier(RunaSurfaceModifier())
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
            // The sans, like every control (Dec 17); the mono is for readings.
            let label = Text(title)
                .font(Theme.sans(.subheadline, selected ? .medium : .regular))
                .padding(.horizontal, Metrics.chipPadding)
                .padding(.vertical, Metrics.chipPadding * 0.55)
            // Picked: solid accent with the background colour for the words, the same
            // accent as everywhere else. Unpicked: crisp matte hairline pill so inline
            // chips inside cards never cast fuzzy floating shadows.
            if selected {
                label
                    .foregroundStyle(Theme.onAccent)
                    .accentGlass(ControlShape())
            } else {
                label
                    .foregroundStyle(Theme.text)
                    .background(ControlShape().fill(Theme.look.usesGlass ? Theme.text.opacity(0.045) : Theme.wash(0.05)))
                    .overlay(ControlShape().strokeBorder(Theme.text.opacity(0.14), lineWidth: 1))
                    .contentShape(ControlShape())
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
    /// Purposeful neutral Liquid Glass for floating navigation chrome (bottom dock,
    /// segmented switchers, compact pill actions, circular Settings/Back buttons).
    ///
    /// - When `look.usesGlass` and neither Reduce Transparency nor Increase Contrast is set:
    ///   neutral interactive glass (iOS 26+) or `.ultraThinMaterial` (iOS 17–25), a delicate
    ///   top-left-to-bottom-right specular rim gradient, and a soft elevation shadow.
    /// - Never accent-tinted (Runa's accent stays one solid colour on picked items and "now").
    /// - Matte looks, Reduce Transparency, and Increase Contrast always get a solid opaque
    ///   panel with a crisp 1pt hairline edge.
    func navigationSurface<S: InsettableShape>(_ shape: S, elevated: Bool = true) -> some View {
        modifier(NavigationSurface(shape: shape, elevated: elevated))
    }

    /// Neutral Liquid Glass for plain controls (unpicked chips, secondary buttons) on
    /// glass-capable looks; content stays matte. Matte looks, older systems, Reduce
    /// Transparency, and Increase Contrast always get a crisp solid capsule with a hairline.
    ///
    /// Never tinted with the accent: tinted glass shows the accent through the
    /// backdrop, a different, lighter shade of it on every screen, and the words on it
    /// lose contrast. Accent controls are solid (`PillButton`, a picked `Chip`).
    func chromeGlass(fallback: Color, outline: Color? = nil) -> some View {
        modifier(ChromeGlass(fallback: fallback, outline: outline))
    }
}

private struct RunaSurfaceModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let look = Theme.look
        let dark = scheme == .dark
        content
            .font(Theme.sans())
            .foregroundStyle(Theme.text)
            .tint(Theme.accentText)
            .background {
                ZStack(alignment: .top) {
                    Theme.background
                    if look.usesGlass, !reduceTransparency, contrast != .increased {
                        RadialGradient(
                            colors: [Theme.text.opacity(dark ? 0.045 : 0.025), Color.clear],
                            center: .top,
                            startRadius: 12,
                            endRadius: 340
                        )
                        .allowsHitTesting(false)
                    }
                }
                .ignoresSafeArea()
            }
    }
}

private struct NavigationSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let elevated: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let glass = Theme.look.usesGlass && !reduceTransparency && contrast != .increased
        let rim = LinearGradient(
            colors: [
                Color.white.opacity(dark ? 0.24 : 0.88),
                Theme.text.opacity(dark ? 0.06 : 0.09)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        if glass {
            if #available(iOS 26, macOS 26, *) {
                content
                    .background(shape.fill(.ultraThinMaterial))
                    .glassEffect(.regular.interactive(), in: shape)
                    .overlay(shape.strokeBorder(rim, lineWidth: 0.75))
                    .shadow(color: Color.black.opacity(elevated ? (dark ? 0.36 : 0.08) : 0),
                            radius: elevated ? 14 : 0, y: elevated ? 5 : 0)
                    .contentShape(shape)
            } else {
                content
                    .background(shape.fill(.ultraThinMaterial))
                    .overlay(shape.strokeBorder(rim, lineWidth: 0.75))
                    .shadow(color: Color.black.opacity(elevated ? (dark ? 0.36 : 0.08) : 0),
                            radius: elevated ? 14 : 0, y: elevated ? 5 : 0)
                    .contentShape(shape)
            }
        } else {
            let stroke = contrast == .increased ? Theme.text.opacity(0.35) : Theme.text.opacity(dark ? 0.14 : 0.12)
            content
                .background(shape.fill(Theme.cardBackground))
                .overlay(shape.strokeBorder(stroke, lineWidth: 1))
                .shadow(color: Color.black.opacity(elevated && contrast != .increased ? (dark ? 0.28 : 0.06) : 0),
                        radius: elevated ? 10 : 0, y: elevated ? 4 : 0)
                .contentShape(shape)
        }
    }
}

private struct ChromeGlass: ViewModifier {
    let fallback: Color
    let outline: Color?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let glass = Theme.look.usesGlass && !reduceTransparency && contrast != .increased
        if #available(iOS 26, macOS 26, *), glass {
            let rim = LinearGradient(
                colors: [
                    Color.white.opacity(dark ? 0.20 : 0.85),
                    Theme.text.opacity(dark ? 0.06 : 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            content
                .glassEffect(.regular.interactive(), in: ControlShape())
                .overlay(ControlShape().strokeBorder(rim, lineWidth: 0.5))
                .contentShape(ControlShape())
        } else {
            let fill = fallback == .clear && Theme.look.usesGlass ? Theme.cardBackground : fallback
            let stroke = contrast == .increased ? Theme.text.opacity(0.35) : (outline ?? Theme.text.opacity(0.12))
            content
                .background(ControlShape().fill(fill))
                .overlay(ControlShape().strokeBorder(stroke, lineWidth: 1))
                .contentShape(ControlShape())
        }
    }
}

/// Framed card elevation: on Slate (`usesGlass`), solid opaque white (#FFFFFF day) or
/// elevated graphite (#16181C night) with a whisper-subtle top-left specular rim and soft
/// elevation shadow; under Reduce Transparency or Increase Contrast (and on matte looks),
/// flat crisp solid surfaces with hairline borders.
struct CardFrameModifier: ViewModifier {
    var corner: CGFloat = 22
    var padding: CGFloat = Space.l
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(corner), style: .continuous)
        let dark = scheme == .dark
        let lifted = Theme.look.usesGlass && !reduceTransparency && contrast != .increased
        let border: AnyShapeStyle = {
            if contrast == .increased {
                return AnyShapeStyle(Theme.text.opacity(0.32))
            }
            if lifted {
                return AnyShapeStyle(LinearGradient(
                    colors: [
                        Color.white.opacity(dark ? 0.14 : 0.95),
                        Theme.text.opacity(dark ? 0.05 : 0.07)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            }
            return Theme.cardEdge
        }()
        // The look's depth, on the card's shape only: a shadow on the whole card also
        // shadowed every letter in it, which blurred text and cost time while scrolling.
        // A close contact shadow under a wide soft one, as light falls on paper.
        let depth = Theme.look.elevation
        let strength = contrast == .increased ? 0 : (dark ? depth.night : depth.day)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                shape.fill(Theme.cardFill)
                    .shadow(color: Color.black.opacity(strength * 0.5), radius: 1.5, y: 1)
                    .shadow(color: Color.black.opacity(strength), radius: depth.radius, y: depth.y)
            )
            .overlay(shape.strokeBorder(border, lineWidth: Theme.look.card.edgeWidth))
    }
}

/// Switching what one part of the screen shows: Today / Week, Days / To-dos, one day's
/// hours for another. The old content goes at once and the new one fades in quickly,
/// while only the switch's own marker slides (Material's "fade through" for moving
/// between things that don't map onto each other; iOS's own tab bars swap at once).
///
/// Animating the swap itself looked broken on the phone (owner, Dec 18: "switching from
/// days to to-dos is quite bad"): in a stack, the old content stayed in place while it
/// faded out, so for a moment both took up room and everything below jumped down and
/// back; across a day switch, one day's events morphed into the next day's.
///
/// Use it with the state change made without `withAnimation`, and animate the switch's
/// marker with `.animation(_:value:)` on the switch alone.
extension AnyTransition {
    static var swap: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.18)), removal: .identity)
    }
}

/// A page that scrolls up and down, and never sideways (Dec 18).
///
/// If anything in a vertical ScrollView comes out even a fraction of a point wider than
/// the screen, the whole page also slides left and right and rubber-bands at the sides,
/// like a web page on a phone (the owner's screen recording of Today: "feels like I'm
/// on a website"). Here the content is held to exactly the page's width, and the page
/// never bounces sideways, whatever is inside it. Something too wide is cut at the
/// edge instead, where it can be seen and fixed.
struct VerticalPage<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ScrollView(.vertical) {
            content.containerRelativeFrame(.horizontal, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

/// Chips that wrap onto a new line instead of scrolling sideways. On a phone only the
/// page should move under your thumb: a row of chips that slid sideways when a scroll
/// went a little diagonal read as the page moving, and with its clipping off (for the
/// chips' shadow) the row drew past the card and off the screen's edge (measured in the
/// simulator, Dec 18: "Worth knowing" times reached 10 points past the screen).
struct WrapRow: Layout {
    var spacing: CGFloat = Space.s
    var lineSpacing: CGFloat = Space.s

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                      proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    /// Left to right, starting a new line when the next chip wouldn't fit.
    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            if !row.indices.isEmpty, row.width + spacing + size.width > width {
                rows.append(row)
                row = Row()
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

/// The "jello" (owner, Dec 18: "some of the buttons sort of looked like jello… colour but
/// almost transparent… let's bring it back"): the main actions in the accent as tinted
/// Liquid Glass that gives under the finger. It was dropped on Dec 8 for flat fills; Runa's
/// competitors use flat fills, so it's also part of what makes Runa look like itself.
/// Flat accent where glass can't be read as well: Reduce Transparency, Increase
/// Contrast, or before iOS 26 and macOS 26.
private struct AccentGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *), !reduceTransparency, contrast != .increased {
            content
                .glassEffect(.regular.tint(Theme.accentFill).interactive(), in: shape)
                .contentShape(shape)
        } else {
            content
                .background(shape.fill(Theme.accentFill))
                .contentShape(shape)
        }
    }
}

extension View {
    /// A main action's surface: tinted, pressable glass (see `AccentGlass`).
    func accentGlass<S: InsettableShape>(_ shape: S) -> some View {
        modifier(AccentGlass(shape: shape))
    }
}
