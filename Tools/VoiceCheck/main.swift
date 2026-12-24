// How well Runa turns talking into to-dos: the rules, then Apple's on-device AI reading the whole
// thing. Run on a Mac with Apple Intelligence on (Design/Instructions.md, "Voice"):
//
//   swiftc -O Sources/RunaCore/*.swift Tools/VoiceCheck/*.swift -o /tmp/voicecheck && /tmp/voicecheck
import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "America/New_York")!
let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 10))!
let short = DateFormatter()
short.calendar = calendar; short.timeZone = calendar.timeZone; short.locale = Locale(identifier: "en_US"); short.dateFormat = "EEE d"
func day(_ date: Date?) -> String { date.map(short.string) ?? "" }

let ruled = cases.map { said in
    (said, QuickAdd.split(said.text, now: now, calendar: calendar).map { piece -> (name: String, day: String) in
        let read = QuickAdd.parse(piece, now: now, calendar: calendar)
        return (read.name, day(read.due))
    })
}
report("Rules", ruled)

#if canImport(FoundationModels)
@Generable struct SpokenThing {
    @Guide(description: "The thing to do, in their own words, without the day and without how they got there") var name: String
    @Guide(description: "The words that say which day or what time, copied exactly. Empty if they didn't say") var when: String
}
@Generable struct SpokenThings {
    @Guide(description: "One for each thing they want to get done, in the order they said them") var things: [SpokenThing]
}

let instructions = """
    Someone talked out loud to their phone, and this is what it wrote down. List the things they want to get done.
    One entry for each thing. "Do laundry and clean the kitchen" is two. A shopping list for one trip is one: "Buy eggs and milk".
    name: what to do, short, in their own words, starting with the verb if they said one. Leave out how they got there, like okay, um, so, oh, I need to, I have to, I gotta, I should, probably, maybe, remind me to.
    when: the words that say which day or what time, copied exactly, like "by Friday" or "tomorrow". If one day covers several things, give it to each of them. Empty if they didn't say.
    If they change their mind, keep only what they ended up with.
    Leave out thinking out loud and anything that isn't something to do. If there's nothing to do, give an empty list.
    Never add anything they didn't say.
    """
var read: [(Said, [(name: String, day: String)])] = [], seconds: [Double] = []
for said in cases {
    let session = LanguageModelSession(instructions: instructions)
    let start = Date()
    var got: [(name: String, day: String)] = []
    do {
        let answer = try await session.respond(to: said.text, generating: SpokenThings.self, options: GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 400))
        got = answer.content.things.map { ($0.name, day($0.when.isEmpty ? nil : QuickAdd.parse("x " + $0.when, now: now, calendar: calendar).due)) }
    } catch { print("failed:", error) }
    seconds.append(Date().timeIntervalSince(start))
    read.append((said, got))
}
report("Apple's on-device AI", read, seconds: seconds)
#endif
