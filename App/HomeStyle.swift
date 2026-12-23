import Foundation

/// How much the home screen shows (owner, Dec 18: "they also let the user decide how
/// simple or complicated their feed is, we def need that"). Three presets to start from,
/// then each section on or off. People prefer, and are faster with, interfaces they shape
/// themselves over ones that rearrange themselves (Findlater & McGrenere, 2004), and
/// starting from a few presets keeps the choice quick (Hick's law).
///
/// On iPhone the day is always there (the week strip, the one thing to do, the list), and
/// these are what comes under it. New installs start with Simple since Dec 21 (the owner:
/// "start small, make sure it's all working, and then build off of that").
enum HomeSection: String, CaseIterable, Identifiable {
    case wrap, graphic, card, todos, worth, schedule

    var id: String { rawValue }

    /// What this device has. The iPhone's Today is its one bold block and the day's list
    /// (`TodayView`), so the day card, to-dos and coming up aren't separate sections there.
    /// The day graphic came off the iPhone on Dec 22: it said again what the strip and the
    /// list say, and a scroll that began on it went nowhere (Design/Decisions.md).
    static var offered: [HomeSection] {
        #if os(iOS)
        return [.wrap, .worth]
        #else
        return allCases
        #endif
    }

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
        case .card: return "Today or tomorrow in a sentence, with its events and to-dos."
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
        #if os(iOS)
        switch self {
        case .simple: return "What to do now, your day as one list, and what's still open tonight. Nothing else."
        case .standard: return "Simple, plus Worth knowing: what Runa noticed in the week ahead."
        case .full: return "Standard, plus each to-do's difficulty and size, and how hard each event is."
        }
        #else
        switch self {
        case .simple: return "What to do next, your day drawn, your to-dos, and what's still open tonight. Nothing else."
        case .standard: return "Everything, kept light: the day card, Worth knowing and what's coming up."
        case .full: return "Everything, plus each to-do's difficulty and size and how hard each event is."
        }
        #endif
    }

    var sections: Set<HomeSection> {
        #if os(iOS)
        switch self {
        case .simple: return [.wrap]
        case .standard: return [.wrap, .worth]
        case .full: return Set(HomeSection.offered)
        }
        #else
        switch self {
        // Tonight and Your week are in Simple too: they show only in the evening and on
        // the week's first day, and each ends in something to do, like the to-dos.
        case .simple: return [.wrap, .graphic, .todos]
        case .standard, .full: return Set(HomeSection.allCases)
        }
        #endif
    }

    /// The fuller detail (`RunaSettings.moreDetail`).
    var detail: Bool { self == .full }
}
