import Foundation

/// Your look and accent, saved in the App Group so the widget matches the app.
/// The colours themselves are in `Palette.swift`.

extension Accent {
    static let key = "accent"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: RunaSnapshot.appGroup) }

    /// The choice as saved, read fresh. The widget uses this: its process can outlive
    /// a change made in the app. Iris until you pick (Dec 18, the owner's call: Slate
    /// with Iris is Runa's default look, by day and at night).
    static var saved: Accent {
        defaults?.string(forKey: key).flatMap(Accent.init(rawValue:)) ?? .iris
    }

    /// Whether an accent has ever been saved on this device.
    static var isSaved: Bool { defaults?.string(forKey: key) != nil }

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

    /// Slate until you pick: Runa's default look since Dec 18 (the owner's call, after
    /// seeing the options side by side; the old default, Soft in terracotta, read as
    /// brown by day). Anyone who set Runa up before looks were saved keeps Soft: see
    /// `RunaSettings.init`.
    static var saved: Look {
        defaults?.string(forKey: key).flatMap(Look.init(rawValue:)) ?? .slate
    }

    /// Whether a look has ever been saved on this device.
    static var isSaved: Bool { defaults?.string(forKey: key) != nil }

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
