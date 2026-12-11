import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The opening: Runa's letter on the default background for about a second, then out
/// of the way. Shown the first time Runa opens, and when you come back after a few
/// hours away; otherwise you go straight in.
///
/// Why so rarely: Runa is an app you open to glance at, often several times a day, and
/// a pause on every open is a wait (Apple: a launch screen isn't a splash screen, and
/// nothing should hold you up; Human Interface Guidelines, "Launching"). Coming back
/// to Runa from another app never shows it: iOS keeps Runa in memory, so that's not a
/// start at all. A start happens after iOS has cleared Runa out, after a restart, or
/// every time for people who swipe their apps closed; the hours rule is for them, so
/// it marks the first open of the morning or after an afternoon away, not every open.
///
/// The letter is on the system launch screen itself (Info.plist, UILaunchScreen), which
/// shows while Runa loads on every start; iOS gives no way to show it only sometimes.
/// This cover takes over from it on the first frame, in the same place: after time away
/// it stays a moment and hands over to the home screen, where the day draws itself in;
/// otherwise it fades at once, so even a quick start doesn't cut from the letter to the
/// app.
///
/// On the Mac there's no opening: a window just opens.
enum Opening {
    /// Away at least this long (since you last left Runa) and the opening plays.
    static let away: TimeInterval = 3 * 3600

    /// When Runa started, and when you last left it before that.
    nonisolated(unsafe) private(set) static var started = Date()
    nonisolated(unsafe) private(set) static var lastLeft: Date?
    private static let leftKey = "openingLastLeft"

    /// First thing in `RunaApp.init`, before anything can record a new leaving.
    static func launched() {
        started = Date()
        lastLeft = UserDefaults.standard.object(forKey: leftKey) as? Date
    }

    /// When Runa goes to the background.
    static func left() {
        UserDefaults.standard.set(Date(), forKey: leftKey)
    }

    /// The first time Runa opens, or after `away`.
    static var beenAway: Bool {
        guard let lastLeft else { return true }
        return started.timeIntervalSince(lastLeft) >= away
    }

    /// The letter leaves no earlier than this after Runa started, so a fast launch reads
    /// as a moment rather than a flicker...
    static let least: TimeInterval = 0.6
    /// ...and no earlier than this after the first frame, so a slow launch doesn't drop
    /// it the instant it appears. Together: about a second from the tap, more only if
    /// Runa itself is slow to load.
    static let afterFirstFrame: TimeInterval = 0.2

    /// When the letter starts to leave. Fixed the first time anything asks (the cover
    /// and the day graphic both ask on the first frame), so they agree. At once when
    /// you haven't been away.
    static let leaves: Date = beenAway
        ? max(started.addingTimeInterval(least), Date().addingTimeInterval(afterFirstFrame))
        : Date()

    /// How long it takes to go: slowly after time away, quickly otherwise.
    static var fade: TimeInterval { beenAway ? 0.35 : 0.2 }

    /// Only right after a start. A window opened later (a second window on iPad)
    /// doesn't get one.
    static var justStarted: Bool {
        #if os(iOS)
        return Date().timeIntervalSince(started) < 3
        #else
        return false
        #endif
    }

    /// When the day graphic should start drawing itself in: as the home screen shows
    /// through, not under the cover where nobody sees it. Now, if there's no cover.
    static var drawInStart: Date {
        #if os(iOS)
        return justStarted ? max(Date(), leaves.addingTimeInterval(fade * 0.4)) : Date()
        #else
        return Date()
        #endif
    }
}

#if os(iOS)
/// Laid over the whole window on the first frame.
struct OpeningCover: View {
    @State private var shown = Opening.justStarted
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
                    // Grows a touch as it goes, after time away; not with Reduce Motion,
                    // and not on a quick start, where it just fades.
                    .scaleEffect(leaving && Opening.beenAway && !reduceMotion ? 1.06 : 1)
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
        withAnimation(.easeOut(duration: Opening.fade)) { leaving = true }
        try? await Task.sleep(for: .seconds(Opening.fade))
        shown = false
    }
}
#endif
