#if os(iOS)
import ActivityKit
import Foundation

/// Keeps the Lock Screen timer in step with the running task: one appears when a task
/// starts (on either device, once the phone has the change), and goes when it stops.
enum LiveTimer {
    @MainActor
    static func sync(_ running: TaskRecord?) {
        let current = Activity<RunningTaskAttributes>.activities
        guard let task = running else {
            if !current.isEmpty { Task { await RunningTaskAttributes.endAll() } }
            return
        }
        if current.contains(where: { $0.attributes.taskID == task.id.uuidString }) { return }
        Task { @MainActor in
            await RunningTaskAttributes.endAll()
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            let attributes = RunningTaskAttributes(taskID: task.id.uuidString, name: task.name)
            let state = RunningTaskAttributes.ContentState(start: task.start, estimateMinutes: task.estimateMinutes)
            _ = try? Activity.request(attributes: attributes, content: .init(state: state, staleDate: nil))
        }
    }
}
#endif
