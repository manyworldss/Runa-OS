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

    /// The second tone inside an icon (`Accent.lamp`).
    static var iconGlow: Color { Color(AccentStore.shared.accent.lamp) }

    /// The same for one kind of thing: its sort's own colour in Eclipse (`Accent.tones`), the
    /// theme's light in the others.
    static func iconGlow(for kind: ThingKind) -> Color {
        let tones = AccentStore.shared.accent.tones
        return tones.isEmpty ? iconGlow : Color(tones[kind.sort.rawValue].fill)
    }

    /// A line under its name, or its block on Week.
    static func line(for kind: ThingKind) -> Color {
        let tones = AccentStore.shared.accent.tones
        return tones.isEmpty ? accent : Color(tones[kind.sort.rawValue].line)
    }

    /// Behind its icon (`DayTile`): a little of its colour in Eclipse. Amber or coral that thin
    /// over a dark page turns brown, so the other themes have a plain one and the colour stays in
    /// the icon.
    static func tile(for kind: ThingKind?) -> Color {
        guard let kind, !AccentStore.shared.accent.tones.isEmpty else { return text.opacity(0.08) }
        return iconGlow(for: kind).opacity(0.2)
    }

    /// The most pressing to-do's day (`Accent.soon`).
    static var soon: Color { Color(AccentStore.shared.accent.soon(on: look)) }

    /// In Eclipse that day is on a black or white tag instead (`Accent.marksSoonWithATag`).
    static var soonIsATag: Bool { AccentStore.shared.accent.marksSoonWithATag }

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

    /// Thin lines and card edges in the five themes: the theme's ink, faint.
    static var rule: Color { accentText.opacity(0.3) }

    /// A panel at the bottom of the phone keeps a big corner, to sit inside the screen's own.
    static let panelCorner: CGFloat = 24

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

/// Buttons, chips and tags: a small corner in the five themes, a capsule in the older looks
/// (`Look.controlCorner`). `corner` nil means a capsule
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

    /// For a screen without a navigation bar: softly feathers scrolled content behind the
    /// status bar without adding dead vertical space or a solid flat seam above the page.
    func statusBarFade() -> some View {
        overlay(alignment: .top) {
            GeometryReader { geo in
                let top = geo.safeAreaInsets.top
                LinearGradient(
                    stops: [
                        .init(color: Theme.background.opacity(0.96), location: 0),
                        .init(color: Theme.background.opacity(0.88), location: top > 0 ? top / (top + 20) : 0.45),
                        .init(color: Theme.background.opacity(0), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: top + 20)
                .ignoresSafeArea(edges: .top)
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

struct Chip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: { Haptic.choice.play(); action() }) {
            // The sans, like every control (Dec 17); the mono is for readings.
            let label = Text(title)
                .font(Theme.sans(.subheadline, selected ? .medium : .regular))
                .lineLimit(1)
                .truncationMode(.tail)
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
                    .overlay(ControlShape().strokeBorder(Theme.look.isAlmanac ? Theme.accentText.opacity(0.42) : Theme.text.opacity(0.14), lineWidth: 1))
                    .contentShape(ControlShape())
            }
        }
        .buttonStyle(.press)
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
}

private struct RunaSurfaceModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(Theme.sans())
            .foregroundStyle(Theme.text)
            .tint(Theme.accentText)
            .toggleStyle(RunaSwitch())
            .background {
                Theme.background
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
                    .glassEffect(.regular.interactive(), in: shape)
                    .overlay(shape.strokeBorder(rim, lineWidth: 0.5))
                    .shadow(color: Color.black.opacity(elevated ? (dark ? 0.30 : 0.07) : 0),
                            radius: elevated ? 10 : 0, y: elevated ? 4 : 0)
                    .contentShape(shape)
            } else {
                content
                    .background(shape.fill(.ultraThinMaterial))
                    .overlay(shape.strokeBorder(rim, lineWidth: 0.75))
                    .shadow(color: Color.black.opacity(elevated ? (dark ? 0.30 : 0.07) : 0),
                            radius: elevated ? 10 : 0, y: elevated ? 4 : 0)
                    .contentShape(shape)
            }
        } else {
            let stroke = contrast == .increased ? Theme.text.opacity(0.35) : Theme.text.opacity(dark ? 0.14 : 0.10)
            content
                .background(shape.fill(Theme.cardBackground))
                .overlay(shape.strokeBorder(stroke, lineWidth: contrast == .increased ? 1 : 0.75))
                .shadow(color: Color.black.opacity(elevated && contrast != .increased ? (dark ? 0.24 : 0.05) : 0),
                        radius: elevated ? 8 : 0, y: elevated ? 3 : 0)
                .contentShape(shape)
        }
    }
}

/// A card. In the five themes it's one flat sheet with a thin line round it. Until Dec 21 it also had a shiny white rim and a shadow under
/// it, and ten of those down a page is what made Runa look "kind of plastic" (the owner).
/// The matte looks keep their hairline and their own depth (`Look.elevation`).
struct CardFrameModifier: ViewModifier {
    #if os(iOS)
    var corner: CGFloat = 28
    var padding: CGFloat = Space.inside
    #else
    var corner: CGFloat = 22
    var padding: CGFloat = Space.l
    #endif
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(corner), style: .continuous)
        let flat = Theme.look.usesGlass
        let depth = Theme.look.elevation
        // A single shadow on the card's shape only, much cheaper while scrolling.
        let strength = flat || contrast == .increased ? 0 : (scheme == .dark ? depth.night * 0.65 : min(depth.day, 0.06))
        let padded = content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
        if flat {
            padded
                .background(shape.fill(Theme.cardBackground))
                .overlay { shape.strokeBorder(contrast == .increased ? Theme.text.opacity(0.5) : Theme.rule, lineWidth: 1) }
        } else {
            padded
                .background(shape.fill(Theme.cardFill)
                    .shadow(color: Color.black.opacity(strength), radius: min(depth.radius, 10), y: min(depth.y, 4)))
                .overlay(shape.strokeBorder(contrast == .increased ? AnyShapeStyle(Theme.text.opacity(0.32)) : Theme.cardEdge,
                                            lineWidth: Theme.look.card.edgeWidth))
        }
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
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

extension View {
    /// The page under a `topPanel()`: it carries on behind the panel's round corners. Cut at
    /// the panel's edge, it showed as a flat line across them (seen Dec 22).
    func slidesUnderPanel() -> some View {
        #if os(iOS)
        scrollClipDisabled()
        #else
        self
        #endif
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
        let maxWidth = max(0, bounds.width)
        var y = bounds.minY
        for row in arrange(subviews, width: maxWidth) {
            var x = bounds.minX
            for index in row.indices {
                let raw = subviews[index].sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
                let clamped = CGSize(width: min(raw.width, maxWidth), height: raw.height)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - clamped.height) / 2),
                                      proposal: ProposedViewSize(clamped))
                x += clamped.width + spacing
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
    /// Clamps every subview to `width` so long names never shoot past the screen edge.
    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        let maxWidth = width.isFinite ? max(0, width) : .infinity
        var rows: [Row] = []
        var row = Row()
        for (index, subview) in subviews.enumerated() {
            let raw = subview.sizeThatFits(ProposedViewSize(width: maxWidth.isFinite ? maxWidth : nil, height: nil))
            let size = CGSize(width: min(raw.width, maxWidth), height: raw.height)
            if !row.indices.isEmpty, row.width + spacing + size.width > maxWidth {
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

/// Primary accent controls: clean solid accent with a whisper-subtle top inner rim so
/// buttons and CTAs feel crisp and native beside neutral Liquid Glass floating chrome.
private struct AccentGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .background(shape.fill(Theme.accentFill))
            .overlay {
                // Printed things don't shine.
                if contrast != .increased, !Theme.look.isAlmanac {
                    shape.strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.24), Color.clear],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: 0.75
                    )
                }
            }
            .contentShape(shape)
    }
}

extension View {
    /// A main action's surface: tinted, pressable glass (see `AccentGlass`).
    func accentGlass<S: InsettableShape>(_ shape: S) -> some View {
        modifier(AccentGlass(shape: shape))
    }
}
