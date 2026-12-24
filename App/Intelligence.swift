import Foundation
import Observation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// What the on-device model made of one kind of event title.
struct TitleReading: Codable, Equatable {
    var personal: Bool
    var deadline: Bool
    /// The title as it was read, to show in the model's record (Week screen). Optional so
    /// readings saved by earlier versions still load.
    var title: String? = nil
    /// True once you've said the reading was wrong. Never read again.
    var corrected: Bool? = nil
    /// What you said yourself (Mark private, Not a deadline…), nil if you haven't.
    /// It overrides the word lists and the model, and isn't shown as the model's (no ✦).
    var userPrivate: Bool? = nil
    var userDeadline: Bool? = nil
    /// Whether the model read it as taking medicine (build 16 on; nil for titles read
    /// before). Medicine is private and takes no time (`CalendarItem.isMedicine`).
    var medicine: Bool? = nil
}

/// Runa's on-device intelligence: Apple's Foundation Models, on iPhones and Macs with
/// Apple Intelligence (iOS 26 / macOS 26). Nothing leaves the device, nothing is
/// trained, and there's no chat: the model gets four narrow jobs, and the rules stay
/// in charge of every number.
///
/// 1. **Reading event titles.** "Session w/ Maya" or "PSET 4": personal appointment?
///    deadline? It can only add to what the word lists catch (when in doubt, private).
///    Each title is read once and remembered on this device.
/// 2. **Reading a quick-add line.** "econ essay, couple hours, end of week" → fields,
///    which you confirm. It fills only what the rules missed.
/// 3. **Sorting a list you said.** "I gotta call the bank and, um, laundry" → two to-dos.
///    Anything you didn't say is taken out (`SpokenList`), and you check it before it's added.
/// 4. **Wording the day.** One sentence about the day, written only from the facts the
///    rules worked out, and thrown away unless every time, duration and name in it is
///    in those facts (`BriefCheck`).
///
/// Without Apple Intelligence (older phones, turned off, model still downloading) every
/// job falls back to the rules, and Runa works the same, just plainer.
@MainActor
@Observable
final class Intelligence {
    /// On when the model is ready and you haven't switched it off in Setup.
    private(set) var isAvailable = false
    /// Why it's off, in plain words, for Setup.
    private(set) var note = ""
    /// Sentences written for days, keyed by their facts.
    private(set) var sentences: [String: String] = [:]

    @ObservationIgnored private var inFlight: Set<String> = []
    @ObservationIgnored private var sentenceOrder: [String] = []
    @ObservationIgnored private var failedTitles: Set<String> = []
    @ObservationIgnored private var parseCache: [String: QuickAdd] = [:]
    @ObservationIgnored private var parseOrder: [String] = []
    @ObservationIgnored private var readingTitles = false
    /// A `LanguageModelSession` made ready by `prepareToSort` (`Any` for phones before iOS 26).
    @ObservationIgnored private var sorter: Any?
    /// Nothing else is asked until then: the phone answers one question at a time, and while
    /// you're talking, yours comes first.
    @ObservationIgnored private var talkingUntil = Date.distantPast
    @ObservationIgnored private var early: (said: String, answer: Task<[SpokenList.Thing]?, Never>)?
    @ObservationIgnored private var reading: Task<Void, Never>?
    /// Titles still to read once you've finished talking.
    @ObservationIgnored private var waitingToRead: CalendarService?
    @ObservationIgnored private let defaults = UserDefaults.standard
    private static let readingsKey = "titleReadings"

    init() { refreshAvailability(enabled: true) }

    func refreshAvailability(enabled: Bool) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            RunaApp.mark("asking for the AI")
            let availability = SystemLanguageModel.default.availability
            RunaApp.mark("AI answered")
            switch availability {
            case .available:
                isAvailable = enabled
                note = enabled ? "On, using Apple's on-device model. Nothing leaves this device." : "Off. Runa uses its plain rules."
            case .unavailable(.deviceNotEligible):
                isAvailable = false
                note = "This device doesn't have Apple Intelligence, so Runa uses its plain rules."
            case .unavailable(.appleIntelligenceNotEnabled):
                isAvailable = false
                note = "Turn on Apple Intelligence in Settings to use it. Until then Runa uses its plain rules."
            case .unavailable(.modelNotReady):
                isAvailable = false
                note = "Apple's on-device model is still downloading. Runa uses its plain rules until it's ready."
            default:
                isAvailable = false
                note = "Not available right now. Runa uses its plain rules."
            }
            return
        }
        #endif
        isAvailable = false
        note = "Needs iOS 26 or macOS 26 with Apple Intelligence. Runa uses its plain rules."
    }

    // MARK: 1. Event titles

    func savedReadings() -> [String: TitleReading] {
        guard let data = defaults.data(forKey: Self.readingsKey) else { return [:] }
        return (try? JSONDecoder().decode([String: TitleReading].self, from: data)) ?? [:]
    }

    /// Reads up to 15 titles the calendar hasn't had read yet, then saves the results
    /// and hands them to the calendar service (which re-reads the calendar).
    func readNewTitles(in service: CalendarService) {
        guard isAvailable, !readingTitles else { return }
        // While you're talking, this waits its turn and comes back after.
        guard Date() > talkingUntil else { waitingToRead = service; return }
        let titles = Array(service.unreadTitles.filter { !failedTitles.contains($0) }.prefix(15))
        guard !titles.isEmpty else { return }
        readingTitles = true
        reading = Task { @MainActor in
            defer { readingTitles = false }
            guard let judged = await judge(titles) else {
                // Stopped because you started talking: read them after.
                guard !Task.isCancelled else { waitingToRead = service; return }
                // Retry after a fresh launch instead of permanently dropping titles on a busy/thermal error.
                failedTitles.formUnion(titles)
                return
            }
            service.markRead(titles)
            var readings = service.readings
            for (title, reading) in judged {
                let key = CalendarItem(title: title, start: .now, end: .now).kindKey
                var reading = reading
                reading.title = title
                readings[key] = reading
            }
            save(readings, to: service)
        }
    }

    /// You said the model got this title wrong. Correcting has to be one tap, or
    /// people stop trusting all of it (Dietvorst, Simmons & Massey, 2015).
    func correct(_ item: CalendarItem, notPrivate: Bool = false, notDeadline: Bool = false, in service: CalendarService) {
        if notPrivate { setPrivate(item, false, in: service) }
        if notDeadline { setDeadline(item, false, in: service) }
    }

    /// You marked an event yourself, from its menu. Works on every phone, with or
    /// without Apple Intelligence, and beats both the word lists and the model.
    func setPrivate(_ item: CalendarItem, _ value: Bool, in service: CalendarService) {
        update(item, in: service) { $0.userPrivate = value }
    }

    func setDeadline(_ item: CalendarItem, _ value: Bool, in service: CalendarService) {
        update(item, in: service) { $0.userDeadline = value }
    }

    private func update(_ item: CalendarItem, in service: CalendarService, _ change: (inout TitleReading) -> Void) {
        var readings = service.readings
        var reading = readings[item.kindKey] ?? TitleReading(personal: false, deadline: false)
        change(&reading)
        reading.title = item.title
        reading.corrected = true
        readings[item.kindKey] = reading
        save(readings, to: service)
    }

    /// Whether the model (not you, not the word lists) made this event private or a deadline: for ✦.
    func modelMadePrivate(_ item: CalendarItem, in service: CalendarService) -> Bool {
        guard let reading = service.readings[item.kindKey] else { return false }
        return reading.personal && reading.userPrivate == nil && !CalendarItem.isEveryday(item.title)
            && !CalendarItem(title: item.title, start: item.start, end: item.end).isPrivate
    }

    func modelMadeDeadline(_ item: CalendarItem, in service: CalendarService) -> Bool {
        guard let reading = service.readings[item.kindKey] else { return false }
        return reading.deadline && reading.userDeadline == nil && !CalendarItem.isMeeting(item.title)
            && !CalendarItem(title: item.title, start: item.start, end: item.end).looksLikeDeadline
    }

    /// Titles the model flagged (minus anything you corrected), for its record in Insights.
    func flagged(in service: CalendarService) -> [(key: String, reading: TitleReading)] {
        service.readings
            .filter { ($0.value.personal && $0.value.userPrivate == nil) || ($0.value.deadline && $0.value.userDeadline == nil) }
            .map { (key: $0.key, reading: $0.value) }
            .sorted { $0.key < $1.key }
    }

    private func save(_ readings: [String: TitleReading], to service: CalendarService) {
        if let data = try? JSONEncoder().encode(readings) { defaults.set(data, forKey: Self.readingsKey) }
        service.readings = readings
    }

    private func judge(_ titles: [String]) async -> [String: TitleReading]? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let session = LanguageModelSession(instructions: """
                You classify calendar event titles for a personal planning app. For each title, \
                decide three things. personal: is it a health, medical, dental, therapy, counseling \
                or similarly private personal appointment, or about medicine? deadline: is something \
                due, submitted, examined, tested or presented at it? medicine: is it a reminder to \
                take medicine, such as pills, insulin, an inhaler or a drug by name (not an \
                appointment, a class or a shift)? Judge from the title alone. If unsure about \
                personal, answer true.
                """)
            let list = titles.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
            do {
                let response = try await session.respond(
                    to: "Titles:\n\(list)",
                    generating: TitleJudgements.self,
                    options: GenerationOptions(samplingMode: .greedy)
                )
                // Require an exact count match so positional misalignment never labels the wrong event.
                guard response.content.items.count == titles.count else { return nil }
                var result: [String: TitleReading] = [:]
                for (index, title) in titles.enumerated() {
                    let item = response.content.items[index]
                    result[title] = TitleReading(personal: item.personal || item.medicine, deadline: item.deadline,
                                                 medicine: item.medicine)
                }
                return result
            } catch {
                return nil
            }
        }
        #endif
        return nil
    }

    // MARK: 2. Quick add

    /// The rules' reading of the line, with gaps filled by the model where it can.
    func parse(_ line: String, now: Date) async -> QuickAdd {
        let calendar = Calendar.current
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        var result = QuickAdd.parse(trimmed, now: now, calendar: calendar)
        // Skip the model for tiny 1-2 word lines ("Buy milk", "Call mom") where rules already got the whole thing.
        let wordCount = trimmed.split(whereSeparator: \.isWhitespace).count
        guard isAvailable, wordCount >= 3,
              result.due == nil || result.name.split(separator: " ").count > 5 else { return result }
        let cacheKey = "\(calendar.startOfDay(for: now).timeIntervalSince1970)|\(trimmed.lowercased())"
        if let cached = parseCache[cacheKey] { return cached }
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let session = LanguageModelSession(instructions: """
                You read one line someone typed to add a to-do. Extract what's there; never invent. \
                name: the task itself, short, in their words, without the day. due: today, tomorrow, a weekday name, or none if they \
                didn't say a day.
                """)
            if let response = try? await session.respond(to: trimmed, generating: ParsedLine.self,
                                                         options: GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 96)) {
                let parsed = response.content
                let lineWords = Set(trimmed.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
                let nameWords = parsed.name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
                // Only take the model's name if every word of it was in the line.
                if !nameWords.isEmpty, nameWords.allSatisfy(lineWords.contains), nameWords.count < result.name.split(separator: " ").count {
                    result.name = parsed.name
                }
                if result.due == nil, parsed.due != "none" {
                    result.due = QuickAdd.date(parsed.due, today: calendar.startOfDay(for: now), calendar: calendar)
                }
                if parseCache[cacheKey] == nil {
                    parseOrder.append(cacheKey)
                    while parseOrder.count > Self.keep {
                        let oldest = parseOrder.removeFirst()
                        parseCache.removeValue(forKey: oldest)
                    }
                }
                parseCache[cacheKey] = result
            }
        }
        #endif
        return result
    }

    // MARK: 3. A list said out loud

    /// Loads the model while you're still talking, so the answer comes sooner.
    func prepareToSort() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *), isAvailable {
            talkingUntil = Date().addingTimeInterval(60)
            reading?.cancel()
            let session = LanguageModelSession(instructions: SpokenList.instructions)
            session.prewarm()
            sorter = session
        }
        #endif
    }

    /// Your list is sorted, or you closed the panel: anything that waited can go on.
    func doneTalking() {
        talkingUntil = .distantPast
        early?.answer.cancel()
        early = nil
        guard let service = waitingToRead else { return }
        waitingToRead = nil
        // A moment for the reading that was stopped to let go.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            readNewTitles(in: service)
        }
    }

    /// Begins on what you've said so far, at a pause. If those turn out to be all your words, the
    /// answer is on its way when you tap Done. If you go on, the next pause starts again.
    func startSorting(_ said: String) {
        guard isAvailable, said.split(separator: " ").count > 3, early.map({ !SpokenList.same($0.said, said) }) ?? true else { return }
        early?.answer.cancel()
        early = (said, ask(said))
    }

    /// What you said, as things to do. Nil when the rules should do it: no Apple Intelligence,
    /// something short they already have, or no answer in time.
    ///
    /// The answer is checked against your words by `SpokenList.checked`. How often each one gets
    /// it right is in Design/Instructions.md, "Voice".
    func sort(_ said: String, now: Date) async -> [QuickAdd]? {
        defer { doneTalking() }
        guard isAvailable, said.split(separator: " ").count > 3 else { return nil }
        #if DEBUG
        let began = Date(), ahead = early.map { SpokenList.same($0.said, said) } ?? false
        defer { NSLog("RunaVoice sorted in %.1f s%@", Date().timeIntervalSince(began), ahead ? ", with a head start" : "") }
        #endif
        startSorting(said)
        guard let answer = early?.answer else { return nil }
        // Slower than this and you'd wonder whether it heard you.
        let limit = Task { try? await Task.sleep(for: .seconds(8)); if !Task.isCancelled { answer.cancel() } }
        defer { limit.cancel() }
        let things = await withTaskCancellationHandler { await answer.value } onCancel: { answer.cancel() }
        return things.flatMap { SpokenList.checked($0, said: said, now: now, calendar: .current) }
    }

    /// One question to the phone's AI, on its own.
    private func ask(_ said: String) -> Task<[SpokenList.Thing]?, Never> {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let session = (sorter as? LanguageModelSession) ?? LanguageModelSession(instructions: SpokenList.instructions)
            sorter = nil
            return Task {
                do {
                    let answer = try await session.respond(to: SpokenList.prompt(said), generating: SpokenThings.self,
                                                           options: GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 600))
                    return answer.content.things.map { SpokenList.Thing(name: $0.name, when: $0.when) }
                } catch {
                    #if DEBUG
                    NSLog("RunaVoice failed: %@", String(describing: error))
                    #endif
                    return nil
                }
            }
        }
        #endif
        return Task { nil }
    }

    // MARK: 4. Wording the day

    /// A sentence about the day, if one has been written and passed the check. Asks for
    /// one in the background if not; the card updates when it arrives.
    ///
    /// One sentence is written at a time: the on-device model is heavy work for the
    /// phone, and asking for several at once only queues them up while the app stutters.
    /// Another day asked for meanwhile is asked again when this one lands (the card
    /// redraws then). Only the most recent sentences are kept.
    func sentence(for brief: DayBrief) -> String? {
        let key = brief.modelFacts.joined(separator: "|")
        if let written = sentences[key] { return written.isEmpty ? nil : written }
        guard isAvailable, inFlight.isEmpty, Date() > talkingUntil else { return nil }
        inFlight.insert(key)
        Task { @MainActor in
            let text = await write(brief.modelFacts)
            defer { inFlight.remove(key) }
            // Transient error: leave uncached so a later refresh can try again.
            guard let text else { return }
            let cleaned = BriefCheck.clean(text)
            // Evict only the oldest entry so the active day's sentence isn't wiped and regenerated.
            if sentences[key] == nil {
                sentenceOrder.append(key)
                while sentenceOrder.count > Self.keep {
                    let oldest = sentenceOrder.removeFirst()
                    sentences.removeValue(forKey: oldest)
                }
            }
            // An empty entry means "tried, didn't pass": don't ask again for these facts.
            sentences[key] = BriefCheck.isGrounded(cleaned, facts: brief.modelFacts) ? cleaned : ""
        }
        return nil
    }

    /// Plenty for today, tomorrow and a few changes to each in a day.
    private static let keep = 24

    private func write(_ facts: [String]) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let session = LanguageModelSession(instructions: """
                You write one short sentence, at most 22 words, that tells someone what a day on \
                their calendar looks like. Use only the facts given. Keep times exactly as written. \
                Be plain, calm and concrete, like a good assistant reading the day out loud. \
                No first person (I, me, my, we). No greetings. No em dashes. \
                No advice about health, feelings, rest or stress. No exclamation marks. No emoji.
                """)
            let prompt = "Facts:\n" + facts.map { "- \($0)" }.joined(separator: "\n")
            if let response = try? await session.respond(to: prompt, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 64)) {
                return BriefCheck.clean(response.content)
            }
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
@Generable
struct TitleJudgement {
    @Guide(description: "True if it's a health, medical, therapy, counseling or similarly private appointment")
    var personal: Bool
    @Guide(description: "True if something is due, submitted, examined or presented at it")
    var deadline: Bool
    @Guide(description: "True if it's a reminder to take medicine (pills, insulin, an inhaler, a drug by name), not an appointment or a class")
    var medicine: Bool
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct TitleJudgements {
    @Guide(description: "One judgement per title, in the same order as the titles")
    var items: [TitleJudgement]
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct ParsedLine {
    @Guide(description: "The task itself, short, in the person's words")
    var name: String
    @Guide(description: "The day it's due, only if they said", .anyOf(["today", "tomorrow", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "none"]))
    var due: String
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct SpokenThing {
    @Guide(description: "The thing to do, short, in their own words, without the day")
    var name: String
    @Guide(description: "Their words for which day, what time or how long, copied exactly. Empty if they didn't say")
    var when: String
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct SpokenThings {
    @Guide(description: "One for each thing they want to get done, in the order they said them")
    var things: [SpokenThing]
}
#endif
