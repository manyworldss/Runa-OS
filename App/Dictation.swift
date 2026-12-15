#if os(iOS)
import AVFoundation
import Foundation
import Observation
import Speech

/// Saying a list out loud: "essay due friday, it's hard. groceries tomorrow, easy."
///
/// Recognition runs on this phone only (`requiresOnDeviceRecognition`): if the phone
/// can't do that for your language, voice is off rather than sending audio to a
/// server. That keeps Runa's rule that what you say or type stays on your devices.
/// Listening stops by itself after a short pause, so a list is: tap, talk, stop talking.
@MainActor
@Observable
final class Dictation {
    enum State: Equatable {
        case idle
        case starting
        case listening
        /// Audio stopped; waiting for the recognizer's last word.
        case finishing
        case unavailable(String)
    }

    /// What was heard, once listening ends. A new value each time, so views can react.
    struct Heard: Equatable {
        let id = UUID()
        let text: String
    }

    private(set) var state: State = .idle
    /// The words so far, live while listening.
    private(set) var transcript = ""
    /// How loud you are, 0 to 1, for the listening ring.
    private(set) var level: Double = 0
    private(set) var heard: Heard?

    /// How long a pause ends the list. Long enough to think of the next item.
    static let pause: Duration = .seconds(2.2)

    /// Words this person actually uses: their to-do names and calendar titles. Passed
    /// to the recogniser as `contextualStrings`, which biases it toward these phrases,
    /// so "Stats lecture" or a friend's name comes out right. Stays on the phone.
    @ObservationIgnored var vocabulary: [String] = []

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: .current)
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var quiet: Task<Void, Never>?

    var isActive: Bool { state == .starting || state == .listening || state == .finishing }

    func toggle() {
        if isActive { stop() } else { Task { await start() } }
    }

    func start() async {
        guard !isActive else { return }
        transcript = ""
        level = 0
        state = .starting
        guard await Self.permitted() else {
            state = .unavailable("To hear a list, Runa needs the microphone and speech recognition. Turn them on in Settings → Runa.")
            return
        }
        guard let recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            state = .unavailable("This phone can't recognise speech on-device for your language, and Runa won't send your voice anywhere. Use the keyboard's mic instead: say your list there and Runa splits it.")
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = true
            request.addsPunctuation = true
            request.taskHint = .dictation
            request.contextualStrings = Array(vocabulary.prefix(100))
            self.request = request

            Self.installTap(on: engine.inputNode, feeding: request) { [weak self] level in
                Task { @MainActor in self?.level = level }
            }
            engine.prepare()
            try engine.start()

            task = Self.recognize(with: recognizer, request: request) { [weak self] text, final in
                Task { @MainActor in self?.received(text, final: final) }
            }
            state = .listening
            waitForPause()
        } catch {
            stopAudio()
            state = .unavailable("Couldn't start listening: \(error.localizedDescription)")
        }
    }

    /// Stop listening and hand over what was heard.
    func stop() {
        guard isActive else { return }
        quiet?.cancel()
        stopAudio()
        state = .finishing
        // The final result usually arrives within a moment; don't wait on it forever.
        quiet = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            self?.deliver()
        }
    }

    /// Throw away what was heard.
    func cancel() {
        quiet?.cancel()
        task?.cancel()
        task = nil
        stopAudio()
        transcript = ""
        state = .idle
    }

    func dismissNote() {
        if case .unavailable = state { state = .idle }
    }

    private func received(_ text: String?, final: Bool) {
        if let text, !text.isEmpty, text != transcript {
            transcript = text
            if state == .listening { waitForPause() }
        }
        if final { deliver() }
    }

    private func waitForPause() {
        quiet?.cancel()
        quiet = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.pause)
            guard !Task.isCancelled, let self, self.state == .listening else { return }
            // Nothing said at all yet: keep waiting a little longer before giving up.
            if self.transcript.isEmpty {
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled, self.state == .listening else { return }
            }
            self.stop()
        }
    }

    private func deliver() {
        guard state == .finishing || state == .listening else { return }
        quiet?.cancel()
        task?.cancel()
        task = nil
        stopAudio()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        state = .idle
        level = 0
        if !text.isEmpty { heard = Heard(text: text) }
    }

    private func stopAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: Off the main thread
    // The audio tap and the recognizer call back on their own threads, so their
    // closures are made in nonisolated functions (not tied to the main actor) and hop
    // back with Task { @MainActor }.

    nonisolated private static func permitted() async -> Bool {
        let speech = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    nonisolated private static func installTap(on input: AVAudioInputNode,
                                               feeding request: SFSpeechAudioBufferRecognitionRequest,
                                               level: @escaping @Sendable (Double) -> Void) {
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
            level(loudness(of: buffer))
        }
    }

    nonisolated private static func recognize(with recognizer: SFSpeechRecognizer,
                                              request: SFSpeechAudioBufferRecognitionRequest,
                                              update: @escaping @Sendable (String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            update(result?.bestTranscription.formattedString, (result?.isFinal ?? false) || error != nil)
        }
    }

    /// Root-mean-square of the buffer, mapped from about -50 dB (silence) to 0 dB.
    nonisolated private static func loudness(of buffer: AVAudioPCMBuffer) -> Double {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for index in 0..<count { sum += samples[index] * samples[index] }
        let rms = sqrt(sum / Float(count))
        let decibels = 20 * log10(max(rms, 0.000_01))
        return Double(min(max((decibels + 50) / 50, 0), 1))
    }
}

#if DEBUG && targetEnvironment(simulator)
// For the layout check (`-RunaOpen voice`, see DebugTour). In this file because the
// state it fakes is private(set).
extension Dictation {
    /// Listening without a microphone: a voice that rises and falls, and a list that
    /// arrives a piece at a time, so the voice animation can be seen in the simulator.
    func fakeListening() {
        state = .listening
        let words = ["essay due friday, it's hard.", " groceries tomorrow, easy.", " then call the bank"]
        Task { @MainActor in
            let start = Date()
            while state == .listening {
                let t = Date().timeIntervalSince(start)
                // Like `loudness`: room noise near 0.15, speech up to about 0.7, in
                // phrases of syllables with breaths between them.
                let phrase = max(0, sin(t * 1.3))
                level = 0.12 + 0.55 * phrase * (0.6 + 0.4 * abs(sin(t * 9)))
                let said = min(words.count, Int(t / 2.5) + 1)
                transcript = words.prefix(said).joined()
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }
}
#endif
#endif
