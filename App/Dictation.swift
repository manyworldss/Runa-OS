#if os(iOS)
import AVFoundation
import Foundation
import Observation
import Speech

/// Telling Runa what you need to do, out loud.
///
/// Recognition runs on this phone only: nothing you say is sent to a server, which
/// keeps Runa's rule that what you say or type stays on your devices.
///
/// Two engines (Dec 17, "voice doesn't work very well; why do I need the keyboard?"):
/// - iOS 26 and later: Apple's SpeechAnalyzer (`SpeechTranscriber`), the newer
///   on-device model. If this phone doesn't have it for your language yet, Runa asks
///   the system to download it once ("Getting voice ready"), instead of turning voice
///   off. That was the common reason Runa's mic said to use the keyboard's.
/// - iOS 17 to 25: `SFSpeechRecognizer` with `requiresOnDeviceRecognition`, as before.
///   If the phone can't do that for your language, voice is off rather than sending
///   audio anywhere.
///
/// Listening stops by itself after a pause, so a list is: tap, talk, stop talking.
@MainActor
@Observable
final class Dictation {
    enum State: Equatable {
        case idle
        case starting
        /// Downloading Apple's on-device speech model, the first time (0 to 1).
        case preparing(Double)
        case listening
        /// Audio stopped; waiting for the recognizer's last word.
        case finishing
        case unavailable(String)
    }

    /// What was heard, once listening ends. A new value each time, so views can react.
    struct Heard: Equatable {
        let id = UUID()
        /// What you said, with misheard words put right if the bigger AI's help is on.
        let text: String
        /// An AI sorted it already; nil leaves it to the rules.
        var things: [QuickAdd]? = nil
        /// It was one list.
        var list: SaidList? = nil
        /// The misheard words that were put right.
        var fixed: Set<String> = []
        /// Read by the AI off the phone.
        var isOutside = false
        /// What it needs to know before it makes sense.
        var question: Understood.Question? = nil
        /// What it asked about this before, and what you told it.
        var answers: [HeardAsk.Answer] = []
    }

    private(set) var state: State = .idle
    /// The words so far, live while listening.
    private(set) var transcript = ""
    /// How loud you are, 0 to 1, a new reading with each slice of audio (up to about 50
    /// a second). Not observed: the orb reads `energy` each time it draws a frame, so a
    /// reading doesn't make SwiftUI rebuild the listening panel and re-read what was
    /// said, which it did 50 times a second until Dec 18 (the owner: the voice box
    /// "feels weird" and slow).
    @ObservationIgnored private(set) var level: Double = 0 {
        didSet {
            energy = Self.smoothed(energy, toward: level)
            speech.hear(level, at: Date())
        }
    }
    /// Loudness, smoothed: rises fast when you speak, falls slowly when you stop, so the
    /// orb moves like breath rather than flickering with every syllable.
    @ObservationIgnored private(set) var energy: Double = 0

    /// `level` is on a decibel scale: room noise sits near 0.15 and speech near the phone
    /// reaches about 0.7. That span maps onto 0...1, eased at both ends.
    nonisolated static func smoothed(_ energy: Double, toward level: Double) -> Double {
        let x = min(1, max(0, (level - 0.15) / 0.5))
        let target = x * x * (3 - 2 * x)
        return target > energy ? energy * 0.35 + target * 0.65 : energy * 0.88 + target * 0.12
    }
    private(set) var heard: Heard?

    /// Sorts what you said into things to do while the panel is still up, in about two seconds
    /// (`RunaModel.understand`). Nil leaves it to the rules.
    @ObservationIgnored var sort: ((String) async -> Understood)?
    @ObservationIgnored private var sorting: Task<Void, Never>?
    /// Gets the words so far each time you stop for a second, so the sorting has a head start.
    @ObservationIgnored var headStart: ((String) -> Void)?
    @ObservationIgnored private var breath: Task<Void, Never>?

    /// Decides when you've finished: a real silence, not the transcriber falling behind.
    @ObservationIgnored private var speech = SpeechPause(now: Date())
    /// Times the microphone changed while listening (`carryOn`).
    @ObservationIgnored private var switches = 0

    /// Words this person actually uses: their to-do names and calendar titles. Passed
    /// to the recogniser as `contextualStrings`, which biases it toward these phrases,
    /// so "Stats lecture" or a friend's name comes out right. Stays on the phone.
    @ObservationIgnored var vocabulary: [String] = []

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: .current)
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var quiet: Task<Void, Never>?
    /// The iOS 26 engine while it's in use (typed `Any` so this class still builds for
    /// iOS 17; it's always a `ModernListener`).
    @ObservationIgnored private var modern: Any?
    @ObservationIgnored private var audioActive = false
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var routeObserver: NSObjectProtocol?

    var isActive: Bool {
        switch state {
        case .starting, .preparing, .listening, .finishing: return true
        case .idle, .unavailable: return false
        }
    }

    func toggle() {
        if isActive { stop() } else { Task { await start() } }
    }

    func start() async {
        guard !isActive else { return }
        transcript = ""
        level = 0
        energy = 0
        state = .starting
        guard await Self.permitted() else {
            state = .unavailable("To hear you, Runa needs the microphone and speech recognition. Turn them on in Settings → Runa.")
            return
        }
        if #available(iOS 26, *), SpeechTranscriber.isAvailable,
           let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current) {
            await startModern(locale: locale)
            return
        }
        guard let recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            state = .unavailable("This phone can't recognise speech on-device for your language, and Runa won't send your voice anywhere. Use the keyboard's mic instead.")
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            audioActive = true
            observeAudioInterruptions()

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = true
            request.addsPunctuation = true
            request.taskHint = .dictation
            request.contextualStrings = Array(vocabulary.prefix(100))
            self.request = request

            try openMicrophone()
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

    /// The iOS 26 engine: downloads the speech model the first time (shown as
    /// "Getting voice ready"), then streams the microphone into it. Results arrive as
    /// finished stretches plus the words still being worked out, joined into one live
    /// transcript, so the panel shows what you're saying as you say it.
    @available(iOS 26, *)
    private func startModern(locale: Locale) async {
        do {
            let listener = try await ModernListener.make(locale: locale, vocabulary: vocabulary) { [weak self] fraction in
                guard let self, self.isActive else { return }
                self.state = .preparing(fraction)
            }
            // Cancelled while the model downloaded.
            guard isActive else { await listener?.cancel(); return }
            guard let listener else {
                state = .unavailable("Couldn't get voice ready on this iPhone. Try again in a moment, or use the keyboard's mic.")
                return
            }
            modern = listener

            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            audioActive = true
            observeAudioInterruptions()

            try await listener.begin { [weak self] text, final in
                Task { @MainActor in self?.received(text, final: final) }
            }
            try openMicrophone()
            state = .listening
            waitForPause()
        } catch {
            if let listener = modern as? ModernListener { await listener.cancel() }
            modern = nil
            stopAudio()
            state = .unavailable("Couldn't start listening: \(error.localizedDescription)")
        }
    }

    /// Stop listening and hand over what was heard.
    func stop() {
        guard isActive else { return }
        quiet?.cancel()
        if case .preparing = state {
            // Still downloading: nothing was heard yet, so there's nothing to hand over.
            cancel()
            return
        }
        stopAudio()
        state = .finishing
        if #available(iOS 26, *), let listener = modern as? ModernListener {
            // Tell the analyzer the audio has ended, so it finalizes the last words now
            // instead of waiting; its results then end and deliver what was heard.
            Task { await listener.finish() }
        }
        // The final result usually arrives within a moment; don't wait on it forever.
        quiet = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            self?.deliver()
        }
    }

    /// Throw away what was heard.
    func cancel() {
        sorting?.cancel()
        sorting = nil
        breath?.cancel()
        quiet?.cancel()
        task?.cancel()
        task = nil
        if #available(iOS 26, *), let listener = modern as? ModernListener {
            Task { await listener.cancel() }
        }
        modern = nil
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
            speech.word(at: Date())
            listenForBreath()
        }
        if final { deliver() }
    }

    private func listenForBreath() {
        breath?.cancel()
        guard let headStart else { return }
        breath = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(0.9))
            guard !Task.isCancelled, let self, self.isActive, !self.transcript.isEmpty else { return }
            headStart(self.transcript)
        }
    }

    /// The microphone, into whichever recogniser is in use.
    private func openMicrophone() throws {
        let heard: @Sendable (Double) -> Void = { [weak self] level in
            Task { @MainActor in self?.level = level }
        }
        if #available(iOS 26, *), let listener = modern as? ModernListener {
            try Self.installTap(on: engine.inputNode, converting: listener.format, into: listener.input, level: heard)
        } else if let request {
            Self.installTap(on: engine.inputNode, feeding: request, level: heard)
        }
        engine.prepare()
        try engine.start()
    }

    /// The microphone changed: headphones, a car, or the phone settling on one just after it
    /// starts. The system stops the audio when that happens, and until Dec 23 Runa took it as the
    /// end of what you were saying. Now it carries on with the new one.
    private func carryOn() {
        guard state == .listening else { return }
        switches += 1
        guard switches <= 5 else { return stop() }
        do { try openMicrophone() } catch { stop() }
    }

    /// Looks a few times a second for the silence that ends the list (`SpeechPause`).
    private func waitForPause() {
        speech = SpeechPause(now: Date())
        switches = 0
        quiet?.cancel()
        quiet = Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self, self.state == .listening else { return }
                if self.speech.isOver(at: Date()) { return self.stop() }
            }
        }
    }

    private func deliver() {
        guard state == .finishing || state == .listening, sorting == nil else { return }
        breath?.cancel()
        quiet?.cancel()
        task?.cancel()
        task = nil
        if #available(iOS 26, *), let listener = modern as? ModernListener {
            Task { await listener.cancel() }
        }
        modern = nil
        stopAudio()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        level = 0
        guard !text.isEmpty, let sort else {
            state = .idle
            if !text.isEmpty { heard = Heard(text: text) }
            return
        }
        state = .finishing
        sorting = Task { @MainActor [weak self] in
            let found = await sort(text)
            guard !Task.isCancelled, let self, self.state == .finishing else { return }
            self.sorting = nil
            self.state = .idle
            self.heard = Heard(text: found.text, things: found.things, list: found.list, fixed: found.changed(from: text), isOutside: found.isOutside, question: found.question)
        }
    }

    private func observeAudioInterruptions() {
        removeAudioObservers()
        let center = NotificationCenter.default
        interruptionObserver = center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let typeValue = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard typeValue == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor [weak self] in
                guard let self, self.state == .listening else { return }
                if self.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.cancel()
                } else {
                    self.stop()
                }
            }
        }
        routeObserver = center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.carryOn() }
        }
    }

    private func removeAudioObservers() {
        let center = NotificationCenter.default
        if let interruptionObserver { center.removeObserver(interruptionObserver); self.interruptionObserver = nil }
        if let routeObserver { center.removeObserver(routeObserver); self.routeObserver = nil }
    }

    private func stopAudio() {
        removeAudioObservers()
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        if audioActive {
            audioActive = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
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

    /// The microphone into the iOS 26 analyzer. It doesn't convert audio itself, so
    /// each buffer is converted to the format it asked for (usually 16 kHz mono).
    @available(iOS 26, *)
    nonisolated private static func installTap(on input: AVAudioInputNode, converting format: AVAudioFormat,
                                               into stream: AsyncStream<AnalyzerInput>.Continuation,
                                               level: @escaping @Sendable (Double) -> Void) throws {
        let source = input.outputFormat(forBus: 0)
        guard let converter = AVAudioConverter(from: source, to: format) else {
            throw NSError(domain: "Runa.Dictation", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "This microphone's audio can't be read on this iPhone."])
        }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: source) { buffer, _ in
            level(loudness(of: buffer))
            let ratio = format.sampleRate / source.sampleRate
            let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 16
            guard let converted = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
            // Each buffer is handed to the converter once. A small box rather than a
            // captured `var`: these callbacks may run concurrently.
            let given = Given()
            var error: NSError?
            _ = converter.convert(to: converted, error: &error) { _, status in
                if given.done {
                    status.pointee = .noDataNow
                    return nil
                }
                given.done = true
                status.pointee = .haveData
                return buffer
            }
            if error == nil, converted.frameLength > 0 {
                stream.yield(AnalyzerInput(buffer: converted))
            }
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

/// Whether a buffer has been handed to the converter yet (see `installTap`).
private final class Given: @unchecked Sendable {
    var done = false
}

/// Apple's iOS 26 on-device transcriber, set up for one listen: the model (downloaded
/// first if this phone doesn't have it), the analyzer, the stream the microphone
/// feeds, and the loop that reads results back.
@available(iOS 26, *)
final class ModernListener {
    let format: AVAudioFormat
    let input: AsyncStream<AnalyzerInput>.Continuation
    private let stream: AsyncStream<AnalyzerInput>
    private let analyzer: SpeechAnalyzer
    private let transcriber: SpeechTranscriber
    private var reading: Task<Void, Never>?

    private init(format: AVAudioFormat, analyzer: SpeechAnalyzer, transcriber: SpeechTranscriber) {
        self.format = format
        self.analyzer = analyzer
        self.transcriber = transcriber
        (stream, input) = AsyncStream<AnalyzerInput>.makeStream()
    }

    /// Nil if the system has no audio format for it (shouldn't happen once the model is
    /// installed). `progress` hears how far a first-time download has got.
    static func make(locale: Locale, vocabulary: [String] = [],
                     progress: @escaping @MainActor (Double) -> Void) async throws -> ModernListener? {
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                            reportingOptions: [.volatileResults], attributeOptions: [])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            let watching = Task { @MainActor in
                while !Task.isCancelled {
                    progress(request.progress.fractionCompleted)
                    try? await Task.sleep(for: .milliseconds(200))
                }
            }
            defer { watching.cancel() }
            try await request.downloadAndInstall()
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else { return nil }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        if !vocabulary.isEmpty {
            let context = AnalysisContext()
            context.contextualStrings[.general] = Array(vocabulary.prefix(100))
            try? await analyzer.setContext(context)
        }
        return ModernListener(format: format, analyzer: analyzer, transcriber: transcriber)
    }

    /// Starts analysing, and reads results until the analyzer finishes: each final
    /// stretch is kept, and the words still being worked out are shown after them.
    /// `update` gets the whole transcript so far, and `final` once it's complete.
    func begin(update: @escaping @Sendable (String, Bool) -> Void) async throws {
        let results = transcriber.results
        reading = Task {
            var settled = ""
            do {
                for try await result in results {
                    guard !Task.isCancelled else { return }
                    let text = String(result.text.characters)
                    if result.isFinal {
                        settled += text
                        update(settled, false)
                    } else {
                        update(settled + text, false)
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
            }
            guard !Task.isCancelled else { return }
            update(settled, true)
        }
        try await analyzer.start(inputSequence: stream)
    }

    /// The audio has ended: finalize the last words, then the results end.
    func finish() async {
        input.finish()
        try? await analyzer.finalizeAndFinishThroughEndOfInput()
    }

    func cancel() async {
        input.finish()
        reading?.cancel()
        try? await analyzer.cancelAndFinishNow()
    }
}

#if DEBUG && targetEnvironment(simulator)
// For the layout check (`-RunaOpen voice`, see DebugTour). In this file because the
// state it fakes is private(set).
extension Dictation {
    /// Listening without a microphone: a voice that rises and falls, and a list that
    /// arrives a piece at a time, so the voice animation can be seen in the simulator.
    /// Like the real thing, a pause after the last words ends it and hands the list over,
    /// so the heard card and its readback can be seen too (it listened forever before).
    func fakeListening() {
        state = .listening
        // `-RunaSay "…"`: that instead, a few words at a time.
        let own = UserDefaults.standard.string(forKey: "RunaSay")?.split(separator: " ").map(String.init) ?? []
        let words = own.isEmpty ? ["essay due friday.", " groceries tomorrow.", " then call the bank"]
            : stride(from: 0, to: own.count, by: 6).map { own[$0..<min($0 + 6, own.count)].joined(separator: " ") + " " }
        Task { @MainActor in
            let start = Date()
            // `-RunaQuiet YES`: nobody says anything, so a tap-through has time to tap Type.
            if UserDefaults.standard.bool(forKey: "RunaQuiet") {
                while state == .listening, Date().timeIntervalSince(start) < 90 { try? await Task.sleep(for: .milliseconds(200)) }
                return
            }
            // A moment before the first word, as with anyone.
            let quiet = 1.5, lastWord = quiet + Double(words.count - 1) * 2.5
            while state == .listening {
                let t = Date().timeIntervalSince(start)
                if t > lastWord + 3 + 2 {
                    deliver()
                    return
                }
                // Like `loudness`: room noise near 0.15, speech up to about 0.7, in
                // phrases of syllables with breaths between them.
                let phrase = max(0, sin(t * 1.3))
                level = 0.12 + 0.55 * phrase * (0.6 + 0.4 * abs(sin(t * 9)))
                let said = t < quiet ? 0 : min(words.count, Int((t - quiet) / 2.5) + 1)
                let now = words.prefix(said).joined()
                if now != transcript { transcript = now; listenForBreath() }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }
}
#endif
#endif
