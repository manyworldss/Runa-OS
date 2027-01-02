#if os(iOS)
import SwiftUI

/// Everything that goes to Google, word for word, as it would go now.
struct WhatsSent: View {
    let model: RunaModel
    @Environment(\.dismiss) private var dismiss
    @State private var showingInstructions = false

    var body: some View {
        // Read once as it opens, so what you're reading doesn't change under you.
        let ask = model.outsideAsk
        // Before there's a key too: reading this is how you decide to put one in.
        let others = model.outside.helps ? examples : []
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
                Theme.label("To find what you might not have thought of")
                sent(ask.text)
                if ask.keptBack > 0 {
                    Text("\(ask.keptBack) \(ask.keptBack == 1 ? "thing" : "things") left out, like appointments and medicine.")
                        .font(Theme.sans(.subheadline, .medium))
                }
                ForEach(others, id: \.title) { example in
                    Theme.label(example.title)
                    sent(example.text)
                }
                Text("To leave an event out, hold it and tap Don't send to Gemini. With a paid key, Google says it keeps this for up to 55 days to check for misuse, and doesn't use it to improve its products.")
                    .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button(showingInstructions ? "Hide the instructions" : "Show the instructions sent with it") {
                    Haptic.choice.play()
                    withAnimation(.snappy) { showingInstructions.toggle() }
                }
                .buttonStyle(.press)
                .font(Theme.sans(.subheadline))
                .foregroundStyle(Theme.accentText)
                if showingInstructions {
                    Text([OutsideAsk.instructions, Opening.instructions, HeardAsk.instructions, RunwayAsk.instructions].joined(separator: "\n\n"))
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
        let voice = HeardAsk.make(said: "Whatever you say goes here", names: model.namesToSend, todos: model.todosToSend).map { [(title: "When you add something by voice", text: $0.text)] } ?? []
        let top = model.opening.map { [(title: "For the top of Today", text: $0.facts)] } ?? []
        return top + voice + model.runwayAsks.map { (title: "To get ready for \($0.runway.name)", text: $0.text) }
    }
}

/// The trial in Settings: one switch, your key, and what's sent.
struct OutsideSetting: View {
    let model: RunaModel
    @State private var key = ""
    @State private var couldntSave = false
    @State private var showingWhatsSent = false

    var body: some View {
        let trial = model.outside
        Toggle(isOn: Binding(get: { trial.helps }, set: { on in
            trial.helps = on
            if on { model.lookAhead() } else { model.smart.forget(); model.openingWords.forget() }
        })) {
            VStack(alignment: .leading, spacing: Space.hair) {
                Text("Let Gemini help as I go")
                // Turning it on is the yes, so everything it sends is in this sentence.
                Text("It brings up what you might not have thought of, says what matters now at the top of Today, works out what you mean when you talk to Runa, and thinks of what a trip needs. Google gets your open to-dos, the last two days and the next two weeks of your calendar, one-off events up to two months out, what you say to Runa, and what you're getting ready for. Medicine, and events you mark, stay on this phone.")
                    .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if trial.helps {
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
