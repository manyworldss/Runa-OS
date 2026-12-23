import Foundation

/// When someone saying a list has finished it: a real silence, after some words.
///
/// Until Dec 23 only new words counted as talking. Apple's transcriber can be a few seconds
/// behind you, so it stopped people in the middle of a sentence it hadn't written down yet
/// (the owner: "it turns off really fast"). Your voice counts now as well. And the silence is
/// longer than it was: Done is on screen the whole time, so waiting costs a tap, and being cut
/// off costs saying it again.
public struct SpeechPause: Sendable {
    /// Silence that ends the list.
    public static let silence: TimeInterval = 4.5
    /// Before the first word: time to think of it.
    public static let beforeTheFirstWord: TimeInterval = 9
    /// A noisy room is never silent, so this long without a new word ends it too.
    public static let withoutWords: TimeInterval = 11

    private var lastSound: Date
    private var lastWord: Date
    private var anyWords = false
    /// How loud the room is without you: falls quickly to the quiet between words, rises slowly.
    private var room = 0.15

    public init(now: Date) {
        lastSound = now
        lastWord = now
    }

    /// Loudness, 0 to 1, about 50 times a second.
    public mutating func hear(_ level: Double, at now: Date) {
        room = level < room ? room * 0.7 + level * 0.3 : min(level, room + 0.0004)
        if level > max(room + 0.14, 0.24) { lastSound = now }
    }

    public mutating func word(at now: Date) {
        anyWords = true
        lastWord = now
        lastSound = now
    }

    public func isOver(at now: Date) -> Bool {
        let quiet = now.timeIntervalSince(lastSound), wordless = now.timeIntervalSince(lastWord)
        guard anyWords else { return wordless >= Self.beforeTheFirstWord && quiet >= Self.silence || wordless >= Self.withoutWords * 2 }
        return quiet >= Self.silence || wordless >= Self.withoutWords
    }
}
