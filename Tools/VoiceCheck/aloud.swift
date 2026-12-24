#if os(macOS)
import AVFoundation
import Speech

/// The words, said by the Mac's own voice and written down by the speech engine Runa uses on
/// iOS 26. Nothing is played out loud or sent anywhere, and the file is deleted after.
func aloud(_ text: String) async throws -> String {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("voicecheck-\(UUID().uuidString).wav")
    defer { try? FileManager.default.removeItem(at: file) }
    let say = Process()
    say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    say.arguments = ["-o", file.path, "--data-format=LEI16@16000", text]
    try say.run()
    say.waitUntilExit()

    let transcriber = SpeechTranscriber(locale: Locale(identifier: "en_US"), transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
    let analyzer = SpeechAnalyzer(modules: [transcriber])
    let writing = Task { try await transcriber.results.reduce(into: "") { $0 += String($1.text.characters) } }
    if let end = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: file)) {
        try await analyzer.finalizeAndFinish(through: end)
    } else {
        await analyzer.cancelAndFinishNow()
    }
    return try await writing.value
}
#endif
