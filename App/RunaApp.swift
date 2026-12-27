import CoreData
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
        #if DEBUG && os(iOS) && targetEnvironment(simulator)
        SpeedCheck.began = SpeedCheck.sinceLaunch()
        #endif
        Self.mark("start")
        Typography.register()
        let (container, syncNote) = Self.makeContainer()
        Self.mark("database")
        let model = RunaModel(container: container, syncNote: syncNote)
        Self.mark("model")
        _model = State(initialValue: model)
        NotificationActions.shared.start(model: model)
        #if os(iOS)
        LockScreenList.pickUp(model)
        #endif
        RunaTips.start()
        Self.mark("ready")
    }

    /// Times the steps of opening, in the simulator (`SpeedCheck.mark`). Nothing in a real build.
    static func mark(_ step: String) {
        #if DEBUG && os(iOS) && targetEnvironment(simulator)
        SpeedCheck.mark(step)
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        // A normal window too, for now: macOS can hide or block menu bar icons,
        // and then the app would be unreachable.
        Window("Runa", id: "panel") {
            PanelView(model: model)
                .preferredColorScheme(model.settings.colorScheme)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            PanelView(model: model)
                .preferredColorScheme(model.settings.colorScheme)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            PhoneView(model: model)
                .preferredColorScheme(model.settings.colorScheme)
                // A tap on your list on the Lock Screen opens it.
                .onOpenURL { url in
                    guard url.host() == "list", let todo = model.todos.first(where: { $0.id.uuidString == url.lastPathComponent }) else { return }
                    model.openTodo = OpenTodo(todo: todo)
                }
                #if DEBUG && targetEnvironment(simulator)
                .task {
                    Self.mark("on screen")
                    await model.seedIfAsked()
                }
                #endif
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await model.refreshNow()
            BackgroundRefresh.schedule()
        }
        #endif
    }

    /// Tries iCloud sync first (it's on automatically when the app has the iCloud
    /// capability). If that fails, Runa still works on this device alone and says so.
    /// Everything stored and synced by iCloud. Adding a type here also needs a
    /// CloudKit schema deploy before TestFlight (see initializeCloudKitSchemaIfAsked).
    static let syncedModels: [any PersistentModel.Type] =
        [TaskEntry.self, CardResponse.self, DayRating.self, EventRating.self, TodoEntry.self]

    private static func makeContainer() -> (ModelContainer, String?) {
        #if DEBUG
        initializeCloudKitSchemaIfAsked()
        #endif
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn,
           let container = try? ModelContainer(for: Schema(Self.syncedModels),
                                               configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)) {
            return (container, nil)
        }
        #endif
        do {
            return (try ModelContainer(for: Schema(Self.syncedModels)), nil)
        } catch {
            let localOnly = ModelConfiguration(cloudKitDatabase: .none)
            if let container = try? ModelContainer(for: Schema(Self.syncedModels), configurations: localOnly) {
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

    /// Closing Runa's window quits Runa, as a one-window Mac app does (Calculator,
    /// System Settings). Before, the window closed but Runa stayed in the Dock and the
    /// menu bar, which read as an app that wouldn't close (owner, Dec 18).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
#endif

#if DEBUG
extension RunaApp {
    /// Developer tool: creates every synced type in iCloud's Development schema, so it
    /// can be deployed to Production (CloudKit Console → Deploy Schema Changes) before
    /// TestFlight. Runs when launched with `-initializeCloudKitSchema YES`, then quits. Needed
    /// after adding or changing a @Model.
    ///
    /// It works on an empty store of its own. Until Dec 27 it opened the real one, and went on to
    /// start the app: your to-dos would have been matched with the wrong iCloud database.
    /// Apple's pattern: "Syncing model data across a person's devices" (SwiftData docs).
    static func initializeCloudKitSchemaIfAsked() {
        let key = "initializeCloudKitSchema"
        guard UserDefaults.standard.bool(forKey: key) else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("schema-\(UUID().uuidString)", isDirectory: true)
        var worked = false
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try autoreleasepool {
                let description = NSPersistentStoreDescription(url: folder.appendingPathComponent("Runa.store"))
                description.cloudKitContainerOptions =
                    NSPersistentCloudKitContainerOptions(containerIdentifier: "iCloud.com.runaOS.Runa")
                description.shouldAddStoreAsynchronously = false
                guard let model = NSManagedObjectModel.makeManagedObjectModel(
                    for: Self.syncedModels) else { throw CocoaError(.persistentStoreOpen) }
                let container = NSPersistentCloudKitContainer(name: "Runa", managedObjectModel: model)
                container.persistentStoreDescriptions = [description]
                var loadError: Error?
                container.loadPersistentStores { _, error in loadError = error }
                if let loadError { throw loadError }
                try container.initializeCloudKitSchema()
                for store in container.persistentStoreCoordinator.persistentStores {
                    try container.persistentStoreCoordinator.remove(store)
                }
            }
            worked = true
            NSLog("Runa: CloudKit schema initialized")
        } catch {
            NSLog("Runa: CloudKit schema initialization failed: %@", String(describing: error))
        }
        try? FileManager.default.removeItem(at: folder)
        exit(worked ? 0 : 1)
    }
}
#endif
