import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The opening: Runa's letter on the default background for about a second when the
/// app starts, then out of the way.
///
/// Only when Runa actually starts (a cold launch), never when you come back to it from
/// another app: iOS keeps Runa in memory, so most opens are returns, and a pause on
/// every one of them would be a wait in an app you open to glance at. Apple's guidance
/// is the same: the launch screen isn't a splash screen, and nothing should hold you
/// up (Human Interface Guidelines, "Launching"). So the letter is on the system launch
/// screen itself (Info.plist, UILaunchScreen), which shows while Runa loads anyway; this
/// cover takes over from it on the first frame, in the same place, and hands over to
/// the home screen, where the day then draws itself in.
///
/// On the Mac there's no opening: a window just opens.
enum Opening {
    /// When Runa started. Set first thing in `RunaApp.init`.
    nonisolated(unsafe) static var started = Date()

    /// The letter leaves no earlier than this after Runa started, so a fast launch reads
    /// as a moment rather than a flicker...
    static let least: TimeInterval = 0.6
    /// ...and no earlier than this after the first frame, so a slow launch doesn't drop
    /// it the instant it appears. Together: about a second from the tap, more only if
    /// Runa itself is slow to load.
    static let afterFirstFrame: TimeInterval = 0.2
    /// How long it takes to go.
    static let fade: TimeInterval = 0.35

    /// When the letter starts to leave. Fixed the first time anything asks (the cover
    /// and the day graphic both ask on the first frame), so they agree.
    static let leaves: Date = max(started.addingTimeInterval(least),
                                  Date().addingTimeInterval(afterFirstFrame))

    /// A window opened later (a second window on iPad) doesn't get an opening.
    static var isFresh: Bool {
        #if os(iOS)
        return Date().timeIntervalSince(started) < 3
        #else
        return false
        #endif
    }

    /// When the day graphic should start drawing itself in: as the home screen shows
    /// through, not under the cover where nobody sees it. Now, if there's no opening.
    static var drawInStart: Date {
        #if os(iOS)
        return max(Date(), leaves.addingTimeInterval(fade * 0.4))
        #else
        return Date()
        #endif
    }
}

#if os(iOS)
/// Laid over the whole window on the first frame.
struct OpeningCover: View {
    @State private var shown = Opening.isFresh
    @State private var leaving = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The system launch screen follows the phone's light or dark setting, not Runa's
    /// own appearance setting (it shows before Runa runs). The cover matches the phone,
    /// or the hand-over would flash when the two differ.
    private var system: ColorScheme {
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        return scene?.screen.traitCollection.userInterfaceStyle == .dark ? .dark : .light
    }

    var body: some View {
        if shown {
            ZStack {
                Color(.launchBackground)
                // The launch screen's own image, size and place: centred on the whole
                // screen, at its own size (180 pt).
                Image(.launchMark)
                    .scaleEffect(leaving && !reduceMotion ? 1.06 : 1)
            }
            .ignoresSafeArea()
            .environment(\.colorScheme, system)
            // One layer, so the letter (partly see-through: it's cut to sit on exactly
            // this background) fades together with the background, not over the app.
            .compositingGroup()
            .opacity(leaving ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task { await leave() }
        }
    }

    private func leave() async {
        let wait = Opening.leaves.timeIntervalSinceNow
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        // With Reduce Motion it only fades; it doesn't grow.
        withAnimation(.easeOut(duration: Opening.fade)) { leaving = true }
        try? await Task.sleep(for: .seconds(Opening.fade))
        shown = false
    }
}
#endif
