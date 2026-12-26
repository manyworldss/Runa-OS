// The same examples, read by Gemini the way the app asks it. `voicecheck gemini`: it asks for the
// key without showing it, keeps it in memory only, and sends only the made-up examples in
// `cases.swift` and `plain.swift`.
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

func askGemini(_ chosen: [Said], now: Date, calendar: Calendar, day: @escaping (Date?) -> String) async {
    guard let typed = getpass("Your Gemini key (it won't show, and it isn't saved): "), let key = String(validatingUTF8: typed), !key.isEmpty else { return print("No key, nothing sent.") }
    struct Reply: Sendable { var index: Int, text: String?, trouble: String?, seconds: Double }
    @Sendable func ask(_ index: Int, _ body: Data) async -> Reply {
        var request = URLRequest(url: GeminiCall.url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: GeminiCall.keyHeader)
        request.httpBody = body
        let start = Date()
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let seconds = Date().timeIntervalSince(start)
            switch GeminiCall.answer(status: (response as? HTTPURLResponse)?.statusCode ?? 0, reply: data) {
            case .success(let text): return Reply(index: index, text: text, trouble: nil, seconds: seconds)
            case .failure(let trouble): return Reply(index: index, text: nil, trouble: trouble.words, seconds: seconds)
            }
        } catch { return Reply(index: index, text: nil, trouble: "no answer", seconds: Date().timeIntervalSince(start)) }
    }
    let asks = chosen.map { HeardAsk.make(said: $0.text) }
    var replies: [Reply] = []
    // Eight at a time, so it's done in well under a minute.
    for start in stride(from: 0, to: chosen.count, by: 8) {
        replies += await withTaskGroup(of: Reply.self) { group in
            for index in start..<min(start + 8, chosen.count) {
                if let body = asks[index]?.call.body { group.addTask { await ask(index, body) } }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
    }
    if let trouble = replies.compactMap(\.trouble).first { print("Trouble:", trouble) }
    var results: [(Said, [(name: String, day: String)])] = [], asked: [String] = [], stayed = 0
    for (index, said) in chosen.enumerated() {
        guard let ask = asks[index] else { stayed += 1; continue }
        let found = replies.first { $0.index == index }?.text.flatMap { ask.understood($0, now: now, calendar: calendar) }
        if let question = found?.question { asked.append("\(said.text)\n        -> \(question.text) \(question.choices)") }
        let list = found?.list.map { [(name: $0.name + " " + $0.items.joined(separator: " "), day: day($0.due))] } ?? []
        results.append((said, list + (found?.things ?? []).map { ($0.name, day($0.due)) }))
    }
    report("Gemini, checked", results, seconds: replies.map(\.seconds))
    print("Kept on the phone: \(stayed). Questions asked: \(asked.count)")
    asked.forEach { print("  ", $0) }
}
