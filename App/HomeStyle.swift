import Foundation

/// How much the home screen shows (owner, Dec 18: "they also let the user decide how
/// simple or complicated their feed is, we def need that"). Three presets to start from,
/// then each section on or off. People prefer, and are faster with, interfaces they shape
/// themselves over ones that rearrange themselves (Findlater & McGrenere, 2004), and
/// starting from a few presets keeps the choice quick (Hick's law).
///
/// What to do next (the suggestion card) always shows: it's the one thing Runa exists for.
enum HomeSection: String, CaseIterable, Identifiable {
    case wrap, graphic, card, todos, worth, schedule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wrap: return "Tonight and Your week"
        case .graphic: return "Day graphic"
        case .card: return "Day card"
        case .todos: return "To-dos"
        case .worth: return "Worth knowing"
        case .schedule: return "Coming up"
        }
    }

    var detail: String {
        switch self {
        case .wrap: return "Tonight, from your evening hour: what's still open from today, with one tap to move it. Your week, on the day your week starts: the 7 days ahead."
        case .graphic: return "Your day drawn as a bar, ring, arc or line."
        case .card: return "Today or tomorrow in a sentence, with its events and what's due."
        case .todos: return "Your next few to-dos."
        case .worth: return "What Runa noticed in the week ahead, with what you can do about it."
        case .schedule: return "What's next on your calendar."
        }
    }
}

enum HomeStyle: String, CaseIterable, Identifiable {
    case simple, standard, full

    var id: String { rawValue }

    var title: String {
        switch self {
        case .simple: return "Simple"
        case .standard: return "Standard"
        case .full: return "Full"
        }
    }

    var summary: String {
        switch self {
        case .simple: return "What to do next, your day drawn, your to-dos, and what's still open tonight. Nothing else."
        case .standard: return "Everything, kept light: the day card, Worth knowing and what's coming up."
        case .full: return "Everything, plus each to-do's difficulty and size and how hard each event is."
        }
    }

    var sections: Set<HomeSection> {
        switch self {
        // Tonight and Your week are in Simple too: they show only in the evening and on
        // the week's first day, and each ends in something to do, like the to-dos.
        case .simple: return [.wrap, .graphic, .todos]
        case .standard, .full: return Set(HomeSection.allCases)
        }
    }

    /// The fuller detail (`RunaSettings.moreDetail`).
    var detail: Bool { self == .full }
}
