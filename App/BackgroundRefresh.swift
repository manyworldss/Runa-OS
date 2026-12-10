#if os(iOS)
import BackgroundTasks
import Foundation

/// Lets iOS wake Runa now and then while it's closed, so the evening summary and the
/// morning note are rewritten from the calendar as it is now, not as it was the last
/// time Runa was open. iOS decides when (it learns when the app is usually used), so
/// this keeps notifications close to current, not guaranteed to the minute.
///
/// Needs "Background fetch" in Background Modes and the identifier listed under
/// BGTaskSchedulerPermittedIdentifiers in Runa/Info.plist.
enum BackgroundRefresh {
    static let identifier = "com.runaOS.Runa.refresh"

    /// Asks for the next wake-up, no sooner than an hour from now. Asking again
    /// replaces the earlier request, so it's safe to call often.
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
