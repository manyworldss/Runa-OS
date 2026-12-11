import Foundation

/// Your look and accent, saved in the App Group so the widget matches the app.
/// The colours themselves are in `Palette.swift`.

extension Accent {
    static let key = "accent"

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

extension Look {
    static let key = "look"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: RunaSnapshot.appGroup) }

    /// Soft if you set Runa up before looks existed: it's how Runa looked then.
    static var saved: Look {
        defaults?.string(forKey: key).flatMap(Look.init(rawValue:)) ?? .soft
    }

    nonisolated(unsafe) private static var cached: Look?

    static var current: Look {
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
