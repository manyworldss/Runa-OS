import Foundation

// Runa's colours as plain numbers, with no UI framework, so they can be compiled into
// the app, the widget and the test package alike. `PaletteTests` checks every look
// against every accent, by day and by night, for readable contrast.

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

    /// From hex, e.g. Shade(0xEDEBE4, 0x121110).
    init(_ light: Int, _ dark: Int) {
        func rgb(_ hex: Int) -> RGB {
            (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
        }
        self.init(rgb(light), rgb(dark))
    }
}

/// How Runa looks: the surface, the text, the type weight, the corners, and the
/// day line's mark and thickness (the mark is set in the app, `Look.mark`, since it
/// belongs to the day line's code). Separate from the accent (which colour means "now") and from
/// Day / Night, so the three combine. Each look comes as a whole (its palette, weight
/// and shapes together), so no combination looks like a mistake.
///
/// People customise partly to say who they are (Marathe & Sundar, CHI 2011), so you
/// pick yours in setup, with the screen changing as you tap. Soft is Runa as it was
/// until build 13, and what anyone who set up earlier keeps.
enum Look: String, CaseIterable, Identifiable {
    case soft, graphite, steel, volt, carbon

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    /// A few words for the picker.
    var summary: String {
        switch self {
        case .soft: "Warm, rounded, pastel. Loops"
        case .graphite: "Neutral, bold, signal orange. Pulses"
        case .steel: "Cool, technical, cobalt. Arcs"
        case .volt: "Black and white, hard edges. Spikes"
        case .carbon: "Gunmetal and black, red. Pulses"
        }
    }

    // Contrast against each background is in `PaletteTests`: text at least 7:1,
    // secondary text and every accent at least 4.5:1 (WCAG 2.1 AA for text).
    var background: Shade {
        switch self {
        case .soft: Shade(0xEDEBE4, 0x121110)      // warm off-white / warm near-black
        case .graphite: Shade(0xF3F3F0, 0x0D0D0E)  // neutral, no warm cast
        case .steel: Shade(0xEDF0F3, 0x0E1116)     // blue-grey / blue-black
        case .volt: Shade(0xFFFFFF, 0x000000)      // white / black
        case .carbon: Shade(0xEAEBED, 0x141517)    // brushed aluminium / gunmetal black
        }
    }

    var text: Shade {
        switch self {
        case .soft: Shade(0x1C1B19, 0xD8CCA6)      // khaki at night
        case .graphite: Shade(0x0D0D0E, 0xF0EFEA)  // bone white at night
        case .steel: Shade(0x0E1116, 0xE7EAEE)
        case .volt: Shade(0x000000, 0xFFFFFF)
        case .carbon: Shade(0x111214, 0xECECEA)
        }
    }

    /// Labels, details, anything secondary.
    var muted: Shade {
        switch self {
        case .soft: Shade(0x5F5C54, 0x8F876F)
        case .graphite: Shade(0x5A5A57, 0x8C8C88)
        case .steel: Shade(0x535D6B, 0x8792A1)
        case .volt: Shade(0x5E5E5E, 0x8A8A8A)
        case .carbon: Shade(0x54575C, 0x8E9298)
        }
    }

    /// The accent that comes with the look when you pick it. You can change it after.
    var accent: Accent {
        switch self {
        case .soft: .salmon
        case .graphite: .signal
        case .steel: .cobalt
        case .volt: .volt
        case .carbon: .red
        }
    }

    /// Corners, as a share of Soft's: a 22 pt card is 10 pt in Graphite, 8 in Steel, 7 in
    /// Carbon, 2 in Volt.
    var cornerScale: Double {
        switch self {
        case .soft: 1
        case .graphite: 0.45
        case .steel: 0.36
        case .volt: 0.1
        case .carbon: 0.3
        }
    }

    /// Buttons, chips and tags: nil is a capsule (Soft), otherwise this corner.
    var controlCorner: Double? {
        switch self {
        case .soft: nil
        case .graphite: 6
        case .steel: 4
        case .volt: 2
        case .carbon: 5
        }
    }

    /// The to-do tick: nil is a circle (Soft), otherwise a square with this corner.
    var tickCorner: Double? {
        switch self {
        case .soft: nil
        case .graphite: 4
        case .steel: 3
        case .volt: 0
        case .carbon: 2
        }
    }

    /// The day line's strokes, as a share of Soft's.
    var lineScale: Double {
        switch self {
        case .soft: 1
        case .graphite: 1.15
        case .steel: 1.05
        case .volt: 1.3
        case .carbon: 1.2
        }
    }

    /// The Inter weight for headings and emphasis. Body text stays Regular in every
    /// look: heavy running text is harder to read, and the weight is for structure.
    var emphasisFont: String {
        switch self {
        case .soft: "Inter-Medium"
        case .graphite: "Inter-Bold"
        case .steel: "Inter-SemiBold"
        case .volt: "Inter-ExtraBold"
        case .carbon: "Inter-Bold"
        }
    }

    /// Titles (the date, screen and step titles) set in the emphasis weight too, not
    /// Regular. Soft keeps light titles.
    var heavyTitles: Bool { self != .soft }

    /// The day card and other framed surfaces: how much of the text colour fills them,
    /// how strong their edge is, and how thick.
    var card: (fill: Double, edge: Double, edgeWidth: Double) {
        switch self {
        case .soft: (0.05, 0.12, 1)
        case .graphite: (0.04, 0.22, 1)
        case .steel: (0.05, 0.16, 1)
        case .volt: (0, 1, 1.5)
        case .carbon: (0.07, 0.2, 1)
        }
    }

    /// Framed surfaces lit from above, like brushed metal: a little lighter along the
    /// top edge, fading down. Carbon only; the others are flat.
    var sheen: Bool { self == .carbon }
}

/// The colour you choose for "now". Runa still has one accent with one meaning (the
/// running thing, what you've picked); you only choose which colour it is.
///
/// A fixed set rather than a free colour picker, so every colour is checked against
/// every look's background, by day and by night. The accent is also used for small
/// text, so every colour reaches 4.5:1 (WCAG 2.1 AA for text).
///
/// Red was left out on purpose until build 14, because red reads as a warning and
/// Runa never warns. It's in now, with Carbon, because it was asked for; the rule it
/// keeps is that red is only ever the colour you picked for "now", never a signal
/// that something is wrong. Runa still doesn't colour anything by how bad it is.
enum Accent: String, CaseIterable, Identifiable {
    // Warm to cool, so the picker reads as a spectrum. Soft pairs of tints (apricot and
    // ochre, moss and fern, tide and sky, iris and plum), and four strong colours
    // (red, signal, volt, cobalt) that come with the harder looks.
    case salmon, rose, red, signal, apricot, ochre, volt, moss, fern, tide, sky, cobalt, iris, plum

    var id: String { rawValue }

    var name: String { rawValue.capitalized }

    /// The colour by day and by night. Contrast against the Soft backgrounds
    /// (#EDEBE4 / #121110) in the comments; every look is checked in `PaletteTests`.
    var shade: Shade {
        switch self {
        case .salmon: Shade(0xA44E39, 0xF0A08A)   // 4.7 / 9.1
        case .rose: Shade(0xA8456E, 0xEE9DBE)     // 4.7 / 9.2
        case .red: Shade(0xB3141B, 0xFF4D4D)      // 5.8 / 5.8 (5.8 / 5.6 on Carbon)
        case .signal: Shade(0xB83D0B, 0xFF6B1A)   // 4.7 / 6.6
        case .apricot: Shade(0x9A5A12, 0xF2B270)  // 4.6 / 10.2
        case .ochre: Shade(0x7E6212, 0xE0C060)    // 4.8 / 10.7
        case .volt: Shade(0x476F00, 0xC8F23C)     // 5.0 / 14.6
        case .moss: Shade(0x4A6A2A, 0xA9C47F)     // 5.2 / 9.8
        case .fern: Shade(0x2E6E50, 0x7FD0A8)     // 5.1 / 10.3
        case .tide: Shade(0x2F6A86, 0x8CC2DC)     // 5.0 / 9.8
        case .sky: Shade(0x2D62A8, 0x9DBCF2)      // 5.1 / 9.8
        case .cobalt: Shade(0x1D4ED8, 0x4C7DFF)   // 5.6 / 5.1
        case .iris: Shade(0x6A55A8, 0xB7A6EC)     // 5.1 / 8.7
        case .plum: Shade(0x8A4A8C, 0xD9A0DA)     // 5.1 / 9.0
        }
    }

    /// The same as `shade`, as the tuples the views were written against.
    var rgb: (light: RGB, dark: RGB) { (shade.light, shade.dark) }

    /// Filled controls (Block it, Continue). Usually the accent itself, with the
    /// background colour for the words on it. Volt is the exception: its bright green
    /// is too light for text on a light background, so by day the text and line use a
    /// deep olive while buttons keep the bright fill, with black words on it.
    var fill: Shade {
        self == .volt ? Shade(0xC8F23C, 0xC8F23C) : shade
    }

    /// The words on a filled control, when they aren't simply the background colour.
    var inkOnFill: Shade? {
        self == .volt ? Shade(0x000000, 0x000000) : nil
    }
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
