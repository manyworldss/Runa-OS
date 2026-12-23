import SwiftUI

// Runa's own motion for setup (Dec 18; owner: an onboarding with "unique motion design
// and beautiful things that make them want to go through" it, that "looks like it belongs
// in the app"). Everything here is built from pieces the app already uses: the day
// drawn in, the sentence, the accent light, the day line with a dot for now. So setup
// teaches the app by showing it working, not by describing it (Carroll, 1990), and
// nothing in it looks like it came from somewhere else.
//
// Every effect has a Reduce Motion form: it appears with a short fade instead.

/// Words laid out like a paragraph, so each can move on its own.
struct FlowWords: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat = 2
    var centered = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(proposal.width ?? .infinity, subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        // Take the offered width, like a paragraph does, so centred rows centre on it.
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: offered ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(bounds.width, subviews) {
            var x = bounds.minX + (centered ? (bounds.width - row.width) / 2 : 0)
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(_ maxWidth: CGFloat, _ subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let last = rows.count - 1
            let width = rows[last].indices.isEmpty ? size.width : rows[last].width + spacing + size.width
            if width > maxWidth && !rows[last].indices.isEmpty {
                rows.append(Row(indices: [index], width: size.width, height: size.height))
            } else {
                rows[last].indices.append(index)
                rows[last].width = width
                rows[last].height = max(rows[last].height, size.height)
            }
        }
        return rows
    }
}

/// A sentence that comes into focus word by word: each word rises a little and
/// sharpens, the way the day's forecast settles. Runa's sentences are its voice, so
/// they're what moves. VoiceOver reads the whole sentence at once.
struct WordReveal: View {
    let text: String
    var font: Font
    var tracking: CGFloat = 0
    var spacing: CGFloat = 6
    var centered = false
    var delay: Double = 0
    var colour: Color? = nil
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let words = text.split(separator: " ").map(String.init)
        FlowWords(spacing: spacing, centered: centered) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                Text(word)
                    .font(font)
                    .tracking(tracking)
                    .foregroundStyle(colour ?? Theme.text)
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown || reduceMotion ? 0 : 8)
                    .blur(radius: shown || reduceMotion ? 0 : 5)
                    .animation(reduceMotion
                               ? .easeOut(duration: 0.25).delay(delay)
                               : .easeOut(duration: 0.55).delay(delay + Double(index) * 0.055),
                               value: shown)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
        .onAppear { shown = true }
        .id(text)
    }
}

/// Where you are in setup, drawn like Runa draws a day: a line, a tick per step, the
/// part behind you in the accent, and a dot for now that glides to the next step.
struct SetupLine: View {
    /// 1…count
    let step: Int
    let count: Int

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let gap = width / CGFloat(max(count - 1, 1))
            let now = gap * CGFloat(max(step - 1, 0))
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.muted.opacity(0.22)).frame(height: 2)
                Capsule().fill(Theme.accent).frame(width: now, height: 2)
                ForEach(0..<count, id: \.self) { index in
                    Circle()
                        .fill(index < step ? Theme.accent : Theme.muted.opacity(0.4))
                        .frame(width: 4, height: 4)
                        .offset(x: gap * CGFloat(index) - 2)
                }
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(Theme.background, lineWidth: 2))
                    .offset(x: now - 5)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(width: 96, height: 12)
        .animation(.spring(response: 0.55, dampingFraction: 0.82), value: step)
        .accessibilityElement()
        .accessibilityLabel("Step \(step) of \(count)")
    }
}

/// The accent light in setup: it rises once behind something as it appears, on a page
/// that doesn't scroll. (Today's light, which sat behind a scrolling page, is gone.)
struct SetupLight: View {
    var on: Bool
    var strength: Double = 0.22
    var center = UnitPoint(x: 0.5, y: 0.35)
    /// Where the light reaches nothing, as a fraction of the frame. 0.5 fades out inside
    /// the frame's edges, so no edge shows; a full-screen light can reach further.
    var reach: CGFloat = 0.5
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        // Off on the five themes' paper, where a soft patch of colour reads as a stain.
        let off = contrast == .increased || reduceTransparency || Theme.look.isAlmanac
        EllipticalGradient(
            colors: [Theme.accent.opacity(on && !off ? strength : 0), Theme.accent.opacity(0)],
            center: center,
            startRadiusFraction: 0,
            endRadiusFraction: reach
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .animation(.easeOut(duration: 1.6), value: on)
        .animation(.easeOut(duration: 1.0), value: strength)
    }
}

/// What Runa promises about your data, one line each, said plainly. Shown in setup
/// before the calendar is asked for, so the system prompt comes after the reason
/// (Apple's guidance: ask in context, and say why), and in Settings → How Runa works.
/// Each line is true of the code: the calendar is read through EventKit on the device,
/// what Runa stores syncs only through the person's own iCloud, the model is Apple's
/// on-device one, and there is no analytics, ads or account.
struct PrivacyPromises: View {
    /// In setup the lines arrive one by one; in Settings they're simply there.
    var staged = true
    var onAllShown: (() -> Void)? = nil
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static var device: String {
        #if os(iOS)
        "iPhone"
        #else
        "Mac"
        #endif
    }

    private var promises: [(icon: Glyph, title: String, text: String)] {
        [
            (Self.device == "iPhone" ? .phone : .laptop, "Read here, sent nowhere",
             "Runa reads your calendar on this \(Self.device) to see how full each day is. It doesn't send it anywhere."),
            (.cloud, "Synced only through your iCloud",
             "Your to-dos and answers sync through your own iCloud account. Runa's developer can't see them."),
            (.chip, "Thinks on the device",
             "Where your \(Self.device) has Apple Intelligence, Runa uses Apple's on-device model. No cloud AI."),
            (.hidden, "Looks nowhere else",
             "No email, no screen, no watching other apps. No account, no ads, no tracking."),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            ForEach(Array(promises.enumerated()), id: \.offset) { index, promise in
                let visible = !staged || index < shown
                HStack(alignment: .top, spacing: Space.m) {
                    RunaIcon(promise.icon, size: 26)
                        .foregroundStyle(Theme.accentText)
                        .scaleEffect(visible || reduceMotion ? 1 : 0.5)
                    VStack(alignment: .leading, spacing: Space.hair) {
                        Text(promise.title).font(Theme.sans(.body, .medium))
                        Text(promise.text)
                            .font(Theme.sans(.subheadline))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .opacity(visible ? 1 : 0)
                .offset(y: visible || reduceMotion ? 0 : 10)
                .accessibilityElement(children: .combine)
            }
        }
        .task {
            guard staged else { return }
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.25)) { shown = promises.count }
                onAllShown?()
                return
            }
            try? await Task.sleep(for: .milliseconds(900))
            for next in 1...promises.count {
                if Task.isCancelled { return }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { shown = next }
                try? await Task.sleep(for: .milliseconds(380))
            }
            onAllShown?()
        }
    }
}

/// The picture at the top of the privacy step: a few of your events drift in to the
/// device and stay there, then a lock settles on it.
struct PrivacyMark: View {
    var locked: Bool
    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let starts: [CGSize] = [CGSize(width: -74, height: -34), CGSize(width: 70, height: -48), CGSize(width: -8, height: -78)]

    var body: some View {
        ZStack {
            SetupLight(on: true, strength: 0.2, center: .center)
                .frame(width: 220, height: 160)
            ForEach(starts.indices, id: \.self) { index in
                Capsule()
                    .fill(Theme.accent.opacity(0.85))
                    .frame(width: 22, height: 7)
                    .offset(arrived || reduceMotion ? .zero : starts[index])
                    .scaleEffect(arrived ? 0.3 : 1)
                    .opacity(arrived ? 0 : 1)
                    .animation(.easeIn(duration: 0.7).delay(0.15 + Double(index) * 0.12), value: arrived)
            }
            Image(systemName: PrivacyPromises.device == "iPhone" ? "iphone" : "laptopcomputer")
                .font(.system(size: 46, weight: .ultraLight))
                .foregroundStyle(Theme.text)
            Image(systemName: "lock.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.accentFill))
                .overlay(Circle().strokeBorder(Theme.background, lineWidth: 2))
                .offset(x: 20, y: 22)
                .scaleEffect(locked ? 1 : 0.2)
                .opacity(locked ? 1 : 0)
                .animation(.spring(response: 0.45, dampingFraction: 0.6), value: locked)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 130)
        .accessibilityHidden(true)
        .onAppear { arrived = true }
    }
}
