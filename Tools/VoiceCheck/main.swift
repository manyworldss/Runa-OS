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

// `voicecheck kept` runs only the lists kept aside, `voicecheck seen` only the others: a minute or two each.
// `voicecheck aloud`: the Mac's voice reads every other list into a file, and Runa's speech engine
// writes down what it hears. A clean voice in silence, so it's the best case, not a real one.
// `voicecheck plain`: mostly one thing each. `voicecheck plain seen` leaves out the ones kept aside.
var words = Array(CommandLine.arguments.dropFirst())
// `voicecheck gemini`: all of them, read by Gemini. It asks for a key.
if words.first == "gemini" {
    await askGemini(plain.filter { !$0.kept } + cases, now: now, calendar: calendar, day: day)
    exit(0)
}
#if os(macOS)
// `voicecheck pause`: someone who stops to think, for 5 and then 12 seconds. Does Apple's engine wait?
if words.first == "pause" {
    print(try await aloud("I have to apply to State College. [[slnc 5000]] by September fourth. [[slnc 12000]] This is a tough task."))
    print(try await aloud("Here's a list of groceries. [[slnc 5000]] Milk. [[slnc 12000]] Eggs, bread and chicken."))
    exit(0)
}
#endif
let isPlain = words.first == "plain"
if isPlain { words.removeFirst() }
let part = words.first
var chosen = (isPlain ? plain : cases).enumerated().filter { part == nil || (part == "aloud" ? $0.offset % 2 == 0 : $0.element.kept == (part == "kept")) }.map(\.element)
#if os(macOS)
if part == "aloud" {
    for index in chosen.indices {
        let heard = try await aloud(chosen[index].text)
        if !SpokenList.same(heard, chosen[index].text) { print("said:  ", chosen[index].text, "\nheard: ", heard) }
        chosen[index].text = heard
    }
}
#endif
let ruled = chosen.map { said in
    (said, QuickAdd.split(said.text, now: now, calendar: calendar).map { piece -> (name: String, day: String) in
        let read = QuickAdd.parse(piece, now: now, calendar: calendar)
        return (read.name, day(read.due))
    })
}
report("Rules", ruled)
// Without the bigger AI, the rules say whether it was a list of things to get.
for said in chosen { if let list = SaidList.read(said.text, now: now, calendar: calendar), list.isClear { print("  a list:", said.text, "->", list.name, list.items) } }

/// What the AI answered, one line for each: its things, then how long it took. Kept in a file with
/// `VOICE_ANSWERS=<file>`, and read from it again if it's there, so the check around the AI can be
/// worked on without asking it a hundred times over.
let file = ProcessInfo.processInfo.environment["VOICE_ANSWERS"]
var kept: [String: [[String]]] = file.flatMap { FileManager.default.contents(atPath: $0) }.flatMap { try? JSONDecoder().decode([String: [[String]]].self, from: $0) } ?? [:]
var seconds: [Double] = []

#if canImport(FoundationModels)
@Generable struct SpokenThing {
    @Guide(description: "The thing to do, short, in their own words, without the day") var name: String
    @Guide(description: "Their words for which day, what time or how long, copied exactly. Empty if they didn't say") var when: String
}
@Generable struct SpokenThings {
    @Guide(description: "Usually one. More only when they clearly moved on to something else") var things: [SpokenThing]
}

for said in chosen where kept[said.text] == nil {
    let session = LanguageModelSession(instructions: SpokenList.instructions)
    let start = Date()
    do {
        let answer = try await session.respond(to: SpokenList.prompt(said.text), generating: SpokenThings.self, options: GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 400))
        kept[said.text] = answer.content.things.map { [$0.name, $0.when] }
    } catch { print("failed:", error) }
    seconds.append(Date().timeIntervalSince(start))
}
if let file { try JSONEncoder().encode(kept).write(to: URL(fileURLWithPath: file)) }
#endif

if !kept.isEmpty {
    var raw: [(Said, [(name: String, day: String)])] = [], led = raw, read = raw
    for said in chosen {
        let things = (kept[said.text] ?? []).map { SpokenList.Thing(name: $0[0], when: $0[1]) }
        raw.append((said, things.map { ($0.name, day(QuickAdd.parse("x " + $0.when, now: now, calendar: calendar).due)) }))
        let alone = SpokenList.checked(things, said: said.text, leads: true, now: now, calendar: calendar)
        led.append((said, alone.map { $0.map { ($0.name, day($0.due)) } } ?? ruled[led.count].1))
        let checked = SpokenList.checked(things, said: said.text, now: now, calendar: calendar)
        read.append((said, checked.map { $0.map { ($0.name, day($0.due)) } } ?? ruled[read.count].1))
    }
    report("AI alone", raw, brief: true)
    report("AI deciding how many, made-up things taken out", led, brief: true)
    report("What Runa shows: AI, checked, or the rules", read, seconds: seconds)
}
