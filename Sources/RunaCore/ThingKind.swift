import Foundation

/// What sort of thing a to-do is, by its own words, for the icon beside it. A picture you know
/// is quicker to find in a list than the words next to it (the picture superiority effect;
/// Paivio & Csapo, 1973), as long as it's right, so anything that isn't plain gets a plain tick.
///
/// Only the icon and the words on its button go by this. Nothing's ordered or timed by it.
public enum ThingKind: String, Sendable, CaseIterable {
    case call, shopping, gift, pack, study, books, papers, mail, pay, travel, exercise, write, clean, other

    public static func of(_ name: String) -> ThingKind {
        let words = name.lowercased().split { !$0.isLetter && $0 != "'" }.map(String.init)
        guard let first = words.first else { return .other }
        let all = Set(words)
        func has(_ any: Set<String>) -> Bool { !all.isDisjoint(with: any) }
        // What you do with it says more than what it's about: "Email the library" is an email.
        switch first {
        case "call", "phone", "ring": return .call
        case "email", "mail", "text", "message", "reply", "send": return .mail
        case "pack": return .pack
        case "pay": return .pay
        case "study", "revise": return .study
        case "write", "draft", "edit", "proofread": return .write
        case "clean", "wash", "vacuum", "tidy", "mop": return .clean
        default: break
        }
        if has(["gift", "gifts", "present"]) { return .gift }
        if AppleReminders.isGroceryRun(name) { return .shopping }
        if has(["passport", "license", "visa", "id"]) { return .papers }
        if has(["library", "book", "books"]), first != "book" { return .books }
        if has(["laundry", "dishes"]) { return .clean }
        if has(["flight", "flights", "hotel", "airport"]) { return .travel }
        if has(["gym", "workout", "run", "yoga"]) { return .exercise }
        if has(["bill", "bills", "rent", "invoice", "tax", "taxes"]) { return .pay }
        if has(["midterm", "exam", "quiz", "homework", "chapter"]) { return .study }
        return .other
    }
}
