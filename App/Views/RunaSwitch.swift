import SwiftUI

/// Every switch in Runa. The system's knob is always white, so on a theme whose accent is white
/// or pale (Eclipse and Nightfall at night) a switch that was on was white on white. Here the
/// knob takes the colour of the words on a filled button once it's on, which `PaletteTests`
/// checks against the accent in every theme, by day and at night.
///
/// Off is the system's own look, so on and off also differ in how dark the track is and which
/// side the knob is on, and not by colour alone (WCAG 1.4.1).
struct RunaSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Space.m) {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
            Control(isOn: configuration.$isOn)
        }
        // One switch with its words as its name, the same as the system's.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
        }
    }

    private struct Control: View {
        @Binding var isOn: Bool
        @Environment(\.colorScheme) private var scheme
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            #if os(iOS)
            let mode = UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light)
            SystemSwitch(isOn: $isOn, isEnabled: isEnabled,
                         track: UIColor(Theme.accentFill).resolvedColor(with: mode),
                         knob: UIColor(Theme.onAccent).resolvedColor(with: mode))
                .fixedSize()
            #else
            Button { withAnimation(.snappy(duration: 0.2)) { isOn.toggle() } } label: {
                Capsule().fill(isOn ? Theme.accentFill : Theme.muted.opacity(0.35))
                    .frame(width: 36, height: 21)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle().fill(isOn ? Theme.onAccent : Theme.text).frame(width: 17, height: 17).padding(2)
                    }
                    .opacity(isEnabled ? 1 : 0.5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            #endif
        }
    }
}

#if os(iOS)
/// The system's switch, which SwiftUI has no way to give a knob colour. It keeps everything that
/// comes with it: sliding it, the tap you feel, and the On/Off Labels setting.
private struct SystemSwitch: UIViewRepresentable {
    @Binding var isOn: Bool
    let isEnabled: Bool
    let track: UIColor
    let knob: UIColor

    func makeUIView(context: Context) -> UISwitch {
        let view = UISwitch()
        view.isOn = isOn
        view.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        return view
    }

    func updateUIView(_ view: UISwitch, context: Context) {
        context.coordinator.isOn = $isOn
        if view.isOn != isOn { view.setOn(isOn, animated: view.window != nil) }
        view.isEnabled = isEnabled
        view.onTintColor = track
        view.thumbTintColor = isOn ? knob : nil
    }

    func makeCoordinator() -> Coordinator { Coordinator(isOn: $isOn) }

    @MainActor final class Coordinator: NSObject {
        var isOn: Binding<Bool>

        init(isOn: Binding<Bool>) { self.isOn = isOn }

        @objc func changed(_ view: UISwitch) {
            isOn.wrappedValue = view.isOn
            // Whoever's asked can say no (Reminders, without permission). Then it goes back.
            Task { @MainActor in
                if view.isOn != isOn.wrappedValue { view.setOn(isOn.wrappedValue, animated: true) }
            }
        }
    }
}
#endif
