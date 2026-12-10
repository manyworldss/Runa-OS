import Foundation

/// The colour you choose for "now". Runa still has one accent with one meaning (the
/// running thing, what you've picked); you only choose which colour it is.
///
/// A fixed set rather than a free colour picker, so every colour is checked against
/// the off-white day background and the near-black night background. The accent is also
/// used for small text, so every colour reaches 4.5:1 (WCAG 2.1 AA for text).
/// Salmon by day was #B85A43 (3.9:1) and was deepened to pass. Ten colours,
/// greens included. No red on purpose: Runa never uses a warning colour (see
/// `ProgressLine`).
///
/// Stored in the App Group so the widget uses the same colour.
enum Accent: String, CaseIterable, Identifiable {
    // Warm to cool, so the picker reads as a spectrum. Pairs of tints (apricot and
    // ochre, moss and fern, tide and sky, iris and plum) for people who like a family
    // but not the exact shade.
    case salmon, rose, apricot, ochre, moss, fern, tide, sky, iris, plum

    static let key = "accent"

    var id: String { rawValue }

    var name: String { rawValue.capitalized }

    /// RGB for the day (light) and night (dark) backgrounds. Contrast against
    /// #EDEBE4 / #121110 in the comments; all at least 4.5:1.
    var rgb: (light: (Double, Double, Double), dark: (Double, Double, Double)) {
        switch self {
        case .salmon: ((0.643, 0.306, 0.224), (0.941, 0.627, 0.541))   // #A44E39 4.7 / #F0A08A 9.1
        case .rose: ((0.659, 0.271, 0.431), (0.933, 0.616, 0.745))     // #A8456E 4.7 / #EE9DBE 9.2
        case .apricot: ((0.604, 0.353, 0.071), (0.949, 0.698, 0.439))  // #9A5A12 4.6 / #F2B270 10.2
        case .ochre: ((0.494, 0.384, 0.071), (0.878, 0.753, 0.376))    // #7E6212 4.8 / #E0C060 10.7
        case .moss: ((0.290, 0.416, 0.165), (0.663, 0.769, 0.498))     // #4A6A2A 5.2 / #A9C47F 9.8
        case .fern: ((0.180, 0.431, 0.314), (0.498, 0.816, 0.659))     // #2E6E50 5.1 / #7FD0A8 10.3
        case .tide: ((0.184, 0.416, 0.525), (0.549, 0.761, 0.863))     // #2F6A86 5.0 / #8CC2DC 9.8
        case .sky: ((0.176, 0.384, 0.659), (0.616, 0.737, 0.949))      // #2D62A8 5.1 / #9DBCF2 9.8
        case .iris: ((0.416, 0.333, 0.659), (0.718, 0.651, 0.925))     // #6A55A8 5.1 / #B7A6EC 8.7
        case .plum: ((0.541, 0.290, 0.549), (0.851, 0.627, 0.855))     // #8A4A8C 5.1 / #D9A0DA 9.0
        }
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: RunaSnapshot.appGroup) }

    /// The choice as saved, read fresh. The widget uses this: its process can outlive
    /// a change made in the app.
    static var saved: Accent {
        defaults?.string(forKey: key).flatMap(Accent.init(rawValue:)) ?? .salmon
    }

    /// Read once, then kept in memory, because the app's views read the accent many
    /// times a frame. Only the app changes it, through the setter.
    nonisolated(unsafe) private static var cached: Accent?

    static var current: Accent {
        get {
            if let cached { return cached }
            let value = saved
            cached = value
            return value
        }
        set {
            cached = newValue
            defaults?.set(newValue.rawValue, forKey: key)
        }
    }
}
