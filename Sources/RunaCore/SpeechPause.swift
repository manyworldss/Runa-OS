import Foundation

/// When nobody's talking to it any more.
///
/// It isn't for guessing when you've finished: you say that, with Done. Runa guessed until
/// Dec 27, from a pause of 2 seconds and then of 4.5, and the owner was cut off each time ("it
/// turns off really fast", Dec 23; "it'll just cut off while I'm talking", Dec 27). A pause to
/// think and a pause because you're finished sound the same. Waiting costs a tap. Being cut off
/// costs saying it all again.
///
/// Your voice counts as well as your words: Apple's transcriber can be a few seconds behind you.
public struct SpeechPause: Sendable {
    /// Long enough to say it's still listening.
    public static let pause: TimeInterval = 3
    /// Nobody's there: the phone's been put down, or you've walked off.
    public static let silence: TimeInterval = 20
    /// A noisy room is never silent, so this long without a new word ends it too.
    public static let withoutWords: TimeInterval = 45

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

    /// You've stopped for a moment.
    public func isQuiet(at now: Date) -> Bool { anyWords && now.timeIntervalSince(lastSound) >= Self.pause }

    public func isOver(at now: Date) -> Bool {
        now.timeIntervalSince(lastSound) >= Self.silence || now.timeIntervalSince(lastWord) >= Self.withoutWords
    }
}
