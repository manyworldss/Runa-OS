import Foundation
import Observation
import Security

/// The trial of an AI that isn't on the phone (the owner, Dec 23: "Okay we will use Gemini").
///
/// Off, hidden and useless without a key, and the key is the owner's own, typed in here. Two
/// switches. One asks a single question, "What am I forgetting?", and only when you tap
/// (`OutsideAsk`). The other lets it help by itself (the owner, Dec 26: "not just 1 or 2
/// clicks… we're using it to make the app smarter"): with what you say (`HeardAsk`) and with
/// the big things coming up (`RunwayAsk`). Those decide what's sent and which answers are fit
/// to show, and Runa's rules answer whenever it doesn't.
///
/// Apple's private model takes its place for everyone else when Apple says yes: that's a
/// second `Asker`, and nothing around it changes.
@MainActor
@Observable
final class OutsideTrial {
    /// False takes it out of a build altogether: before testers get one, and before the App
    /// Store (Docs/AppStore.md).
    static let isIncluded = true

    enum State: Equatable {
        case idle
        case asking
        /// What's left to answer, and how many things it was asked about.
        case answered([OutsideAsk.Idea], at: Date)
        case failed(String)
    }

    private(set) var state = State.idle
    /// Its settings are showing: five taps on the version, in Settings.
    private(set) var isRevealed: Bool { didSet { keep(isRevealed, "outsideTrialRevealed") } }
    var isOn: Bool {
        didSet {
            keep(isOn, "outsideTrialOn")
            if !isOn { stop() }
        }
    }
    /// It helps by itself as you use Runa. The switch says what that sends.
    var helps: Bool { didSet { keep(helps, "outsideTrialHelps") } }
    /// Why it isn't answering, if that's something only you can fix. Said in Settings; while
    /// you're adding something, the rules just answer.
    private(set) var trouble: String?
    private(set) var hasKey: Bool
    /// You've seen the whole of what's sent, and said go ahead. Asked again after a new key.
    private(set) var hasSeenWhatsSent: Bool { didSet { keep(hasSeenWhatsSent, "outsideTrialSeen") } }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var task: Task<Void, Never>?

    init() {
        isRevealed = defaults.bool(forKey: "outsideTrialRevealed")
        isOn = defaults.bool(forKey: "outsideTrialOn")
        helps = defaults.bool(forKey: "outsideTrialHelps")
        hasSeenWhatsSent = defaults.bool(forKey: "outsideTrialSeen")
        hasKey = Self.isIncluded && KeyStore.read() != nil
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaGemini sample|badkey`: switched on for this launch only, with no key saved.
        if Self.pretend != nil { (isRevealed, isOn, helps, hasKey) = (true, true, true, true) }
        #endif
    }

    private func keep(_ value: Bool, _ name: String) {
        #if DEBUG && targetEnvironment(simulator)
        // An observed property saves itself even while it's being set up, so a launch that
        // only pretends would have left the trial switched on.
        if Self.pretend != nil { return }
        #endif
        defaults.set(value, forKey: name)
    }

    /// The question is on Today.
    var isReady: Bool { Self.isIncluded && isRevealed && isOn && hasKey }

    /// It may answer by itself.
    var isHelping: Bool { Self.isIncluded && isRevealed && helps && hasKey }

    /// Its answer, or nil if it's off, slow or in trouble: then the rules answer instead.
    func answer(_ call: OutsideCall, within seconds: Double) async -> String? {
        guard isHelping, let asker = Self.asker() else { return nil }
        let result = await withTaskGroup(of: Result<String, GeminiCall.Trouble>?.self) { group in
            group.addTask { await asker.answer(call) }
            group.addTask { try? await Task.sleep(for: .seconds(seconds)); return nil }
            defer { group.cancelAll() }
            return await group.next() ?? nil
        }
        switch result {
        case .success(let text):
            trouble = nil
            return text
        case .failure(let what):
            if what.isYours { trouble = what.words }
            return nil
        case nil: return nil
        }
    }

    /// Shows or hides the settings. Hiding them turns it off, so nothing hidden is ever on.
    func reveal() {
        guard Self.isIncluded else { return }
        isRevealed.toggle()
        if !isRevealed { (isOn, helps) = (false, false) }
    }

    /// False if the phone wouldn't keep it.
    func save(key: String) -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, KeyStore.save(key) else { return false }
        hasKey = true
        hasSeenWhatsSent = false
        trouble = nil
        stop()
        return true
    }

    func removeKey() {
        KeyStore.remove()
        hasKey = false
        hasSeenWhatsSent = false
        stop()
    }

    func agree() { hasSeenWhatsSent = true }

    func stop() {
        task?.cancel()
        task = nil
        state = .idle
    }

    /// An answered idea leaves the list.
    func settle(_ idea: OutsideAsk.Idea) {
        guard case .answered(let ideas, let at) = state else { return }
        state = .answered(ideas.filter { $0.id != idea.id }, at: at)
    }

    /// - Parameter read: turns the answer into ideas, once it's here.
    func put(_ ask: OutsideAsk, read: @escaping @MainActor (String) -> [OutsideAsk.Idea]?) {
        guard isReady, state != .asking, let asker = Self.asker() else { return }
        state = .asking
        task = Task { [weak self] in
            let result = await asker.answer(ask.call)
            guard let self, !Task.isCancelled else { return }
            switch result {
            case .success(let text):
                state = read(text).map { .answered($0, at: Date()) } ?? .failed(GeminiCall.Trouble.unreadable.words)
            case .failure(let trouble):
                state = .failed(trouble.words)
            }
            task = nil
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    private static var pretend: String? { UserDefaults.standard.string(forKey: "RunaGemini") }

    /// `-RunaAsk key`: whether a key is kept, found again, and gone once removed.
    static func tryKey() -> String {
        guard KeyStore.read() == nil else { return "a key is already saved, left alone" }
        let saved = OutsideTrial().save(key: " made-up-key ")
        let found = OutsideTrial().hasKey && KeyStore.read() == "made-up-key"
        OutsideTrial().removeKey()
        return "saved \(saved), found \(found), gone \(!OutsideTrial().hasKey)"
    }
    #endif

    private static func asker() -> Asker? {
        #if DEBUG && targetEnvironment(simulator)
        if pretend == "sample" { return SampleAsker() }
        if pretend == "badkey" { return GeminiAsker(key: "not-a-real-key") }
        #endif
        return KeyStore.read().map(GeminiAsker.init(key:))
    }
}

/// Whoever is asked. One question out, one answer back.
protocol Asker: Sendable {
    func answer(_ call: OutsideCall) async -> Result<String, GeminiCall.Trouble>
}

struct GeminiAsker: Asker {
    let key: String

    /// Nothing about it is kept on the phone: no cache, no cookies.
    private static let session: URLSession = {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 30
        settings.urlCache = nil
        settings.httpShouldSetCookies = false
        return URLSession(configuration: settings)
    }()

    func answer(_ call: OutsideCall) async -> Result<String, GeminiCall.Trouble> {
        var request = URLRequest(url: GeminiCall.url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: GeminiCall.keyHeader)
        request.httpBody = call.body
        do {
            let (reply, response) = try await Self.session.data(for: request)
            return GeminiCall.answer(status: (response as? HTTPURLResponse)?.statusCode ?? 0, reply: reply)
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(error.code) {
            return .failure(.offline)
        } catch {
            return .failure(.busy)
        }
    }
}

#if DEBUG && targetEnvironment(simulator)
/// `-RunaGemini sample`: an answer about the sample week, to see the screens without a key.
private struct SampleAsker: Asker {
    func answer(_ call: OutsideCall) async -> Result<String, GeminiCall.Trouble> {
        try? await Task.sleep(for: .seconds(1.5))
        switch call.job {
        case .forgetting:
            let ideas = [("Book a table for six", 1), ("Print the handouts", 2)].filter { call.text.contains("\n\($0.1). ") }
                .map { #"{"event":\#($0.1),"todo":"\#($0.0)","days_before":1}"# }
            return .success(#"{"ideas":[\#(ideas.joined(separator: ","))]}"#)
        case .heard:
            // Hears one word right, and leaves the rest to be read by the rules.
            let said = call.text.split(separator: "\n").dropFirst().first.map(String.init) ?? ""
            // "Call the guy about the sink": which guy? Then it knows.
            if said.lowercased().contains("the guy") {
                let told = call.text.range(of: "They answered: ").map { String(call.text[$0.upperBound...].prefix { $0 != "\n" }) }
                let name = told.map { "Call \($0.lowercased()) about the sink" } ?? "Call the guy about the sink"
                let answer: [String: Any] = ["heard": said, "things": [["name": name, "when": ""]], "list": ["name": "", "items": [String]()] as [String: Any],
                                             "question": told == nil ? "Which guy?" : "", "choices": told == nil ? ["The plumber", "The landlord"] : []]
                return .success(String(decoding: (try? JSONSerialization.data(withJSONObject: answer)) ?? Data(), as: UTF8.self))
            }
            let answer: [String: Any] = ["heard": said.replacingOccurrences(of: "my ami", with: "Miami", options: .caseInsensitive),
                                         "things": [String](), "list": ["name": "", "items": [String]()] as [String: Any]]
            return .success(String(decoding: (try? JSONSerialization.data(withJSONObject: answer)) ?? Data(), as: UTF8.self))
        case .opening:
            // Leads with what's first on the list it was sent, so it holds up whenever it's asked.
            let open = call.text.components(separatedBy: "Open:\n").last?.components(separatedBy: "\n").filter { $0.first?.isNumber == true } ?? []
            guard let one = open.first else { return .failure(.unreadable) }
            let name = one.dropFirst(3).prefix { $0 != "." }.lowercased()
            let time = one.range(of: "Free time for it: ").map { one[$0.upperBound...].prefix { $0 != "." && $0 != "," } } ?? "today"
            let event = one.range(of: " For ").map { String(one[$0.upperBound...].prefix { $0 != "." }) }
            let line = event.map { "\($0.replacingOccurrences(of: ", ", with: " is ")), and nothing's set for it yet. \(time.prefix(1).uppercased() + time.dropFirst()) is free to [1: \(name)]." }
                ?? "There's still [1: \(name)] to fit in, and \(time) is free."
            let answer: [String: Any] = ["why": "", "pick": 1, "line": line, "wait": ""]
            return .success(String(decoding: (try? JSONSerialization.data(withJSONObject: answer)) ?? Data(), as: UTF8.self))
        case .runway:
            return .success(#"{"steps":[{"todo":"Book a ride to the airport","days_before":2}],"pack":["Sunscreen","Sunglasses"]}"#)
        }
    }
}
#endif

/// The one key, in the phone's Keychain: on this device only, never in a backup or iCloud,
/// and readable only while the phone is unlocked.
private enum KeyStore {
    private static let place: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.runaOS.Runa.outside",
        kSecAttrAccount as String: "gemini",
    ]

    static func read() -> String? {
        var query = place
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ key: String) -> Bool {
        remove()
        var item = place
        item[kSecValueData as String] = Data(key.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func remove() { SecItemDelete(place as CFDictionary) }
}

extension RunaModel {
    /// What would be sent right now, word for word.
    var outsideAsk: OutsideAsk {
        let calendar = Calendar.current
        let end = calendar.date(byAdding: .day, value: OutsideAsk.daysAhead + 1, to: calendar.startOfDay(for: now)) ?? now
        return OutsideAsk.make(
            items: calendarService.items(from: calendar.startOfDay(for: now), to: end, excluding: settings.excludedCalendarIDs),
            todos: todos, now: now, calendar: calendar, readsPrivate: readsPrivate)
    }

    func askOutside() {
        let ask = outsideAsk
        outside.put(ask) { [weak self] text in
            guard let self else { return nil }
            return ask.ideas(in: text, known: reminders.open.map(\.name) + openNeeds.map(\.need.name), answered: dismissedInsightIDs, now: now, calendar: .current)
        }
    }

    /// Yes: it goes on your list for that day, with the usual Undo.
    func accept(_ idea: OutsideAsk.Idea) {
        remember(idea)
        addTodo(name: idea.name, due: idea.by)
    }

    /// No: not for this event again.
    func skip(_ idea: OutsideAsk.Idea) { remember(idea) }

    private func remember(_ idea: OutsideAsk.Idea) {
        settings.dismissedInsights[idea.id] = idea.eventDay.addingTimeInterval(2 * 86_400)
        outside.settle(idea)
    }
}
