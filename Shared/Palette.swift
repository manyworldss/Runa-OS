import Foundation

// Runa's colours as plain numbers, with no UI framework, so they can be compiled into
// the app, the widget and the test package alike. `PaletteTests` checks the Slate
// surface against every accent, by day and by night, for readable contrast.

/// Red, green and blue, 0–1.
typealias RGB = (Double, Double, Double)

/// A colour for the day (light) background and one for the night (dark) background.
struct Shade {
    let light: RGB
    let dark: RGB

    init(_ light: RGB, _ dark: RGB) {
        self.light = light
        self.dark = dark
    }

    /// From hex, e.g. Shade(0xF1F2F4, 0x0A0B0D).
    init(_ light: Int, _ dark: Int) {
        func rgb(_ hex: Int) -> RGB {
            (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
        }
        self.init(rgb(light), rgb(dark))
    }
}

/// Runa's surface identity: Slate.
/// Studio light grey (#F1F2F4) by day so pure white (#FFFFFF) cards lift cleanly;
/// true obsidian (#0A0B0D) at night with elevated graphite (#16181C) cards; neutral
/// Liquid Glass floating navigation chrome with solid opaque accessibility fallbacks.
///
/// Kept as an enum so the app, widget, and contrast tests share one token interface,
/// while removing theme clutter so customisation stays focused on 6 curated accents
/// and how the day is drawn (Iyengar & Lepper, 2000; Marathe & Sundar, 2011).
enum Look: String, CaseIterable, Identifiable {
    case slate

    var id: String { rawValue }
    var name: String { "Slate" }

    var summary: String { "Studio grey, glass chrome, cobalt" }

    /// Migrates any retired look name from older builds cleanly to Slate.
    static func migrated(from rawValue: String?) -> Look { .slate }

    // Contrast against each background is proved in `PaletteTests`:
    // body text >= 15:1, muted text >= 5.5:1, every accent >= 4.5:1.
    var background: Shade { Shade(0xF1F2F4, 0x0A0B0D) }

    var text: Shade { Shade(0x0D0F12, 0xF5F6F8) }

    /// Labels, details, anything secondary.
    var muted: Shade { Shade(0x555961, 0x9498A0) }

    /// Default accent on fresh installs.
    var accent: Accent { .cobalt }

    /// Corners, rounded consistently across every card and control.
    var cornerScale: Double { 1 }

    /// Buttons, chips and tags: nil is a capsule.
    var controlCorner: Double? { nil }

    /// The to-do tick: nil is a circle.
    var tickCorner: Double? { nil }

    /// The day graphic's stroke weight multiplier.
    var lineScale: Double { 1.05 }

    /// The Inter weight for headings and emphasis. Body copy stays Regular.
    var emphasisFont: String { "Inter-SemiBold" }

    /// Titles set in the emphasis weight.
    var heavyTitles: Bool { true }

    /// Framed surface token weights for wash/edge fallback calculations.
    var card: (fill: Double, edge: Double, edgeWidth: Double) { (0.05, 0.10, 1) }

    /// No metallic gradient sheen; cards use clean elevated grounds.
    var sheen: Bool { false }

    /// Purposeful neutral Liquid Glass for floating navigation chrome (dock, pill
    /// switchers, circular header buttons) with solid opaque accessibility fallbacks.
    var usesGlass: Bool { true }

    /// Primary opaque card surface: pure white by day, elevated graphite at night.
    var cardSurface: Shade { Shade(0xFFFFFF, 0x16181C) }

    /// Raised surfaces lift cleanly toward white by day and light text wash at night.
    var dayLift: Double? { 20 }

    /// The colour a raised surface with `amount` of wash makes on Slate's background.
    func surface(_ amount: Double) -> Shade {
        func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
            let t = min(max(t, 0), 1)
            return (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
        }
        let day = dayLift.map { mix(background.light, (1, 1, 1), amount * $0) } ?? mix(background.light, text.light, amount)
        return Shade(day, mix(background.dark, text.dark, amount))
    }
}

/// The colour you choose for "now" and primary actions. Runa keeps one solid accent
/// with one meaning; six curated tones all pair cleanly with Slate by day and night
/// and pass WCAG 2.1 AA (>= 4.5:1) on page, card, and filled controls.
enum Accent: String, CaseIterable, Identifiable {
    case cobalt, slate, iris, tide, salmon, signal

    var id: String { rawValue }

    /// Human-readable label shown in Settings and onboarding.
    /// `.slate` keeps its `"slate"` raw value for storage stability while reading as `"Mono"`.
    var name: String {
        switch self {
        case .slate: "Mono"
        default: rawValue.capitalized
        }
    }

    /// Maps current raw values and retired legacy accents from earlier builds cleanly
    /// onto the 6 curated accents, defaulting new installs to Cobalt.
    static func migrated(from rawValue: String?) -> Accent {
        guard let raw = rawValue?.lowercased() else { return .cobalt }
        if let exact = Accent(rawValue: raw) { return exact }
        switch raw {
        case "mono": return .slate
        case "rose", "red": return .salmon
        case "apricot", "ochre": return .signal
        case "volt", "moss", "fern", "sky": return .tide
        case "plum": return .iris
        default: return .cobalt
        }
    }

    /// The colour by day and by night. Every shade is contrast-proven in `PaletteTests`.
    var shade: Shade {
        switch self {
        case .cobalt: Shade(0x0B45EB, 0x569BFF)   // electric cobalt (default)
        case .slate:  Shade(0x181A1F, 0xE2E5EB)   // pure monochrome, zero colour cast
        case .iris:   Shade(0x6A55A8, 0xB7A6EC)   // architectural violet-indigo
        case .tide:   Shade(0x2F6A86, 0x8CC2DC)   // calm mineral teal
        case .salmon: Shade(0xA44E39, 0xF0A08A)   // warm terracotta (Runa's original accent)
        case .signal: Shade(0xB83D0B, 0xFF6B1A)   // editorial vermilion-orange
        }
    }

    /// The same as `shade`, as the tuples views expect.
    var rgb: (light: RGB, dark: RGB) { (shade.light, shade.dark) }

    /// Filled controls use the solid accent itself (never a paler tint).
    var fill: Shade { shade }

    /// Words on filled controls use the background colour.
    var inkOnFill: Shade? { nil }
}

/// WCAG 2.1 contrast ratio between two colours, 1 to 21.
enum Contrast {
    static func ratio(_ a: RGB, _ b: RGB) -> Double {
        func channel(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        func luminance(_ c: RGB) -> Double { 0.2126 * channel(c.0) + 0.7152 * channel(c.1) + 0.0722 * channel(c.2) }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
