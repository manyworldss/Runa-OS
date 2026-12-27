import Foundation

/// A sentence that's about to say something else, word by word: which words stay, and which are
/// new. The ones that stay keep their id, so on screen they slide to their new place and only
/// what's different comes and goes (the owner, Dec 27: "that beautiful motion").
///
/// It's more than looks. Shown one picture and then a changed one, with a blink between them,
/// people took a long time to find even a large change (Rensink, O'Regan & Clark, 1997); it's
/// the movement that shows you where to look. When "Thursday at 5:30 PM is free" becomes "Friday at 2 PM
/// is free", the only things that move are the day and the time.
public struct WordFlow: Equatable, Sendable {
    public struct Word: Identifiable, Equatable, Sendable {
        public let id: Int
        public let text: String
        /// Which of the new words this is, counting from 0, so they can arrive in turn.
        public let turn: Int
    }

    public private(set) var words: [Word]
    /// Never used twice: a word on its way out still has its own.
    private var next: Int

    public init(_ text: String) {
        words = Self.split(text).enumerated().map { Word(id: $0.offset, text: $0.element, turn: 0) }
        next = words.count
    }

    public var text: String { words.map(\.text).joined(separator: " ") }

    /// The longest run of words both have, in order, stays. Order matters: a word that would
    /// have to cross another to get to its place is new instead.
    public mutating func change(to text: String) {
        let new = Self.split(text), old = words
        guard new != old.map(\.text) else { return }
        // shared[i][j]: how many words old[i...] and new[j...] have in common, in order.
        var shared = Array(repeating: Array(repeating: 0, count: new.count + 1), count: old.count + 1)
        for i in old.indices.reversed() {
            for j in new.indices.reversed() {
                shared[i][j] = old[i].text == new[j] ? shared[i + 1][j + 1] + 1 : max(shared[i + 1][j], shared[i][j + 1])
            }
        }
        var i = 0, turn = 0
        var result: [Word] = []
        for (j, word) in new.enumerated() {
            // Old words that aren't worth waiting for are gone.
            while i < old.count, old[i].text != word, shared[i + 1][j] >= shared[i][j + 1] { i += 1 }
            if i < old.count, old[i].text == word {
                result.append(Word(id: old[i].id, text: word, turn: 0))
                i += 1
            } else {
                result.append(Word(id: next, text: word, turn: turn))
                next += 1
                turn += 1
            }
        }
        words = result
    }

    private static func split(_ text: String) -> [String] {
        text.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
    }
}
