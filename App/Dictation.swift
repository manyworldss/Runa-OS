#if os(iOS)
import AVFoundation
import Foundation
import Observation
import Speech
import UIKit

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
/// You end it, with Done. Runa stopped by itself after a pause until Dec 27, and people were cut
/// off while they talked (`SpeechPause`). Now it only stops when nobody's been there for a while.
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
        /// What you said about to-dos you already have.
        var changes: [TodoChange] = []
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

    /// Notices when nobody's there any more.
    @ObservationIgnored private var speech = SpeechPause(now: Date())
    /// You've stopped for a moment. It's still listening, and the panel says so.
    private(set) var isWaiting = false
    /// Goes up each time listening starts or is called off, so a start that was still getting
    /// ready can tell it's no longer wanted. It used to open the microphone after you'd cancelled.
    @ObservationIgnored private var turn = 0
    /// Which recogniser is being heard (`hearOn`): a late word from the one before doesn't count.
    @ObservationIgnored private var part = 0
    /// What was said before the recogniser had to start again.
    @ObservationIgnored private var earlier = ""
    @ObservationIgnored private var partBegan = Date()
    /// Recognisers in a row that gave up at once.
    @ObservationIgnored private var strikes = 0
    /// When the microphone last gave anything at all.
    @ObservationIgnored private var lastAudio = Date()
    @ObservationIgnored private var changing: Task<Void, Never>?

    /// Words this person actually uses: their to-do names and calendar titles. Passed
    /// to the recogniser as `contextualStrings`, which biases it toward these phrases,
    /// so "Stats lecture" or a friend's name comes out right. Stays on the phone.
    @ObservationIgnored var vocabulary: [String] = []

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: .current)
    /// A new one each time the microphone opens. One that's kept remembers the microphone it met
    /// first, and connecting it to another kind (headphones, a car) stops the app: that's an
    /// exception Swift can't catch. Seen on Apple's forums, where the answer is the same
    /// (developer.apple.com/forums/thread/705706).
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var quiet: Task<Void, Never>?
    /// The iOS 26 engine while it's in use (typed `Any` so this class still builds for
    /// iOS 17; it's always a `ModernListener`).
    @ObservationIgnored private var modern: Any?
    @ObservationIgnored private var audioActive = false
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var routeObserver: NSObjectProtocol?
    @ObservationIgnored private var awayObserver: NSObjectProtocol?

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
        turn += 1
        let turn = turn
        transcript = ""
        earlier = ""
        strikes = 0
        isWaiting = false
        level = 0
        energy = 0
        state = .starting
        let allowed = await Self.permitted()
        guard isOn(turn) else { return }
        guard allowed else {
            state = .unavailable("Runa can't hear you yet. Turn on the microphone and speech recognition in Settings → Runa.")
            return
        }
        await listen(turn)
    }

    /// Still the same listen, and nobody called it off or tapped Done.
    private func isOn(_ turn: Int) -> Bool { turn == self.turn && isActive && state != .finishing }

    /// Opens a recogniser and the microphone into it: at the start, and again if the recogniser
    /// stops while you're still talking.
    private func listen(_ turn: Int) async {
        part += 1
        let part = part
        let hear: @Sendable (String?, Bool) -> Void = { [weak self] text, final in
            Task { @MainActor [weak self] in self?.received(text, final: final, part: part) }
        }
        do {
            if #available(iOS 26, *), SpeechTranscriber.isAvailable,
               let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current) {
                // Downloads the speech model the first time, shown as "Getting voice ready".
                let listener = try await ModernListener.make(locale: locale, vocabulary: vocabulary) { [weak self] fraction in
                    guard let self, self.isOn(turn), self.state != .listening else { return }
                    self.state = .preparing(fraction)
                }
                guard isOn(turn) else { await listener?.cancel(); return }
                guard let listener else { return failed("Voice isn't ready yet. Try again in a moment, or use the keyboard's mic.") }
                modern = listener
                try wakeMicrophone()
                try await listener.begin(update: hear)
                guard isOn(turn) else { await listener.cancel(); return }
            } else {
                guard isOn(turn) else { return }
                guard let recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
                    return failed("This iPhone can't listen in your language without sending your voice out, so Runa doesn't. Use the keyboard's mic instead.")
                }
                try wakeMicrophone()
                let request = SFSpeechAudioBufferRecognitionRequest()
                request.shouldReportPartialResults = true
                request.requiresOnDeviceRecognition = true
                request.addsPunctuation = true
                request.taskHint = .dictation
                request.contextualStrings = Array(vocabulary.prefix(100))
                self.request = request
                task = Self.recognize(with: recognizer, request: request, update: hear)
            }
            // Headphones that are just connecting can take a second to be there.
            for wait in [0, 150, 400, 1000] {
                try await Task.sleep(for: .milliseconds(wait))
                guard isOn(turn) else { return }
                do { try openMicrophone(); break } catch { if wait == 1000 { throw error } }
            }
            partBegan = Date()
            if state != .listening {
                state = .listening
                waitForPause()
            }
        } catch {
            guard isOn(turn) else { return }
            failed("Couldn't start listening: \(error.localizedDescription)")
        }
    }

    /// It can't go on. What you've said so far isn't lost.
    private func failed(_ why: String) {
        if !transcript.isEmpty { return deliver() }
        closeRecogniser()
        stopAudio()
        state = .unavailable(why)
    }

    /// Whatever it says after this is late, and doesn't count: being closed is itself an ending.
    private func closeRecogniser() {
        part += 1
        task?.cancel()
        task = nil
        if #available(iOS 26, *), let listener = modern as? ModernListener {
            Task { await listener.cancel() }
        }
        modern = nil
    }

    /// The recogniser ended without being asked to. You're still talking, so another one takes
    /// over, and the words so far stay. Until Dec 27 this was taken for the end of what you were
    /// saying, and the card came up in the middle of a sentence.
    private func hearOn() {
        strikes = Date().timeIntervalSince(partBegan) < 1.5 ? strikes + 1 : 0
        guard strikes < 3 else { return deliver() }
        earlier = transcript
        changing?.cancel()
        changing = nil
        closeRecogniser()
        closeMicrophone()
        request?.endAudio()
        request = nil
        let turn = turn
        Task { await listen(turn) }
    }

    /// Stop listening and hand over what was heard.
    func stop() {
        guard isActive, state != .finishing else { return }
        quiet?.cancel()
        changing?.cancel()
        changing = nil
        isWaiting = false
        if state != .listening {
            // Still getting ready: nothing was heard yet, so there's nothing to hand over.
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
        turn += 1
        sorting?.cancel()
        sorting = nil
        breath?.cancel()
        quiet?.cancel()
        changing?.cancel()
        changing = nil
        isWaiting = false
        closeRecogniser()
        stopAudio()
        transcript = ""
        state = .idle
    }

    func dismissNote() {
        if case .unavailable = state { state = .idle }
    }

    private func received(_ text: String?, final: Bool, part: Int) {
        guard part == self.part, state == .listening || state == .finishing else { return }
        if let text, !text.isEmpty {
            let whole = earlier.isEmpty ? text : earlier + " " + text.trimmingCharacters(in: .whitespaces)
            if whole != transcript {
                transcript = whole
                isWaiting = false
                speech.word(at: Date())
                listenForBreath()
            }
        }
        if final { state == .listening ? hearOn() : deliver() }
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

    /// Ready to record, and told when something else needs the sound.
    private func wakeMicrophone() throws {
        guard !audioActive else { return }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        audioActive = true
        observeAudioInterruptions()
    }

    /// The microphone, into whichever recogniser is in use.
    private func openMicrophone() throws {
        closeMicrophone()
        let engine = AVAudioEngine()
        let input = engine.inputNode
        // While a microphone is changing there can be none, or one that doesn't match itself yet.
        // Listening to it then is what stops the app, so it's asked first.
        let hardware = input.inputFormat(forBus: 0), format = input.outputFormat(forBus: 0)
        guard hardware.sampleRate > 0, format.channelCount > 0, format.sampleRate == hardware.sampleRate else { throw Self.noMicrophone }
        self.engine = engine
        let heard: @Sendable (Double) -> Void = { [weak self] level in
            Task { @MainActor [weak self] in
                self?.lastAudio = Date()
                self?.level = level
            }
        }
        if #available(iOS 26, *), let listener = modern as? ModernListener {
            Self.installTap(on: input, format: format, converting: listener.format, into: listener.input, level: heard)
        } else if let request {
            Self.installTap(on: input, format: format, feeding: request, level: heard)
        }
        engine.prepare()
        try engine.start()
        lastAudio = Date()
        routeObserver = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.carryOn() }
        }
    }

    private func closeMicrophone() {
        if let routeObserver { NotificationCenter.default.removeObserver(routeObserver); self.routeObserver = nil }
        guard let engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.engine = nil
    }

    private static let noMicrophone = NSError(domain: "Runa.Dictation", code: 1, userInfo: [NSLocalizedDescriptionKey: "Runa can't use this microphone."])

    /// The microphone changed: headphones, a car, or the phone settling on one just after it
    /// starts. The system stops the audio when that happens, and until Dec 23 Runa took it as the
    /// end of what you were saying. Now it carries on with the new one, which can take a moment
    /// to be there.
    private func carryOn() {
        // With no recogniser, another is on its way and brings the microphone with it (`hearOn`).
        guard state == .listening, changing == nil, modern != nil || request != nil else { return }
        // Something changed and the sound kept coming.
        if engine?.isRunning == true, Date().timeIntervalSince(lastAudio) < 1 { return }
        changing = Task { @MainActor [weak self] in
            for wait in [100, 400, 1000, 2000] {
                try? await Task.sleep(for: .milliseconds(wait))
                guard !Task.isCancelled, let self, self.state == .listening else { return }
                do {
                    try self.openMicrophone()
                    self.changing = nil
                    return
                } catch { continue }
            }
            guard !Task.isCancelled, let self else { return }
            self.changing = nil
            self.stop()
        }
    }

    /// Looks a few times a second for a pause, for a microphone that's gone quiet on its own, and
    /// for nobody being there (`SpeechPause`).
    private func waitForPause() {
        speech = SpeechPause(now: Date())
        quiet?.cancel()
        quiet = Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self, self.state == .listening else { return }
                let now = Date()
                if now.timeIntervalSince(self.lastAudio) > 2 { self.carryOn() }
                if self.speech.isOver(at: now) { return self.stop() }
                let waiting = !self.transcript.isEmpty && self.speech.isQuiet(at: now)
                if waiting != self.isWaiting { self.isWaiting = waiting }
            }
        }
    }

    private func deliver() {
        guard state == .finishing || state == .listening, sorting == nil else { return }
        breath?.cancel()
        quiet?.cancel()
        changing?.cancel()
        changing = nil
        isWaiting = false
        closeRecogniser()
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
            self.heard = Heard(text: found.text, things: found.things, list: found.list, changes: found.changes, fixed: found.changed(from: text), isOutside: found.isOutside, question: found.question)
        }
    }

    private func observeAudioInterruptions() {
        removeAudioObservers()
        let center = NotificationCenter.default
        interruptionObserver = center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let typeValue = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard typeValue == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor [weak self] in self?.calledAway() }
        }
        // Runa isn't allowed the microphone once you've left it.
        awayObserver = center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.calledAway() }
        }
    }

    /// A call, or another app. What you'd said so far is there when you're back.
    private func calledAway() {
        guard isActive, state != .finishing else { return }
        transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? cancel() : stop()
    }

    private func removeAudioObservers() {
        let center = NotificationCenter.default
        if let interruptionObserver { center.removeObserver(interruptionObserver); self.interruptionObserver = nil }
        if let awayObserver { center.removeObserver(awayObserver); self.awayObserver = nil }
    }

    private func stopAudio() {
        removeAudioObservers()
        closeMicrophone()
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

    nonisolated private static func installTap(on input: AVAudioInputNode, format: AVAudioFormat,
                                               feeding request: SFSpeechAudioBufferRecognitionRequest,
                                               level: @escaping @Sendable (Double) -> Void) {
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
            level(loudness(of: buffer))
        }
    }

    /// The microphone into the iOS 26 analyzer. It doesn't convert audio itself, so
    /// each buffer is converted to the format it asked for (usually 16 kHz mono).
    @available(iOS 26, *)
    nonisolated private static func installTap(on input: AVAudioInputNode, format source: AVAudioFormat, converting format: AVAudioFormat,
                                               into stream: AsyncStream<AnalyzerInput>.Continuation,
                                               level: @escaping @Sendable (Double) -> Void) {
        let made = Converting()
        input.installTap(onBus: 0, bufferSize: 1024, format: source) { buffer, _ in
            level(loudness(of: buffer))
            // For the sound that came, whatever was promised.
            guard buffer.format.sampleRate > 0, let converter = made.converter(from: buffer.format, to: format) else { return }
            let ratio = format.sampleRate / buffer.format.sampleRate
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

/// The converter for the sound that's coming in, made again if that changes (see `installTap`).
/// Only the microphone's own thread uses it.
private final class Converting: @unchecked Sendable {
    private var kept: AVAudioConverter?
    func converter(from source: AVAudioFormat, to format: AVAudioFormat) -> AVAudioConverter? {
        if let kept, kept.inputFormat == source { return kept }
        kept = AVAudioConverter(from: source, to: format)
        return kept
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
            var settled = "", pending = ""
            do {
                for try await result in results {
                    guard !Task.isCancelled else { return }
                    let text = String(result.text.characters)
                    if result.isFinal {
                        settled += text
                        pending = ""
                    } else {
                        pending = text
                    }
                    update(settled + pending, false)
                }
            } catch {
                guard !Task.isCancelled else { return }
            }
            guard !Task.isCancelled else { return }
            // If it broke off, the last words were still being worked out. They count too.
            update(settled + pending, true)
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
        await analyzer.cancelAndFinishNow()
    }
}

#if DEBUG && targetEnvironment(simulator)
// For the layout check (`-RunaOpen voice`, see DebugTour). In this file because the
// state it fakes is private(set).
extension Dictation {
    /// Listening without a microphone: a voice that rises and falls, and a list that
    /// arrives a piece at a time, so the voice animation can be seen in the simulator.
    /// Five seconds after the last words it hands over what was said, as Done does, so the card
    /// can be seen too.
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
                // Not before it's said everything: when the Mac froze as Runa opened, the time was
                // up before the first word (Dec 30).
                if t > lastWord + 3 + 2, transcript == words.joined() {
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
