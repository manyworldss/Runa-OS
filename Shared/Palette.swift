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
/// day line's thickness. Separate from the accent (which colour means "now"), from
/// Day / Night, and from how the day is drawn (bar, ring or line, `DayGraphic` in the
/// app), so they all combine. Each look comes as a whole (its palette, weight
/// and shapes together), so no combination looks like a mistake.
///
/// People customise partly to say who they are (Marathe & Sundar, CHI 2011), so you
/// pick yours in setup, with the screen changing as you tap. Soft is Runa as it was
/// until build 13, and what anyone who set up earlier keeps.
enum Look: String, CaseIterable, Identifiable {
    case soft, graphite, steel, volt, carbon, clay, slate, tide, grove, ember, midnight

    var id: String { rawValue }

    /// Slate has been called Dusk since Dec 22. The raw value is what's saved, so it stays.
    var name: String { self == .slate ? "Dusk" : rawValue.capitalized }

    /// The five on offer. Each is a whole: page, cards, the colour you tap, the light in the
    /// icons and the sky on Today, chosen to go together (owner, Dec 22: "if we just make 4
    /// or 5 themes that just look pretty, all together, then we don't have to worry about
    /// having so many different choices"). Before, it was seven looks times sixteen accents,
    /// and most of those 112 had never been looked at by anyone.
    static let themes: [Look] = [.slate, .tide, .grove, .ember, .midnight]

    /// What the picker shows: the five, and an older look for whoever still has it.
    static func offered(keeping selected: Look?) -> [Look] {
        themes + [selected].compactMap { $0 }.filter { !themes.contains($0) }
    }

    /// How far cards sit off the page: the shadow under them, by day and at night, how
    /// soft it is and how far it falls. Depth by shadow as well as by lightness (the
    /// owner, Dec 18: "more shadows on certain looks… adds good depth"). Volt stays flat:
    /// its cards are outlines. Night shadows are stronger, since a soft one barely shows
    /// on a dark page.
    var elevation: (day: Double, night: Double, radius: Double, y: Double) {
        switch self {
        case .soft: (0.08, 0.40, 16, 6)
        case .clay: (0.10, 0.45, 16, 6)
        case .slate, .tide, .grove, .ember, .midnight: (0.07, 0.40, 18, 6)
        case .carbon: (0.14, 0.50, 10, 4)
        case .graphite, .steel: (0.06, 0.35, 12, 4)
        case .volt: (0, 0, 0, 0)
        }
    }

    /// A few words for the picker.
    var summary: String {
        switch self {
        case .soft: "Warm, rounded, pastel"
        case .graphite: "Neutral, bold, orange"
        case .steel: "Cool, technical, cobalt"
        case .volt: "Black and white, high contrast"
        case .carbon: "Gunmetal and black, red"
        case .clay: "Earthy brown and cream, moss"
        case .slate: "Purple and gold"
        case .tide: "Deep water and coral"
        case .grove: "Forest and morning sun"
        case .ember: "Wine, rose and firelight"
        case .midnight: "Black, white and one light"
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
        // Warm sand / dark clay. Soft's night is warm on paper but reads as near-neutral
        // black; Clay's has eight times the colour (Oklch chroma 0.025 against 0.003) at
        // the same darkness. It can't be lighter: cobalt, the darkest night accent, has
        // to reach 4.5:1 on Clay's cards as well as its background (see `dayLift`), and
        // that caps the card at a luminance of about 0.0125. By day it can't be darker
        // than Soft's for the same reason with apricot.
        case .clay: Shade(0xF6EBDB, 0x1A0E07)
        // Studio light grey by day so pure white #FFFFFF cards lift cleanly. Dusk at night:
        // the deep purple of the app icon's sky (owner, Dec 22: "something that is dark but
        // pops and looks a little bit unique"). It was black with graphite cards, like many
        // apps; Carbon and Volt still are.
        case .slate: Shade(0xF1F2F4, 0x120D22)
        case .tide: Shade(0xEDF3F5, 0x07151C)
        case .grove: Shade(0xEFF4EE, 0x0A1510)
        case .ember: Shade(0xF6F0F1, 0x1B0D13)
        case .midnight: Shade(0xF3F3F4, 0x000000)
        }
    }

    var text: Shade {
        switch self {
        case .soft: Shade(0x1C1B19, 0xD8CCA6)      // khaki at night
        case .graphite: Shade(0x0D0D0E, 0xF0EFEA)  // bone white at night
        case .steel: Shade(0x0E1116, 0xE7EAEE)
        case .volt: Shade(0x000000, 0xFFFFFF)
        case .carbon: Shade(0x111214, 0xECECEA)
        case .clay: Shade(0x2C2019, 0xF2E4D1)      // dark brown by day, cream (not white) at night
        case .slate: Shade(0x0D0F12, 0xF6F2FF)     // near-black / near-white, ≥15:1
        case .tide: Shade(0x0D0F12, 0xEFF8FA)
        case .grove: Shade(0x0D0F12, 0xF1F8F1)
        case .ember: Shade(0x0D0F12, 0xFFF3F2)
        case .midnight: Shade(0x0D0F12, 0xF6F6F7)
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
        case .clay: Shade(0x766559, 0x9B8A7B)
        case .slate: Shade(0x555961, 0xABA1C9)
        case .tide: Shade(0x555961, 0x93AEB8)
        case .grove: Shade(0x555961, 0x9BB3A2)
        case .ember: Shade(0x555961, 0xC3A0A8)
        case .midnight: Shade(0x555961, 0x9C9CA3)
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
        case .clay: .moss
        // Iris since Dec 18, when Slate with Iris became the default look: picking
        // Slate in setup gives you what you saw before you picked.
        case .slate: .iris
        case .tide: .tide
        case .grove: .fern
        case .ember: .rose
        case .midnight: .slate
        }
    }

    /// Corners, as a share of Soft's. Rounded in every look since build 16: until then
    /// the harder looks squared everything off (a 22 pt card was 2 pt in Volt), and
    /// square buttons felt wrong for Runa. Looks now differ in palette, type weight,
    /// line weight and surface (Carbon's lit panels, Volt's outlined cards), never in
    /// shape. To bring the old corners back, return them here and in the two below.
    var cornerScale: Double { 1 }

    /// Buttons, chips and tags: nil is a capsule, in every look.
    var controlCorner: Double? { nil }

    /// The to-do tick: nil is a circle, in every look.
    var tickCorner: Double? { nil }

    /// The day line's strokes, as a share of Soft's.
    var lineScale: Double {
        switch self {
        case .soft: 1
        case .graphite: 1.15
        case .steel: 1.05
        case .volt: 1.3
        case .carbon: 1.2
        case .clay: 1.1
        case .slate, .tide, .grove, .ember, .midnight: 1.05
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
        case .clay: "Inter-SemiBold"
        case .slate, .tide, .grove, .ember, .midnight: "Inter-SemiBold"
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
        case .clay: (0.05, 0.08, 1)
        case .slate, .tide, .grove, .ember, .midnight: (0.05, 0.10, 1)
        }
    }

    /// Framed surfaces lit from above, like brushed metal: a little lighter along the
    /// top edge, fading down. Carbon only; the others are flat.
    var sheen: Bool { self == .carbon }

    /// Purposeful neutral Liquid Glass for floating navigation chrome (dock, pill switchers,
    /// circular header buttons) and subtle specular card rims. Quiet matte looks stay matte.
    var usesGlass: Bool { Look.themes.contains(self) }

    /// The primary opaque card ground for this look. Slate lifts cleanly to pure white
    /// (#FFFFFF) by day and a lighter dusk (#1E1735) at night; other looks derive
    /// their cards from `surface(card.fill)`.
    var cardSurface: Shade {
        switch self {
        case .slate: Shade(0xFFFFFF, 0x1E1735)
        case .tide: Shade(0xFFFFFF, 0x0F242E)
        case .grove: Shade(0xFFFFFF, 0x13241B)
        case .ember: Shade(0xFFFFFF, 0x2B1720)
        case .midnight: Shade(0xFFFFFF, 0x151517)
        default: surface(card.fill)
        }
    }

    /// Raised surfaces (cards, rows, chips) lifted toward white by day, this many times
    /// the share of the page they'd otherwise take, so a card always sits a step lighter
    /// than the page instead of darker. Depth by lightness, as Apple's own grouped
    /// lists do by day and its elevated surfaces do in Dark Mode. At night every look
    /// already lifts: the wash is the light text colour.
    ///
    /// Clay came with it; the other looks got it in build 17. Until then they darkened
    /// their cards by day with a wash of the text colour, which took the darker day
    /// accents under 4.5:1 on a card (apricot 4.2 in Soft, 4.3 in Steel, 4.0 in Carbon).
    /// Carbon lifts a little less: its panels are the most filled, and lit from above
    /// they'd otherwise go nearly white. Volt doesn't lift: its page is already white
    /// and its cards are outlined, not filled. nil keeps the darkening wash.
    var dayLift: Double? {
        switch self {
        case .soft, .graphite, .steel, .clay: 12
        case .slate, .tide, .grove, .ember, .midnight: 20
        case .carbon: 9
        case .volt: nil
        }
    }

    /// The colour a raised surface with `amount` of wash makes on this look's
    /// background, by day and by night (what `Theme.wash` draws).
    func surface(_ amount: Double) -> Shade {
        func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
            let t = min(max(t, 0), 1)
            return (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
        }
        let day = dayLift.map { mix(background.light, (1, 1, 1), amount * $0) } ?? mix(background.light, text.light, amount)
        return Shade(day, mix(background.dark, text.dark, amount))
    }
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
    // Warm to cool, plus pure monochrome Slate (zero colour cast). Soft pairs of tints
    // (apricot and ochre, moss and fern, tide and sky, iris and plum), and strong colours
    // (red, signal, volt, cobalt, slate) for the architectural looks.
    case salmon, rose, red, signal, apricot, gold, ochre, volt, moss, fern, tide, sky, cobalt, iris, plum, slate

    var id: String { rawValue }

    /// What the picker calls it. A name has to be true by day and at night (Dec 18; the
    /// owner: "make sure the names pair with the correct color"). The day shade is dark
    /// enough for text to read on a light page (4.5:1), so a name that means a pale
    /// colour landed on a dark one: by day "Apricot" was brown, "Salmon" terracotta,
    /// "Sky" a denim blue (and a cornflower at night, not a sky). So these name a hue,
    /// not how light it is, and match the swatch both ways. "Signal" didn't say a colour
    /// at all, and the black-and-white accent shared "Slate" with a look that comes in
    /// cobalt. The raw values are unchanged: they're what's saved.
    var name: String {
        switch self {
        case .salmon: "Terracotta"
        case .signal: "Orange"
        case .apricot: "Copper"
        case .fern: "Jade"
        case .sky: "Cornflower"
        case .slate: "Mono"
        default: rawValue.capitalized
        }
    }

    /// The colour by day and by night. Contrast against the Soft backgrounds
    /// (#EDEBE4 / #121110) in the comments; every look is checked in `PaletteTests`.
    var shade: Shade {
        switch self {
        case .salmon: Shade(0xA44E39, 0xF0A08A)   // 4.7 / 9.1
        case .rose: Shade(0xA63D5C, 0xF5A3B0)     // Ember's
        case .red: Shade(0xB3141B, 0xFF4D4D)      // 5.8 / 5.8 (5.8 / 5.6 on Carbon)
        case .signal: Shade(0xB83D0B, 0xFF6B1A)   // 4.7 / 6.6
        case .apricot: Shade(0x9A5A12, 0xF2B270)  // 4.6 / 10.2
        // Gold (Dec 17). Saturated where Ochre is dusty. Yellow is the lightest hue, so a
        // gold that reads as text on white has to be dark: by day it's a deep old gold,
        // close to Ochre, and it only looks like bright gold at night.
        case .gold: Shade(0x8C6200, 0xF2C230)     // 4.6 / 10.6 (4.6 on white)
        case .ochre: Shade(0x7E6212, 0xE0C060)    // 4.8 / 10.7
        case .volt: Shade(0x476F00, 0xC8F23C)     // 5.0 / 14.6
        case .moss: Shade(0x4A6A2A, 0xA9C47F)     // 5.2 / 9.8
        case .fern: Shade(0x2B6B47, 0x93D3A2)     // Grove's
        case .tide: Shade(0x12677A, 0x7CCFE0)     // Tide's
        case .sky: Shade(0x2D62A8, 0x9DBCF2)      // 5.1 / 9.8
        case .cobalt: Shade(0x0B45EB, 0x569BFF)   // 6.1 / 6.7 (architectural electric cobalt)
        case .iris: Shade(0x6A55A8, 0xB7A6EC)     // 5.1 / 8.7
        case .plum: Shade(0x8A4A8C, 0xD9A0DA)     // 5.1 / 9.0
        case .slate: Shade(0x18181B, 0xF2F2F4)    // Midnight's: no colour at all
        }
    }

    /// The light wash for open time on the day graphics, and how strong it is by day and
    /// by night. It isn't text, so it needn't reach 4.5:1 (`PaletteTests` checks it still
    /// stands out from the card). Night washes are stronger: a fifth of a colour on a dark
    /// card read as murk. Gold washes with bright gold: its readable day shade is a dark
    /// old gold, and a fifth of that on white is beige.
    var wash: (shade: Shade, day: Double, night: Double) {
        switch self {
        case .gold, .volt: (fill, 0.32, 0.3)
        default: (shade, 0.18, 0.28)
        }
    }

    /// The same as `shade`, as the tuples the views were written against.
    var rgb: (light: RGB, dark: RGB) { (shade.light, shade.dark) }

    /// The colour itself, as you'd name it: the swatch, filled buttons, the day drawings,
    /// rings and dots. Most accents read as text at their true colour, so this is `shade`.
    ///
    /// Gold and Volt can't: yellow and yellow-green are so light that a version readable
    /// as words on white (4.5:1) is a different colour, mustard and olive. Build 16 used
    /// that dark version everywhere by day, so there'd be one green on a screen, and the
    /// owner saw it for what it was (Dec 18): "gold and volt turn into very dark
    /// versions". Now they stay gold and volt on everything that isn't words, with dark
    /// words on their buttons, and words that would have been in them use the look's
    /// text colour by day (`dayWordsInInk`). Material's colour roles and Apple's own
    /// yellow split the same way: a bright colour for fills, never for small text.
    var fill: Shade {
        switch self {
        case .gold: Shade(0xE3A914, 0xF2C230)
        case .volt: Shade(0x9FD21A, 0xC8F23C)
        default: shade
        }
    }

    /// The words on a filled control, when they aren't simply the background colour:
    /// near-black on gold and volt, which are light in both modes.
    var inkOnFill: Shade? {
        switch self {
        case .gold, .volt: Shade(0x17150F, 0x17150F)
        default: nil
        }
    }

    /// By day, words that would be in the accent use the look's text colour instead,
    /// because the only readable version of this colour is a different colour.
    var dayWordsInInk: Bool { self == .gold || self == .volt }

    /// The light in a theme: the second tone inside its icons, and the day on the soonest
    /// to-do (owner, Dec 22). nil for the older accents, whose icons use the accent itself.
    private var light: Shade? {
        switch self {
        case .iris: Shade(0xF0A63A, 0xFFC46B)
        case .tide: Shade(0xFF8A66, 0xFF9E80)
        case .fern: Shade(0xE9AE2C, 0xF6C453)
        case .rose: Shade(0xF39A35, 0xFFB35C)
        case .slate: Shade(0xEDB440, 0xFFD27A)
        default: nil
        }
    }

    var glow: Shade { light ?? fill }

    /// Has a light of its own: the five themes.
    var isLit: Bool { light != nil }

    /// The sky on Today's one bold block, drawn like the app icon. The same by day and at
    /// night.
    struct Sky {
        /// Overhead, and halfway down. White words sit on these two.
        let top: RGB, middle: RGB
        /// Where the sky meets the land. No words here at ordinary text sizes.
        let horizon: RGB
        /// The far hill, and the ground the title and buttons sit on.
        let hill: RGB, ground: RGB
        let moon: RGB
    }

    /// Each theme has its own sky, from overhead down to where the light is. The golds
    /// share Dusk's, since a dark gold is brown. The older accents get their colour at dusk,
    /// and Volt gets graphite (a dark volt is olive).
    var sky: Sky {
        func rgb(_ hex: Int) -> RGB { Shade(hex, hex).light }
        func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
            (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
        }
        func sky(_ top: Int, _ middle: Int, _ horizon: Int, hill: Int, ground: Int, moon: Int) -> Sky {
            Sky(top: rgb(top), middle: rgb(middle), horizon: rgb(horizon), hill: rgb(hill), ground: rgb(ground), moon: rgb(moon))
        }
        switch self {
        case .iris, .gold, .ochre: return sky(0x2A1F55, 0x8A4E86, 0xF0A070, hill: 0x4A3576, ground: 0x251A45, moon: 0xFFD9A0)
        case .tide: return sky(0x0C3247, 0x2C7384, 0xFFB199, hill: 0x1D5566, ground: 0x0F2E3D, moon: 0xFFE0CC)
        case .fern: return sky(0x12382A, 0x437A50, 0xE8B85E, hill: 0x2A5A40, ground: 0x143024, moon: 0xFFF0B8)
        case .rose: return sky(0x4A1C3A, 0xA8455F, 0xFFB27A, hill: 0x6E2F4C, ground: 0x351629, moon: 0xFFE2B0)
        case .slate: return sky(0x0E1016, 0x2B3040, 0x8A93A8, hill: 0x2A2E38, ground: 0x16181F, moon: 0xFFFFFF)
        default:
            let hue = self == .volt ? rgb(0x5A5D68) : shade.light
            let top = mix(hue, rgb(0x0D0B14), 0.74), horizon = mix(hue, rgb(0x0D0B14), 0.28)
            return Sky(top: top, middle: mix(top, horizon, 0.6), horizon: horizon, hill: horizon, ground: top, moon: rgb(0xF6F2FF))
        }
    }

    /// The day on the one most pressing to-do ("By tomorrow"). In the theme's light, so
    /// the accent keeps one meaning, something you can tap: in purple, "By tomorrow" looked
    /// like "Free time", which is a link (owner, Dec 22). By day amber can't be read on
    /// white without going brown, so the words are in ink and the clock beside them is lit.
    func soon(on look: Look) -> Shade {
        isLit ? Shade(look.text.light, glow.dark) : words(on: look)
    }

    /// The colour words in the accent take on a look ("Due tomorrow", "Pick time").
    func words(on look: Look) -> Shade {
        dayWordsInInk ? Shade(look.text.light, shade.dark) : shade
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
