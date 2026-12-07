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
        case .choice: UISelectionFeedbackGenerator().selectionChanged()
        case .firm: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .soft: UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6)
        }
        #endif
    }
}
