#if os(iOS)
import AppIntents
import Foundation
import Observation

/// Talking to Runa from outside the app (Dec 17: "it should be more accessible, more
/// like an operating system"). An iPhone app can't listen in the background or have
/// its own wake word; only Siri can. What it can do is be one press away from
/// anywhere: this App Shortcut shows up in Siri ("Add to Runa"), Spotlight and the
/// Shortcuts app, and can be put on the Action button (Settings → Action Button →
/// Shortcut → Runa). Each opens Runa already listening, with no keyboard.
///
/// What you say is still heard by Runa's own on-device recognizer (`Dictation`), not
/// by Siri: Siri only opens the app.
struct SayToRunaIntent: AppIntent {
    static var title: LocalizedStringResource = "Talk to Runa"
    static var description = IntentDescription("Opens Runa listening, so you can say a to-do, a list or an appointment.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        VoiceLaunch.shared.requested = Date()
        return .result()
    }
}

struct RunaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SayToRunaIntent(),
            phrases: [
                "Add to \(.applicationName)",
                "Talk to \(.applicationName)",
                "New to-do in \(.applicationName)",
            ],
            shortTitle: "Talk to Runa",
            systemImageName: "mic"
        )
        AppShortcut(
            intent: ForgettingIntent(),
            phrases: [
                "What am I forgetting in \(.applicationName)",
                "Ask \(.applicationName) what I'm forgetting",
                "\(.applicationName), what am I forgetting",
            ],
            shortTitle: "What am I forgetting?",
            systemImageName: "moon.stars"
        )
        AppShortcut(
            intent: WhatsNextIntent(),
            phrases: [
                "What's next in \(.applicationName)",
                "Ask \(.applicationName) what's next",
                "\(.applicationName), what's next",
            ],
            shortTitle: "What's next?",
            systemImageName: "calendar"
        )
        AppShortcut(
            intent: FindTimeIntent(),
            phrases: [
                "Find a time in \(.applicationName)",
                "Ask \(.applicationName) to find a time",
            ],
            shortTitle: "Find a time",
            systemImageName: "clock"
        )
    }
}

/// A request to open listening, from the intent to the screen. The phone screen
/// watches it; on a cold start the request can arrive before the screen exists, so the
/// screen also checks on appear. `take()` hands it over once.
@MainActor
@Observable
final class VoiceLaunch {
    static let shared = VoiceLaunch()
    var requested: Date?

    /// True once per request, if it's recent (a request from long ago, say before the
    /// phone was locked, shouldn't start the mic later).
    func take() -> Bool {
        guard let requested, Date().timeIntervalSince(requested) < 30 else {
            self.requested = nil
            return false
        }
        self.requested = nil
        return true
    }
}
#endif
