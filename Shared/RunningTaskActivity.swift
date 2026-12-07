#if os(iOS)
import ActivityKit
import AppIntents
import Foundation

/// The running task, as shown on the Lock Screen and in the Dynamic Island.
/// This file is in both the app and the widget extension.
struct RunningTaskAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var estimateMinutes: Int
    }

    var taskID: String
    var name: String

    static func endAll() async {
        for activity in Activity<RunningTaskAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

/// The Stop button on the Lock Screen. iOS runs it inside the app (launching it in
/// the background if needed), so it stops the task in the same database. You rate
/// how hard it was the next time you open Runa.
struct StopTaskIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop task"
    static let description = IntentDescription("Stops the task Runa is timing.")

    /// Set by the app at launch. In the widget extension it stays empty: there the
    /// intent is only used to draw the button.
    @MainActor static var stop: (@MainActor () -> Void)?

    init() {}

    func perform() async throws -> some IntentResult {
        await MainActor.run { StopTaskIntent.stop?() }
        await RunningTaskAttributes.endAll()
        return .result()
    }
}
#endif
