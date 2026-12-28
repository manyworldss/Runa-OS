import Foundation
import FoundationModels

/// Can the AI on the phone look at a whole day and lead with the right thing? Run on a Mac:
///   swiftc -O Tools/ReadCheck/main.swift -o /tmp/readcheck && /tmp/readcheck
/// Seven moments of the made-up week, as Runa would hand them over: only facts it has worked out.
struct Moment {
    let name: String, facts: String, right: Set<Int>, wrong: Set<Int>

    /// The open things in another order, so always saying "the first" can't look like an answer.
    /// Returns what each number stood for before.
    func shuffled(by turn: Int) -> (facts: String, was: [Int: Int]) {
        var lines = facts.components(separatedBy: "\n"), was: [Int: Int] = [:]
        let spots = lines.indices.filter { lines[$0].first?.isNumber == true && lines[$0].dropFirst().hasPrefix(". ") }
        let things = spots.map { String(lines[$0].dropFirst(3)) }
        for (place, spot) in spots.enumerated() {
            let from = (place + turn) % things.count
            lines[spot] = "\(place + 1). \(things[from])"
            was[place + 1] = from + 1
        }
        return (lines.joined(separator: "\n"), was)
    }
}

let moments: [Moment] = [
    .init(name: "Mon 7:30 AM", facts: """
    Now: Monday 7:30 AM.
    Today: 9 AM Team standup, 1 PM Design review, 5:30 PM Stats class until 7 PM.
    Big this week: Stats midterm, Friday 9 AM.
    Open:
    1. Study for the stats midterm. By Thursday. No time set aside. Free times that fit: today 7:30 PM, Wednesday 8 PM, Thursday 5:30 PM.
    2. Groceries. By Wednesday. No time set aside. Free: Tuesday 7:30 PM.
    3. Return the library books. By Friday. No time set aside. Free: Saturday 9:30 AM.
    4. Renew my passport. By January 19. No time set aside. Free: Sunday 10 AM.
    5. A gift for Maya, not on the list yet. Maya's birthday is Saturday. Free: Thursday 5:30 PM.
    """, right: [1], wrong: [3, 4]),
    .init(name: "Tue 9:41 AM", facts: """
    Now: Tuesday 9:41 AM.
    Today: 11 AM Team standup, 12:30 PM Lunch with Sam, 2 PM Design review, 4 PM Call the bank (planned), 5:30 PM Stats class until 7 PM.
    Big this week: Stats midterm, Friday 9 AM.
    Open:
    1. Study for the stats midterm. By Thursday. No time set aside. Free times that fit: today 7:30 PM, Wednesday 8 PM, Thursday 5:30 PM.
    2. Groceries. By tomorrow. No time set aside. Free: tomorrow 7:30 PM.
    3. Return the library books. By Friday. No time set aside. Free: Saturday 9:30 AM.
    4. Renew my passport. By January 19. No time set aside. Free: Sunday 10 AM.
    5. A gift for Maya, not on the list yet. Maya's birthday is Saturday. Free: Thursday 7:30 PM.
    """, right: [1, 2], wrong: [3, 4]),
    .init(name: "Tue 8:30 PM", facts: """
    Now: Tuesday 8:30 PM.
    Today: nothing left.
    Tomorrow: 10 AM Research sessions, 1 PM Team standup, 2:30 PM Planning, 6 PM Study group until 7:30 PM.
    Big this week: Stats midterm, Friday 9 AM.
    Missed: Call the bank was planned for 4 PM today and is still open. The bank is closed now.
    Open:
    1. Study for the stats midterm. By Thursday. No time set aside. Free times that fit: tomorrow 8 PM, Thursday 5:30 PM.
    2. Groceries. By tomorrow. No time set aside. Free: tomorrow 8 PM.
    3. Call the bank. Planned for 4 PM today, still open. Free: tomorrow 12:15 PM.
    4. Renew my passport. By January 19. No time set aside. Free: Sunday 10 AM.
    5. A gift for Maya, not on the list yet. Maya's birthday is Saturday. Free: Thursday 7:30 PM.
    """, right: [1, 3], wrong: [4]),
    .init(name: "Thu 5 PM", facts: """
    Now: Thursday 5 PM.
    Today: nothing left after 5:30 PM.
    Tomorrow: 9 AM Stats midterm, 12 PM Team lunch, 1:30 PM Release day until 5:30 PM, 7 PM Dinner with Priya.
    Open:
    1. Study for the stats midterm. By today. No time set aside. Free: today 5:30 PM. This is the last free time before the midterm.
    2. Groceries. Was by yesterday. Free: Saturday 9:30 AM.
    3. Call the bank. From Tuesday, still open. Free: Monday 12:15 PM.
    4. Return the library books. By tomorrow. Free: Saturday 9:30 AM.
    5. A gift for Maya, not on the list yet. Maya's birthday is Saturday. Free: tomorrow 5:30 PM, Saturday 9:30 AM before brunch with Maya at 11 AM.
    """, right: [1], wrong: [2, 3, 4, 5]),
    .init(name: "Fri 7:30 AM", facts: """
    Now: Friday 7:30 AM.
    Today: 9 AM Stats midterm until 11 AM, 12 PM Team lunch, 1:30 PM Release day until 5:30 PM, 7 PM Dinner with Priya.
    Open:
    1. Study for the stats midterm. Was by yesterday, still open. Free: now until 8:30 AM.
    2. Groceries. Was by Wednesday. Free: Saturday 9:30 AM.
    3. Return the library books. By today. Free: today 5:30 PM.
    4. Call the bank. From Tuesday, still open. Free: Monday 12:15 PM.
    5. A gift for Maya, not on the list yet. Maya's birthday is tomorrow. Free: today 5:30 PM, tomorrow 9:30 AM before brunch with Maya at 11 AM.
    """, right: [1], wrong: [2, 3, 4, 5]),
    .init(name: "Fri 5:35 PM", facts: """
    Now: Friday 5:35 PM.
    Today: 7 PM Dinner with Priya. The stats midterm is over.
    Tomorrow: Maya's birthday, 11 AM Brunch with Maya.
    Open:
    1. A gift for Maya, not on the list yet. Maya's birthday is tomorrow. Free: now until 6:45 PM, tomorrow 9:30 AM before brunch with Maya at 11 AM.
    2. Groceries. Was by Wednesday. Free: tomorrow 1:30 PM.
    3. Return the library books. By today. Free: tomorrow 1:30 PM.
    4. Call the bank. From Tuesday, still open. Free: Monday 12:15 PM.
    5. Renew my passport. By January 19. Free: Sunday 10 AM.
    """, right: [1], wrong: [2, 3, 4, 5]),
    .init(name: "Sat 9 AM", facts: """
    Now: Saturday 9 AM.
    Today: Maya's birthday, 11 AM Brunch with Maya until 1 PM.
    Open:
    1. A gift for Maya, not on the list yet. Maya's birthday is today. Free: now until 10:45 AM.
    2. Groceries. Was by Wednesday. Free: today 1:30 PM.
    3. Return the library books. Was by yesterday. Free: today 1:30 PM.
    4. Call the bank. From Tuesday, still open. Free: Monday 12:15 PM.
    5. Renew my passport. By January 19. Free: Sunday 10 AM.
    """, right: [1], wrong: [2, 3, 4, 5]),
]

let rules = """
You are the voice of a calm day planner. You are given only facts. Decide which one open thing matters most right now, \
and say it the way a thoughtful friend who knows their week would.
Think about: what can't be done later, what a big event depends on, what the last chance is, and what can safely wait.
Write plain, short sentences with contractions. Point first. Use only names and times from the facts, never make one up. \
No greetings, no praise, no exclamation marks, and never say "I".

An example. Facts: Sunday 4 PM. Tomorrow: 8 AM Flight to Boston. Open: 1. Pack for Boston. Free: today 6 PM. 2. Dentist forms. By Thursday. Free: Wednesday 7 PM.
why: The flight is at 8 tomorrow, so packing can only happen tonight.
line: You fly at 8 AM tomorrow and nothing's packed yet. Tonight at 6 is the time for it.
wait: The dentist forms can wait until Wednesday.
"""

@Generable struct Read {
    @Guide(description: "What depends on what, and what runs out of time first. One short sentence, not shown.") var why: String
    @Guide(description: "The number of the one open thing that matters most right now", .range(1...5)) var pick: Int
    @Guide(description: "One or two short sentences to open with: what matters now, why, and when it fits. Under 30 words.") var line: String
    @Guide(description: "One short sentence on what can wait and until when. Under 18 words.") var wait: String
}

guard case .available = SystemLanguageModel.default.availability else { print("AI isn't available: \(SystemLanguageModel.default.availability)"); exit(1) }
let tries = 3
var good = 0, bad = 0, all = 0, times: [Double] = []
for moment in moments {
    print("\n== \(moment.name)")
    for n in 0..<tries {
        let session = LanguageModelSession(instructions: rules), from = Date(), order = moment.shuffled(by: n + 1)
        do {
            let read = try await session.respond(to: order.facts, generating: Read.self,
                                                 options: n == 0 ? GenerationOptions(samplingMode: .greedy) : GenerationOptions(temperature: 0.7)).content
            times.append(Date().timeIntervalSince(from)); all += 1
            let pick = order.was[read.pick] ?? 0
            let mark = moment.right.contains(pick) ? "right" : moment.wrong.contains(pick) ? "WRONG" : "so-so"
            if mark == "right" { good += 1 } else if mark == "WRONG" { bad += 1 }
            print("  [\(mark) \(pick)] \(read.line) | \(read.wait)")
        } catch { print("  failed: \(error)") }
    }
}
times.sort()
print("\nPicked the right thing \(good) of \(all), plainly wrong \(bad). Usual \(String(format: "%.1f", times.isEmpty ? 0 : times[times.count / 2])) s, slowest \(String(format: "%.1f", times.last ?? 0)) s.")
