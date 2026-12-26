#if os(iOS)
import SwiftUI

/// A runway's page: one big thing, how far off it is, and what gets you ready for it.
///
/// What it calls for comes first, already worked out, with a time for each: seeing the steps
/// is easier than thinking of them (recognition over recall; Nielsen, 1994). You cross out
/// what you don't want, and one tap adds the rest. After that it's the same to-dos as
/// everywhere else, in one place.
struct RunwayPage: View {
    @Bindable var model: RunaModel
    let runway: Runway
    @Environment(\.dismiss) private var dismiss
    /// Needs you've crossed out, by `EventNeed.id`. Settled when you add the rest.
    @State private var crossed: Set<String> = []
    @State private var text = ""
    @FocusState private var adding: Bool
    /// What's offered glides down to your steps when you add it, and back with Undo.
    @Namespace private var places
    /// It has come in, so from here on things only change places.
    @State private var settled = false

    var body: some View {
        let calendar = Calendar.current
        let state = model.current(runway)
        let drafts = state.missing.filter { !crossed.contains($0.id) }
        let smart = model.smartSteps(for: state)
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.xl) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text("Runway").font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.muted)
                        Text(state.runway.name)
                            .font(Theme.said(.title2))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(when(state.runway, calendar))
                            .font(Theme.aside())
                            .foregroundStyle(Theme.text.opacity(0.86))
                            .contentTransition(.numericText())
                    }
                    Spacer(minLength: Space.m)
                    Button("Done") { dismiss() }
                        .buttonStyle(.press)
                        .font(Theme.sans(.body, .semibold))
                        .foregroundStyle(Theme.accentText)
                }

                if !drafts.isEmpty || !smart.isEmpty { offer(state, drafts, smart, calendar) }

                VStack(alignment: .leading, spacing: 0) {
                    if state.isStarted {
                        Theme.label("Your steps").padding(.bottom, Space.xs)
                        FillRule(done: state.steps.filter(\.done).count, of: state.steps.count).frame(height: 0).zIndex(1)
                        ForEach(state.steps) { step in
                            TodoCard(model: model, todo: step, quiet: true)
                                .glides(step.name, in: places)
                                .hairlineAbove()
                                .transition(.landing)
                        }
                    }
                    field(empty: !state.isStarted && drafts.isEmpty && smart.isEmpty)
                }
            }
            .padding(.horizontal, Space.words)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.xxl)
            .animation(Motion.settle, value: state)
            .animation(Motion.settle, value: crossed)
            .animation(Motion.settle, value: smart)
        }
        .overlay(alignment: .bottom) { ReceiptBar(model: model).padding(Space.m) }
        .runaSurface()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        // A step's own page, over this one (`TodoPage` leaves it to the page on top).
        .sheet(item: $model.openTodo) { open in TodoEditor(model: model, todo: open.todo, focusName: open.renaming) }
        .task {
            model.lookAhead(for: runway)
            try? await Task.sleep(for: .milliseconds(700))
            settled = true
        }
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaOpen runway:start`: adds what's offered, as the tap would.
        .task {
            guard DebugTour.argument("runway") == "start" else { return }
            try? await Task.sleep(for: .seconds(3))
            let state = model.current(runway)
            model.start(state, extra: model.smartSteps(for: state))
        }
        #endif
    }

    /// "In 8 days · Sat, Jan 9 at 7 AM"
    private func when(_ runway: Runway, _ calendar: Calendar) -> String {
        let day = runway.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        let time = runway.start == calendar.startOfDay(for: runway.start) ? "" : " at \(Formats.time(runway.start, calendar: calendar))"
        return "\(runway.countdown(now: model.now, calendar: calendar).capitalizedFirst) · \(day)\(time)"
    }

    // MARK: What it calls for

    private func offer(_ state: RunaModel.RunwayNow, _ drafts: [RunaModel.RunwayNow.Draft], _ smart: [SmartStep], _ calendar: Calendar) -> some View {
        let count = drafts.count + smart.count
        return VStack(alignment: .leading, spacing: 0) {
            Theme.label(state.isStarted ? "You might need this too" : "To get ready").padding(.bottom, Space.xs)
            ForEach(Array(drafts.enumerated()), id: \.element.id) { index, draft in
                row(index, draft.need.name, draft.slot.map { PlanTap.when($0.start, now: model.now).capitalizedFirst } ?? "No free time for it yet", byModel: false) {
                    crossed.insert(draft.id)
                }
            }
            ForEach(Array(smart.enumerated()), id: \.element.id) { index, step in
                row(drafts.count + index, step.name, TodoLoad.duePhrase(step.by, now: model.now, calendar: calendar).capitalizedFirst, byModel: true) {
                    model.cross(step, from: state.runway)
                }
            }
            PillButton(title: count == 1 ? "Add it" : "Add all \(count)") {
                Motion.tap(count)
                model.start(state, without: crossed, extra: smart)
            }
            .padding(.top, Space.m)
        }
    }

    private func row(_ index: Int, _ name: String, _ detail: String, byModel: Bool, cross: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: Space.s) {
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: Space.xs) {
                    Text(name).font(Theme.sans(.body, .medium)).fixedSize(horizontal: false, vertical: true)
                    if byModel { ModelMark(explanation: "Gemini thought of this one. Runa checked it against your list.", source: .gemini) }
                }
                Text(detail).font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: Space.s)
            Button { Haptic.soft.play(); cross() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: Metrics.target, height: Metrics.target, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel("Leave out \(name)")
        }
        .padding(.vertical, Space.s)
        .glides(name, in: places)
        .hairlineAbove()
        .lands(index, when: !settled)
        .transition(.landing)
    }

    // MARK: Your own

    private func field(empty: Bool) -> some View {
        HStack(spacing: Space.s) {
            TextField(empty ? "What do you need to do first?" : "Add a step, like book a ride by Thursday", text: $text)
                .textFieldStyle(.plain)
                .font(Theme.sans(.body))
                .focused($adding)
                .submitLabel(.next)
                .onSubmit(add)
                .frame(minHeight: Metrics.target)
                .accessibilityLabel("Add a step")
            if !text.trimmingCharacters(in: .whitespaces).isEmpty {
                Button("Add", action: add)
                    .buttonStyle(.press)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(minWidth: Metrics.target, minHeight: Metrics.target, alignment: .trailing)
                    .contentShape(Rectangle())
            }
        }
        .hairlineAbove()
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
    }

    private func add() {
        let said = text
        text = ""
        guard !said.trimmingCharacters(in: .whitespaces).isEmpty else { adding = false; return }
        Haptic.firm.play()
        model.addStep(said, to: runway)
        // Its row says it was added.
        model.recentTodo = nil
        adding = true
    }
}

/// One runway as a line: what it is, how far off, and where you are with it. On Today for the
/// nearest one you've started, and on Week for all of them.
struct RunwayRow: View {
    let model: RunaModel
    let state: RunaModel.RunwayNow

    var body: some View {
        let runway = state.runway
        Button { Haptic.choice.play(); model.openRunway = OpenRunway(runway: runway) } label: {
            HStack(spacing: Space.m) {
                RunaIcon(glyph, size: 22)
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text("\(runway.name) \(runway.countdown(now: model.now, calendar: .current))")
                        .font(Theme.sans(.body, .medium))
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(.leading)
                    Text(state.isStarted ? Runway.status(state.steps) : state.missing.isEmpty ? "Nothing needed yet" : "\(state.missing.count) thing\(state.missing.count == 1 ? "" : "s") to get ready")
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.leading)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: Space.s)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.accentText)
            }
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var glyph: Glyph {
        switch state.runway.kind {
        case .trip: .pack
        case .wedding: .gift
        case .interview: .work
        case .own: .calendar
        }
    }
}

/// Week's "Coming up": the big things in the next two weeks or so.
struct ComingUp: View {
    let model: RunaModel

    var body: some View {
        let runways = model.runways
        if !runways.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: "Coming up", prominent: true)
                ForEach(runways) { state in RunwayRow(model: model, state: state).hairlineAbove() }
            }
            .padding(.horizontal, Space.inside)
            .padding(.top, Space.l)
            .padding(.bottom, Space.s)
            .dayBlock()
        }
    }
}
#endif
