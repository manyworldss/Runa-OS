import Foundation
import Observation
import Security

/// The trial of an AI that isn't on the phone (the owner, Dec 23: "Okay we will use Gemini").
///
/// Off, hidden and useless without a key, and the key is the owner's own, typed in here. One
/// switch lets it help by itself, in four places: what you might not have thought of
/// (`OutsideAsk`), what you say (`HeardAsk`), the big things coming up (`RunwayAsk`) and the words
/// at the top of Today (`Opening`). Those decide what's sent and which answers are fit to show,
/// and Runa's rules answer whenever it doesn't.
///
/// Until Jan 2 a second switch put "What am I forgetting?" on Today, for you to ask.
///
/// Apple's private model takes its place for everyone else when Apple says yes: that's a
/// second `Asker`, and nothing around it changes.
@MainActor
@Observable
final class OutsideTrial {
    /// False takes it out of a build altogether: before testers get one, and before the App
    /// Store (Docs/AppStore.md).
    static let isIncluded = true

    /// Its settings are showing: five taps on the version, in Settings.
    private(set) var isRevealed: Bool { didSet { keep(isRevealed, "outsideTrialRevealed") } }
    /// It helps by itself as you use Runa. The switch says what that sends.
    var helps: Bool { didSet { keep(helps, "outsideTrialHelps") } }
    /// Why it isn't answering, if that's something only you can fix. Said in Settings; while
    /// you're adding something, the rules just answer.
    private(set) var trouble: String?
    private(set) var hasKey: Bool
    @ObservationIgnored private let defaults = UserDefaults.standard

    init() {
        isRevealed = defaults.bool(forKey: "outsideTrialRevealed")
        helps = defaults.bool(forKey: "outsideTrialHelps")
        hasKey = Self.isIncluded && KeyStore.read() != nil
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaGemini sample|badkey`: switched on for this launch only, with no key saved.
        if Self.pretend != nil { (isRevealed, helps, hasKey) = (true, true, true) }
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
        if !isRevealed { helps = false }
    }

    /// False if the phone wouldn't keep it.
    func save(key: String) -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, KeyStore.save(key) else { return false }
        hasKey = true
        trouble = nil
        return true
    }

    func removeKey() {
        KeyStore.remove()
        hasKey = false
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
            let all: [(event: String, todo: String, question: String, before: Int)] = [
                ("Dinner with Priya", "Book a table", "Have you booked a table?", 1), ("Flight to Chicago", "Check in for your flight", "Have you checked in for your flight?", 1),
                ("Design conference", "Book flights", "Have you booked your flights?", 21), ("Design conference", "Book a hotel", "Have you booked a hotel?", 21),
            ]
            let ideas = all.compactMap { one -> [String: Any]? in
                guard let line = call.text.split(separator: "\n").first(where: { $0.contains(": " + one.event) }), let number = Int(line.prefix { $0.isNumber }) else { return nil }
                return ["event": number, "todo": one.todo, "question": one.question, "days_before": one.before]
            }
            return .success(String(decoding: (try? JSONSerialization.data(withJSONObject: ["ideas": ideas])) ?? Data(), as: UTF8.self))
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
            // "I called the bank and I need stamps": one's on the list already, and one's new.
            let listed = call.text.components(separatedBy: "Already on my list:").last?.split(separator: "\n").map(String.init) ?? []
            if said.lowercased().contains("called the bank"), let bank = listed.first(where: { $0.contains("Call the bank") }).flatMap({ Int($0.prefix { $0.isNumber }) }) {
                let answer: [String: Any] = ["heard": said, "things": [["name": "Buy stamps", "when": ""]], "list": ["name": "", "items": [String]()] as [String: Any],
                                             "changes": [["todo": bank, "what": "done", "when": ""] as [String: Any]], "question": "", "choices": [String]()]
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
