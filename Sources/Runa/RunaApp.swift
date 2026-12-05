import AppKit
import SwiftUI

@main
struct RunaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = RunaModel()

    var body: some Scene {
        MenuBarExtra {
            PanelView(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu bar only: no Dock icon, no main window.
        NSApp.setActivationPolicy(.accessory)
    }
}

/// What sits in the menu bar. Idle: a quiet symbol. Running: whole minutes elapsed.
///
/// Minutes, not ticking seconds: change in peripheral vision pulls attention, and a
/// counter changing every second beside everything you work on is exactly the kind
/// of distraction Runa exists to reduce. The panel shows seconds when you look.
struct MenuBarLabel: View {
    let model: RunaModel

    var body: some View {
        if let minutes = model.runningMinutes {
            Text("● \(minutes)m").monospacedDigit()
        } else if model.needsRating != nil {
            Image(systemName: "checkmark.circle")
        } else {
            Image(systemName: "r.circle")
        }
    }
}
