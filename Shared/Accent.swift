import Foundation

/// The colour you choose for "now". Runa still has one accent with one meaning (the
/// running thing, what you've picked); you only choose which colour it is.
///
/// A fixed set rather than a free colour picker, so every colour is checked against
/// the sage day background and the near-black night background. The accent is also
/// used for small text, so the new colours reach 4.5:1 (WCAG 2.1 AA for text).
/// Salmon by day is 3.9:1: enough for marks and large text, short of AA for small
/// text. Kept as it was until the owner decides whether to deepen it. No red on
/// purpose: Runa never uses a warning colour (see `ProgressLine`).
///
/// Stored in the App Group so the widget uses the same colour.
enum Accent: String, CaseIterable, Identifiable {
    case salmon, ochre, tide, iris, rose

    static let key = "accent"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .salmon: "Salmon"
        case .ochre: "Ochre"
        case .tide: "Tide"
        case .iris: "Iris"
        case .rose: "Rose"
        }
    }

    /// RGB for the day (light) and night (dark) backgrounds. Contrast against
    /// #E8EEE2 / #121110 in the comments.
    var rgb: (light: (Double, Double, Double), dark: (Double, Double, Double)) {
        switch self {
        case .salmon: ((0.722, 0.353, 0.263), (0.941, 0.627, 0.541))  // #B85A43 3.9:1 / #F0A08A 9.1:1
        case .ochre: ((0.541, 0.392, 0.086), (0.878, 0.706, 0.345))   // #8A6416 4.5:1 / #E0B458 9.7:1
        case .tide: ((0.184, 0.416, 0.525), (0.549, 0.761, 0.863))    // #2F6A86 5.0:1 / #8CC2DC 9.8:1
        case .iris: ((0.416, 0.333, 0.659), (0.718, 0.651, 0.925))    // #6A55A8 5.1:1 / #B7A6EC 8.7:1
        case .rose: ((0.659, 0.271, 0.431), (0.933, 0.616, 0.745))    // #A8456E 4.8:1 / #EE9DBE 9.2:1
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
