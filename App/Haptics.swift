#if os(iOS)
import UIKit
#endif

/// Small, felt confirmations on iPhone. Only for things you just did, never to get
/// your attention: a buzz that arrives unprompted is a notification by another name.
/// The phone's own setting (Sounds & Haptics → System Haptics) switches them all off.
/// On the Mac this does nothing: trackpad haptics only work during drags.
enum Haptic {
    /// Picking an option: a chip, a difficulty level.
    case choice
    /// Starting or finishing something: a task, the timer.
    case firm
    /// Something saved that matters: a rating, a protected focus block.
    case success
    /// Dismissing: Not now, Discard.
    case soft

    @MainActor
    func play() {
        #if os(iOS)
        switch self {
        case .choice: Self.selection.selectionChanged()
        case .firm: Self.impact.impactOccurred()
        case .success: Self.notice.notificationOccurred(.success)
        case .soft: Self.gentle.impactOccurred(intensity: 0.6)
        }
        #endif
    }

    /// Wakes the phone's vibration motor as a finger lands, so the tap is felt with the
    /// touch and not a moment after. Until Dec 22 each one was made from scratch on
    /// release, which Apple says can add a delay. The motor goes back to sleep by itself.
    @MainActor
    static func ready() {
        #if os(iOS)
        selection.prepare()
        impact.prepare()
        #endif
    }

    #if os(iOS)
    @MainActor private static let selection = UISelectionFeedbackGenerator()
    @MainActor private static let impact = UIImpactFeedbackGenerator(style: .medium)
    @MainActor private static let gentle = UIImpactFeedbackGenerator(style: .soft)
    @MainActor private static let notice = UINotificationFeedbackGenerator()
    #endif
}
