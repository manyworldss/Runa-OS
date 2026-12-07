import SwiftData
import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct RunaApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif
    @State private var model: RunaModel

    init() {
        Typography.register()
        let (container, syncNote) = Self.makeContainer()
        let model = RunaModel(container: container, syncNote: syncNote)
        _model = State(initialValue: model)
        #if os(iOS)
        // The Lock Screen's Stop button runs here, in the app.
        StopTaskIntent.stop = {
            model.refresh()
            model.stop()
        }
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        // A normal window too, for now: macOS can hide or block menu bar icons,
        // and then the app would be unreachable.
        Window("Runa", id: "panel") {
            PanelView(model: model)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            PanelView(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            PhoneView(model: model)
        }
        #endif
    }

    /// Tries iCloud sync first (it's on automatically when the app has the iCloud
    /// capability). If that fails, Runa still works on this device alone and says so.
    private static func makeContainer() -> (ModelContainer, String?) {
        do {
            return (try ModelContainer(for: TaskEntry.self, CardResponse.self, DayRating.self, EventRating.self), nil)
        } catch {
            let localOnly = ModelConfiguration(cloudKitDatabase: .none)
            if let container = try? ModelContainer(for: TaskEntry.self, CardResponse.self, DayRating.self, EventRating.self, configurations: localOnly) {
                return (container, "iCloud sync is off on this device: \(error.localizedDescription)")
            }
            fatalError("Runa couldn't open its data store: \(error)")
        }
    }
}

#if os(macOS)
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Shows in the Dock for now, so the window can always be brought back.
        // Switch to .accessory for menu-bar-only once the menu bar icon is reliable.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }
}
#endif
