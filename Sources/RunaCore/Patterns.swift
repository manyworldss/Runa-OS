import Foundation

/// Compiled text patterns, kept once made. Compiling a pattern costs far more than
/// matching it, and the quick-add line is read again on every keystroke and every
/// sentence heard, several times per screen update: until Dec 18 each read compiled
/// about twenty patterns and a date detector from scratch (the owner: typing and the
/// voice box felt slow). Both kinds are immutable once made and safe to share.
enum Patterns {
    private static let lock = NSLock()
    private static var compiled: [String: NSRegularExpression] = [:]

    static func regex(_ pattern: String) -> NSRegularExpression? {
        lock.lock()
        defer { lock.unlock() }
        if let made = compiled[pattern] { return made }
        guard let made = try? NSRegularExpression(pattern: pattern) else { return nil }
        compiled[pattern] = made
        return made
    }

    #if canImport(Darwin)
    /// Apple's date reader (the one that underlines dates in Messages).
    static let dates = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
    #endif
}
