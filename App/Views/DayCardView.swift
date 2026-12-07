import SwiftUI

/// The one card on Today. During the day it covers the rest of today; from your evening
/// hour it covers tomorrow. It suggests at most one thing, and every answer is recorded.
struct DayCardView: View {
    let model: RunaModel

    var body: some View {
        if let card = model.currentCard {
            CardBody(model: model, card: card)
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                Theme.label("Your day")
                if model.calendarService.wasDenied {
                    Text("Calendar access is off. Turn it on in Settings → Privacy & Security → Calendars.")
                        .font(Theme.sans(.callout)).foregroundStyle(.secondary)
                } else {
                    Text("Connect your calendar so Runa can see what's coming. It reads events on this device only.")
                        .font(Theme.sans(.callout)).foregroundStyle(.secondary)
                    PillButton(title: "Connect calendar") {
                        Task { await model.calendarService.requestAccess() }
                    }
                }
            }
            .cardFrame()
        }
    }
}

private struct CardBody: View {
    let model: RunaModel
    let card: DayCard

    var body: some View {
        let forecast = card.forecast
        let calendar = Calendar.current
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Theme.label("\(card.title) · \(forecast.level.rawValue)")
                Spacer()
                LoadDots(level: forecast.level)
            }
            Text(headline(forecast.level))
                .font(Theme.sans(.title2))
                .tracking(-0.3)
                .padding(.bottom, Space.xs)
            Text(forecast.detail(calendar: calendar) + privateNote(forecast.privateCount))
                .font(Theme.sans(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let suggestion = forecast.suggestion(calendar: calendar), !model.isAnswered(card) {
                Text(suggestion).fixedSize(horizontal: false, vertical: true)
            }
            Text(model.profile.note)
                .font(Theme.sans(.caption))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if model.isAnswered(card) {
                HStack {
                    Text(model.lastAnswer?.focusEventID != nil ? "Added to your calendar." : "Got it. Runa learns from every answer.")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                    Spacer()
                    if model.lastAnswer?.cardKey == card.key {
                        Button("Undo") { Haptic.soft.play(); model.undoLastAnswer() }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.caption, .medium))
                            .foregroundStyle(Theme.accent)
                    }
                }
            } else if forecast.suggestedBlock != nil {
                HStack {
                    Button("Not now") { Haptic.soft.play(); model.respond(to: card, with: "notNow") }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                    Spacer()
                    PillButton(title: "Block it") { Haptic.success.play(); model.protectBlock(for: card) }
                }
            } else {
                HStack {
                    Button("Not useful") { Haptic.soft.play(); model.respond(to: card, with: "notUseful") }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                    Spacer()
                    PillButton(title: "Useful") { Haptic.success.play(); model.respond(to: card, with: "useful") }
                }
            }
        }
        .cardFrame()
    }

    private func privateNote(_ count: Int) -> String {
        switch count {
        case 0: return ""
        case 1: return " Includes 1 private appointment."
        default: return " Includes \(count) private appointments."
        }
    }

    /// Calm wording on purpose: the card describes the day, it doesn't sound an alarm.
    private func headline(_ level: LoadLevel) -> String {
        switch level {
        case .light: return "Light. Plenty of open time."
        case .steady: return "Steady. Some room, not much slack."
        case .heavy: return "Heavy. Little open time."
        }
    }
}

/// Three dots, filled up to the day's level: readable at a glance without reading words.
struct LoadDots: View {
    let level: LoadLevel

    var body: some View {
        let filled = (LoadLevel.allCases.firstIndex(of: level) ?? 0) + 1
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(index < filled ? Theme.accent : Color.secondary.opacity(0.25))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityLabel("Load: \(level.rawValue)")
    }
}

struct PillButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, Metrics.chipPadding * 1.5)
                .padding(.vertical, Metrics.chipPadding * 0.75)
                .chromeGlass(tint: Theme.accent, fallback: Theme.accent)
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// A matte surface, lifted just slightly off the background, with a hairline edge.
    /// Generous padding: premium reads as room, not ornament.
    func cardFrame() -> some View {
        padding(Space.l + Space.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.primary.opacity(0.035)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

/// What the card looks like, shown before asking for calendar access, so people see
/// what they get before deciding (ask at the moment of value, with the reason).
/// Clearly marked as an example; nothing in it is real.
struct SampleCardView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Theme.label("Example · Tomorrow · steady")
                Spacer()
                LoadDots(level: .steady)
            }
            Text("Steady. Some room, not much slack.").font(Theme.sans(.title2)).tracking(-0.3)
            Text("5h 30m booked of 15h awake (37%). Longest free stretch: 2h from 14:00. 2 back-to-back, so little time to reset.")
                .font(Theme.sans(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Protect 14:00–16:00 for focused work?")
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardFrame()
        .opacity(0.85)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Example card: tomorrow is steady, 5 and a half hours booked, with a suggested focus block from 2 to 4 PM.")
    }
}
