import Foundation

/// The example that plays in setup: three things from a made-up week, one of each sort, so each
/// brings one of Eclipse's three colours. What it says is what Today would say about them
/// (`SetupExampleTests` asks `Opening`), so the example can't promise something Runa doesn't do.
public enum SetupExample {
    public struct Thing: Sendable, Equatable {
        public let name: String
        public let kind: ThingKind
        public let says: [Opening.Part]
        /// The time it gets, the one in the sentence.
        public let time: String

        public var text: String { says.map(\.text).joined() }
    }

    /// It's Tuesday morning. The first two come from the calendar and the last from something you said.
    public static let things: [Thing] = [
        Thing(name: "Packing", kind: .pack,
              says: [.words("You leave for Chicago on Friday. Thursday at 7 PM is free for "), .thing("packing", id: "pack"), .words(".")],
              time: "Thursday 7 PM"),
        Thing(name: "Gift for Sam", kind: .gift,
              says: [.words("Sam's birthday is on Saturday. If there's no "), .thing("gift", id: "gift"), .words(" yet, tomorrow at 6 PM is free.")],
              time: "Tomorrow 6 PM"),
        Thing(name: "“essay by tomorrow”", kind: .write,
              says: [.words("Still open for tomorrow: "), .thing("Essay", id: "essay"), .words(". 4 PM today is free.")],
              time: "Today 4 PM"),
    ]

    /// Once they all have a time.
    public static let closing = "That's everything for now."
}
