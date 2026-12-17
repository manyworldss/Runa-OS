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
@MainActor
final class ReadAloud {
    static let shared = ReadAloud()

    private let synthesizer = AVSpeechSynthesizer()
    /// The list waiting to be read, so it's said at most once.
    private var expected: UUID?

    /// A spoken list just arrived: read it when `say` is called for it.
    func expect(_ list: UUID) { expected = list }

    /// Says it if this list is still the one waiting. Later calls for it do nothing.
    func say(_ sentence: String, for list: UUID) {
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
        let utterance = AVSpeechUtterance(string: sentence)
        utterance.voice = AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
        // The voice and speed set in Settings > Accessibility > Spoken Content.
        utterance.prefersAssistiveTechnologySettings = true
        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.speak(utterance)
    }

    /// Stops speaking and forgets any list waiting to be read.
    func stop() {
        expected = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }
}
#endif
