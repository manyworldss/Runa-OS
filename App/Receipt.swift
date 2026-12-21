import Foundation
#if os(iOS)
import UIKit
#endif

/// What just changed, in one line with Undo, in one place above the bar (Dec 21).
///
/// Until then every kind of change had its own note in its own spot, for 6 to 10 seconds:
/// seven of them, some pushing the page down as they came and went. The owner: "we don't
/// need to have the confirmations staying there for a long time. Get it out of the way."
/// Now a new one replaces the last, it says what changed and when ("Read chapter 4 · today
/// 5 PM"), and it leaves by itself. Undo stays the safety net instead of "are you sure?"
/// (Norman, 2013).
struct Receipt: Identifiable, Equatable {
    struct Extra {
        let title: String
        let act: @MainActor () -> Void
    }

    let id = UUID()
    let text: String
    /// One more thing you might want now ("Free up tomorrow 9 AM").
    var extra: Extra? = nil
    var undo: (@MainActor () -> Void)? = nil

    static func == (a: Receipt, b: Receipt) -> Bool { a.id == b.id }
}

extension RunaModel {
    /// Shows a receipt. `keep` sets whatever its Undo needs, after the last one's is let go.
    func say(_ text: String, extra: Receipt.Extra? = nil, keep: () -> Void = {}, undo: (@MainActor () -> Void)? = nil) {
        forgetRecent()
        keep()
        let shown = Receipt(text: text, extra: extra, undo: undo)
        receipt = shown
        receiptTimer?.cancel()
        receiptTimer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.receiptSeconds(extra: extra != nil)))
            guard !Task.isCancelled, let self, receipt?.id == shown.id else { return }
            clearReceipt()
        }
    }

    func clearReceipt() {
        receiptTimer?.cancel()
        receipt = nil
        forgetRecent()
    }

    /// Undo from the receipt: it goes at once, then the change is taken back.
    func undoReceipt() {
        let undo = receipt?.undo
        receiptTimer?.cancel()
        receipt = nil
        undo?()
        forgetRecent()
    }

    private func forgetRecent() {
        if recentTodo != nil { recentTodo = nil }
        if lastAnswer != nil { lastAnswer = nil }
        if recentBlock != nil { recentBlock = nil }
        if recentInsight != nil { recentInsight = nil }
        if recentQuestion != nil { recentQuestion = nil }
    }

    /// Long enough to read a line and reach Undo; longer when there's a second choice to
    /// read, and with VoiceOver, which has to speak it first (WCAG 2.2.1).
    private static func receiptSeconds(extra: Bool) -> Double {
        let seconds = extra ? 5.5 : 3.5
        #if os(iOS)
        return UIAccessibility.isVoiceOverRunning ? seconds * 3 : seconds
        #else
        return seconds
        #endif
    }

    /// "today 5 PM", "Thu 9:30 AM": when something landed, for a receipt.
    func whenText(_ start: Date) -> String {
        TodoLoad.dayText(start, now: now, calendar: .current) + " " + Formats.time(start, calendar: .current)
    }
}
