#if os(iOS)
import ActivityKit
import AppIntents

/// A list on the Lock Screen, as the app hands it to the widget.
struct ListActivityAttributes: ActivityAttributes {
    /// How many are shown. Six fit in the height iOS gives; the rest are counted.
    static let most = 6

    struct ContentState: Codable, Hashable {
        struct Row: Codable, Hashable, Identifiable {
            let id: String
            let name: String
        }

        var name: String
        /// What's left, the first few.
        var rows: [Row]
        var left: Int
        var total: Int
    }

    let todoID: String

    /// Opens the list in Runa.
    static func link(_ todoID: String) -> URL? { URL(string: "runa://list/\(todoID)") }
}

/// A tap on one of them. iOS runs it in the app, without opening it.
struct TickListItem: LiveActivityIntent {
    static let title: LocalizedStringResource = "Tick off"
    static let isDiscoverable = false

    @Parameter(title: "List") var todoID: String
    @Parameter(title: "Thing") var itemID: String

    /// What it does, set by the app (`LockScreenList`).
    @MainActor static var tick: ((String, String) async -> Void)?

    init() {}
    init(todoID: String, itemID: String) {
        self.todoID = todoID
        self.itemID = itemID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await Self.tick?(todoID, itemID)
        return .result()
    }
}
#endif
