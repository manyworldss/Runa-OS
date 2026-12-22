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
    var image: Image? { Glyph.tap.line }
}

struct DragBlockTip: Tip {
    var title: Text { Text("Drag a planned block to move it") }
    var message: Text? { Text("Hold one to mark it done or take it off your calendar. Tap empty time to see that day.") }
    var image: Image? { Glyph.grab.line }
}

/// How someone finds out Runa can look in Reminders. Setup doesn't ask: Apple's question
/// comes only after you've read what it's for and tapped. A request with its reason is
/// turned down about half as often (Android vitals, "Permission denials"). Shown twice at most.
struct RemindersTip: Tip {
    var title: Text { Text("Use Apple's Reminders?") }
    var message: Text? { Text("Runa can show today's here, and check your grocery list before you go.") }
    var image: Image? { Glyph.list.line }
    var actions: [Action] { Action(id: "on", title: "Turn it on") }
    var options: [any TipOption] { Tips.MaxDisplayCount(2) }
}

/// Shown where it helps: you've passed on a weekday daytime, and Runa doesn't know when
/// you work. Setup doesn't ask (owner, Dec 22: "let people decide how they want to use
/// it"), so this is how someone finds out they can say.
struct WorkHoursTip: Tip {
    var title: Text { Text("At work then?") }
    var message: Text? { Text("Tell Runa your work hours and it plans around them, or fits things in if you can.") }
    var image: Image? { Glyph.work.line }
    var actions: [Action] { Action(id: "set", title: "Set work hours") }
    /// It answers what you just did, so it doesn't wait for tomorrow behind another hint.
    /// Three chances to notice it, then it stops.
    var options: [any TipOption] {
        Tips.IgnoresDisplayFrequency(true)
        Tips.MaxDisplayCount(3)
    }

    /// Monday to Friday, 9 to 5: when a person who passes on a time might be at work.
    static func fits(_ time: Date?, calendar: Calendar) -> Bool {
        guard let time, !calendar.isDateInWeekend(time) else { return false }
        return (9..<17).contains(calendar.component(.hour, from: time))
    }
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
    /// A tip in Runa's colours, on its card surface. `act` is what its text button does.
    func runaTip(act: (() -> Void)? = nil) -> some View {
        self
            .tipViewStyle(RunaTipStyle(act: act))
            .tipBackground(Theme.cardBackground)
    }
}

/// Apple's tip draws its button as a full-width block in the accent, with the page's dark
/// text on it: hard to read, and louder than the screen's own main button (seen Dec 22).
/// Here it's words in the accent, and the hint stays the quietest thing on the page.
private struct RunaTipStyle: TipViewStyle {
    var act: (() -> Void)?

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            configuration.image?
                .font(.title3)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xs) {
                configuration.title?
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.text)
                configuration.message?
                    .font(Theme.sans(.footnote))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(configuration.actions) { action in
                    Button {
                        Haptic.choice.play()
                        (act ?? action.handler)()
                    } label: {
                        action.label()
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.accentText)
                            .frame(minHeight: Metrics.target)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                configuration.tip.invalidate(reason: .tipClosed)
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: Metrics.target, height: Metrics.target, alignment: .topTrailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close hint")
        }
        .padding(Space.m)
    }
}
