import SwiftUI
import TipKit

/// One-time hints for what's behind a hold or a drag (owner, Dec 18: "more dynamic: long
/// press, hidden features like drag… the app must communicate how it works"). A hidden
/// gesture has no signifier, so people don't find it (Norman, 2013); a hint shown once,
/// in place, the first time it's useful, teaches it without a tour (Carroll, 1990).
/// Each shows at most once, no more than one a day, and goes for good once you've used
/// the feature or closed it.
struct HoldTodoTip: Tip {
    var title: Text { Text("There's more on each to-do") }
    var message: Text? {
        #if os(macOS)
        Text("Right-click one to rename, send, push or delete it.")
        #else
        Text("Hold one to rename, send, push or delete it. Tap it to edit.")
        #endif
    }
    var image: Image? { Image(systemName: "hand.tap") }
}

struct DragBlockTip: Tip {
    var title: Text { Text("Drag a planned block to move it") }
    var message: Text? { Text("Hold one to mark it done or take it off your calendar. Tap empty time to see that day.") }
    var image: Image? { Image(systemName: "hand.draw") }
}

enum RunaTips {
    static func start() {
        #if DEBUG && targetEnvironment(simulator)
        // Screenshots with seeded data stay clean unless asked for: -RunaTips YES.
        if ProcessInfo.processInfo.arguments.contains("-RunaSeed") {
            if UserDefaults.standard.bool(forKey: "RunaTips") {
                try? Tips.resetDatastore()
                Tips.showAllTipsForTesting()
            } else {
                Tips.hideAllTipsForTesting()
            }
        }
        #endif
        try? Tips.configure([.displayFrequency(.daily)])
    }
}

extension View {
    /// A tip in Runa's colours, on its card surface.
    func runaTip() -> some View {
        self
            .tipBackground(Theme.cardBackground)
            .tint(Theme.accentText)
    }
}
