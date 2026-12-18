#if os(iOS)
import AVFoundation
import SwiftUI
import UIKit

/// Says what Runa heard, once, after you speak a list (`Readback`). Seeing and hearing
/// what was understood before anything is added is what makes voice feel trustworthy
/// rather than a gamble (Clark & Brennan, 1991; Luger & Sellen, 2016).
///
/// Quiet by design:
/// - The `.ambient` audio category, so the Ring/Silent switch silences it and it plays
///   over music instead of stopping it.
/// - With VoiceOver on, VoiceOver says it instead, in the voice and speed the person
///   chose, rather than two voices talking over each other.
/// - It stops the moment you tap the mic again, cancel, or add.
/// - Settings > Voice can turn it off (`RunaSettings.readBack`).
///
/// The voice (Dec 18; the owner: "is there a better voice? it's not great"): until now it
/// was whatever `AVSpeechSynthesisVoice(language:)` returns, which is the small, robotic
/// voice every iPhone ships with. iPhones can also have Enhanced and Premium voices,
/// downloaded once in the Settings app (Accessibility → Spoken Content → Voices), which
/// sound far more natural and still run on the phone. Runa now uses the best one
/// installed for your language, or the one you pick in Settings > Voice. Siri's own
/// voices aren't offered to apps. A cloud voice would sound better again but would send
/// what you said off the phone, which Runa doesn't do (owner, Dec 17: keep it local).
@MainActor
final class ReadAloud {
    /// A voice on this phone, for the picker in Settings.
    struct Voice: Identifiable, Equatable {
        let id: String
        let name: String
        /// "Premium", "Enhanced" or "" for the basic voice.
        let quality: String
        let british: Bool
        var label: String {
            let accent = british ? " (UK)" : ""
            return quality.isEmpty ? name + accent : "\(name)\(accent) · \(quality)"
        }
    }

    static let shared = ReadAloud()

    private let synthesizer = AVSpeechSynthesizer()
    /// The list waiting to be read, so it's said at most once.
    private var expected: UUID?

    /// A spoken list just arrived: read it when `say` is called for it.
    func expect(_ list: UUID) { expected = list }

    /// Says it if this list is still the one waiting. Later calls for it do nothing.
    func say(_ sentence: String, for list: UUID, voice: String = "") {
        guard expected == list, !sentence.isEmpty else { return }
        expected = nil
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: sentence)
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient)
            try session.setActive(true)
        } catch {
            return
        }
        speak(sentence, voice: voice)
    }

    /// A sample from Settings, so you can hear a voice before choosing it. Plays even
    /// with the silent switch on, since you asked for it.
    func preview(voice: String) {
        expected = nil
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, options: .duckOthers)
            try session.setActive(true)
        } catch {
            return
        }
        speak("Heard: essay due Friday, and groceries tomorrow.", voice: voice)
    }

    private func speak(_ sentence: String, voice: String) {
        let utterance = AVSpeechUtterance(string: sentence)
        utterance.voice = Self.voice(chosen: voice)
        // Runa's choice of voice, not Spoken Content's default, which is usually the
        // basic one. Speed stays the system's.
        utterance.prefersAssistiveTechnologySettings = false
        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.speak(utterance)
    }

    /// The voice to read with: the one chosen in Settings if it's still installed, else
    /// the best one for the phone's language.
    static func voice(chosen id: String) -> AVSpeechSynthesisVoice? {
        if !id.isEmpty, let picked = AVSpeechSynthesisVoice(identifier: id) { return picked }
        return ranked().first ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
    }

    /// Runa speaks British English when it has a British voice as good as any other
    /// (owner, Dec 18: "preferably a British one"). Apple's best are Jamie and Serena
    /// (Premium), downloaded once in the Settings app.
    static let preferredEnglish = "en-GB"

    /// Voices for the phone's language, best first: Premium, then Enhanced, then basic;
    /// within each, British first for English, then the phone's own region. Novelty
    /// voices (Bells, Bubbles…) and Personal Voice are left out.
    private static func ranked() -> [AVSpeechSynthesisVoice] {
        let code = AVSpeechSynthesisVoice.currentLanguageCode()
        let language = code.split(separator: "-").first.map(String.init) ?? code
        let favourite = language == "en" ? preferredEnglish : code
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { voice in
                voice.language.split(separator: "-").first.map(String.init) == language
                    && !voice.voiceTraits.contains(.isNoveltyVoice)
                    && !voice.voiceTraits.contains(.isPersonalVoice)
            }
            .sorted { a, b in
                if a.quality != b.quality { return a.quality.rawValue > b.quality.rawValue }
                if (a.language == favourite) != (b.language == favourite) { return a.language == favourite }
                if (a.language == code) != (b.language == code) { return a.language == code }
                return a.name < b.name
            }
    }

    /// The picker's list: the best dozen.
    static func voices() -> [Voice] {
        ranked().prefix(12).map { voice in
            let quality: String
            switch voice.quality {
            case .premium: quality = "Premium"
            case .enhanced: quality = "Enhanced"
            default: quality = ""
            }
            return Voice(id: voice.identifier, name: voice.name, quality: quality,
                         british: voice.language == preferredEnglish)
        }
    }

    /// Stops speaking and forgets any list waiting to be read.
    func stop() {
        expected = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }
}
#endif
