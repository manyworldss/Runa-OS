import Foundation

/// Your saved look and accent in the App Group so the widget matches the app.
/// The colours themselves live in `Palette.swift`.

extension Accent {
    static let key = "accent"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: RunaSnapshot.appGroup) }

    /// The choice as saved, read fresh (with graceful migration for retired legacy accents
    /// and Cobalt as the default on fresh installs). The widget uses this because its
    /// process can outlive a change made in the app.
    static var saved: Accent {
        migrated(from: defaults?.string(forKey: key))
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

    /// Slate is Runa's single architectural surface; any retired look value migrates here.
    static var saved: Look {
        migrated(from: defaults?.string(forKey: key))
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
