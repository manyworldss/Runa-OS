#if os(iOS)
import SwiftUI

/// The trial's question on Today: ask, and answer what comes back. Laid out like Worth
/// knowing, since it's the same kind of thing from somewhere else, and it says where.
struct OutsideCard: View {
    let model: RunaModel
    @State private var showingWhatsSent = false

    var body: some View {
        let trial = model.outside
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "What am I forgetting?", trailing: "Gemini")
            content(shown(trial.state))
                .transition(.opacity)
        }
        .animation(.snappy, value: trial.state)
        .cardFrame()
        .sheet(isPresented: $showingWhatsSent) {
            WhatsSent(model: model) {
                trial.agree()
                showingWhatsSent = false
                model.askOutside()
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaOpen outside:list|ask|add`: what a tap would do.
        .task {
            guard let step = DebugTour.argument("outside") else { return }
            try? await Task.sleep(for: .seconds(3))
            if step == "list" { showingWhatsSent = true; return }
            model.askOutside()
            guard step == "add" else { return }
            try? await Task.sleep(for: .seconds(4))
            if case .answered(let ideas, _) = trial.state, let first = ideas.first { model.accept(first) }
        }
        #endif
    }

    /// Yesterday's answer is about yesterday.
    private func shown(_ state: OutsideTrial.State) -> OutsideTrial.State {
        if case .answered(_, let at) = state, !Calendar.current.isDate(at, inSameDayAs: model.now) { return .idle }
        return state
    }

    @ViewBuilder private func content(_ state: OutsideTrial.State) -> some View {
        switch state {
        case .idle:
            row { ask("Ask") }
        case .asking:
            row {
                HStack(spacing: Space.s) {
                    ProgressView().controlSize(.small)
                    Text("Asking").foregroundStyle(Theme.muted)
                }
                .frame(minHeight: Metrics.target)
                .accessibilityElement(children: .combine)
            }
        case .failed(let words):
            row {
                Text(words).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                ask("Try again")
            }
        case .answered(let ideas, _):
            if ideas.isEmpty {
                // Where it looked, not "you're all set": nothing from a helper is heard as
                // "you're fine" (Parasuraman & Manzey, 2010).
                row {
                    Text("Nothing else in the next two weeks of your calendar.")
                        .foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                    ask("Ask again")
                }
            }
            ForEach(ideas) { idea in
                row {
                    Text(idea.name).font(Theme.sans(.body, .medium)).fixedSize(horizontal: false, vertical: true)
                    Text("For “\(idea.event)” · \(TodoLoad.duePhrase(idea.by, now: model.now, calendar: .current))")
                        .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: Space.m) {
                        PillButton(title: "Add") { Haptic.success.play(); model.accept(idea) }
                        QuietPillButton(title: "Skip") { Haptic.soft.play(); model.skip(idea) }
                            .accessibilityHint("Won't come up again for this event.")
                    }
                    .padding(.top, Space.xs)
                }
            }
        }
    }

    private func row(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.s) { content() }
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
    }

    private func ask(_ title: String) -> some View {
        HStack(spacing: Space.m) {
            PillButton(title: title) {
                Haptic.choice.play()
                // The first time, you see all of it before any of it goes.
                if model.outside.hasSeenWhatsSent { model.askOutside() } else { showingWhatsSent = true }
            }
            QuietPillButton(title: "See what's sent") { Haptic.choice.play(); showingWhatsSent = true }
        }
    }
}

/// Everything that goes to Google, word for word, before it goes.
struct WhatsSent: View {
    let model: RunaModel
    /// Sends it. Nil in Settings, where there's nothing to send.
    var send: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var showingInstructions = false

    var body: some View {
        // Read once as it opens, so what you're reading doesn't change under you.
        let ask = model.outsideAsk
        // Before there's a key too: reading this is how you decide to put one in.
        let byItself = send == nil && model.outside.helps ? examples : []
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(alignment: .firstTextBaseline) {
                    Text("What's sent to Google").font(Theme.said(.title2)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Close") { dismiss() }
                        .buttonStyle(.press)
                        .font(Theme.sans(.body, .semibold))
                        .foregroundStyle(Theme.accentText)
                }
                if byItself.isEmpty || model.outside.isOn {
                    if !byItself.isEmpty { Theme.label("When you ask what you're forgetting") }
                    sent(ask.text)
                    if ask.keptBack > 0 {
                        Text("\(ask.keptBack) \(ask.keptBack == 1 ? "thing" : "things") left out, like appointments and medicine.")
                            .font(Theme.sans(.subheadline, .medium))
                    }
                }
                ForEach(byItself, id: \.title) { example in
                    Theme.label(example.title)
                    sent(example.text)
                }
                Text("To leave an event out, hold it and tap Don't send to Gemini. With a paid key, Google says it keeps this for up to 55 days to check for misuse, and doesn't use it to improve its products.")
                    .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let send {
                    PillButton(title: "Send and ask") { Haptic.choice.play(); send() }
                }
                Button(showingInstructions ? "Hide the instructions" : "Show the instructions sent with it") {
                    Haptic.choice.play()
                    withAnimation(.snappy) { showingInstructions.toggle() }
                }
                .buttonStyle(.press)
                .font(Theme.sans(.subheadline))
                .foregroundStyle(Theme.accentText)
                if showingInstructions {
                    Text(([OutsideAsk.instructions] + (byItself.isEmpty ? [] : [Opening.instructions, HeardAsk.instructions, RunwayAsk.instructions])).joined(separator: "\n\n"))
                        .font(Theme.sans(.footnote)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Space.words)
        }
        .runaSurface()
    }

    private func sent(_ text: String) -> some View {
        Text(text)
            .font(Theme.sans(.subheadline))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardFrame()
    }

    /// What goes by itself, as it would go now.
    private var examples: [(title: String, text: String)] {
        let voice = HeardAsk.make(said: "Whatever you say goes here", names: model.namesToSend).map { [(title: "When you add something by voice", text: $0.text)] } ?? []
        let top = model.opening.map { [(title: "For the top of Today", text: $0.facts)] } ?? []
        return top + voice + model.runwayAsks.map { (title: "To get ready for \($0.runway.name)", text: $0.text) }
    }
}

/// The trial in Settings: two switches, your key, and what's sent.
struct OutsideSetting: View {
    let model: RunaModel
    @State private var key = ""
    @State private var couldntSave = false
    @State private var showingWhatsSent = false

    var body: some View {
        @Bindable var trial = model.outside
        Toggle(isOn: $trial.isOn) {
            VStack(alignment: .leading, spacing: Space.hair) {
                Text("Ask Gemini what I'm forgetting")
                Text("Adds the question to Today. Only when you tap Ask.")
                    .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        Toggle(isOn: Binding(get: { trial.helps }, set: { on in
            trial.helps = on
            if on { model.lookAhead() } else { model.smart.forget(); model.openingWords.forget() }
        })) {
            VStack(alignment: .leading, spacing: Space.hair) {
                Text("Let Gemini help as I go")
                // Turning it on is the yes, so everything it sends is in this sentence.
                Text("It says what matters now at the top of Today, works out what you mean when you talk to Runa, and thinks of what a trip needs. Google gets your open to-dos, the next week of your calendar, what you say to Runa, and what you're getting ready for. Medicine, and events you mark, stay on this phone.")
                    .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if trial.isOn || trial.helps {
            if let trouble = trial.trouble {
                Text(trouble).font(Theme.sans(.caption)).foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if trial.hasKey {
                HStack {
                    Text("Your key is on this phone")
                    Spacer()
                    Button("Remove") { Haptic.soft.play(); trial.removeKey() }
                        .buttonStyle(.press)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.accentText)
                }
            } else {
                VStack(alignment: .leading, spacing: Space.s) {
                    HStack(spacing: Space.s) {
                        SecureField("Your Gemini key", text: $key)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit(save)
                            .frame(minHeight: Metrics.target)
                        Button("Save", action: save)
                            .buttonStyle(.press)
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.accentText)
                            .disabled(key.isEmpty)
                    }
                    Text(couldntSave ? "This phone wouldn't keep the key. Try again."
                         : "Use a key with billing turned on. With a free one, Google can use what you send to improve its products.")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button("See what's sent") { Haptic.choice.play(); showingWhatsSent = true }
                .buttonStyle(.press)
                .font(Theme.sans(.subheadline))
                .foregroundStyle(Theme.accentText)
                .sheet(isPresented: $showingWhatsSent) { WhatsSent(model: model) }
        }
    }

    private func save() {
        guard !key.isEmpty else { return }
        couldntSave = !model.outside.save(key: key)
        if !couldntSave { key = ""; Haptic.success.play(); model.lookAhead() }
    }
}
#endif
