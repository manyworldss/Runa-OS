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

/// What sits in the menu bar. Idle: a quiet symbol. Running: the elapsed time,
/// so the current task is visible at a glance without opening anything.
struct MenuBarLabel: View {
    let model: RunaModel

    var body: some View {
        if let task = model.running {
            Text("● ") + Text(task.start, style: .timer).monospacedDigit()
        } else if model.needsRating != nil {
            Image(systemName: "checkmark.circle")
        } else {
            Image(systemName: "r.circle")
        }
    }
}
