import SwiftUI

/// The one line that says what just changed (`Receipt`), with Undo. It sits just above the
/// bar, on top of the page, so nothing moves when it comes and goes. It leaves by itself,
/// or with a flick down.
struct ReceiptBar: View {
    let model: RunaModel
    @State private var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            // Keeps its place when empty, so the bar can slide in and out of it.
            Color.clear.frame(height: 0)
            if let receipt = model.receipt {
                line(receipt)
                    .id(receipt.id)
                    .offset(y: max(0, drag))
                    .gesture(DragGesture(minimumDistance: 8)
                        .onChanged { drag = $0.translation.height }
                        .onEnded { value in
                            if value.translation.height > 20 { model.clearReceipt() }
                            withAnimation(.snappy(duration: 0.2)) { drag = 0 }
                        })
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal: .opacity.combined(with: .scale(scale: 0.96, anchor: .bottom))))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: model.receipt?.id)
        .onChange(of: model.receipt?.id) { _, id in
            drag = 0
            if id != nil, let text = model.receipt?.text { AccessibilityNotification.Announcement(text).post() }
        }
    }

    private func line(_ receipt: Receipt) -> some View {
        HStack(spacing: Space.xs) {
            Text(receipt.text)
                .font(Theme.sans(.subheadline, .medium))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.s)
            if let extra = receipt.extra {
                action(extra.title) { extra.act() }
            }
            if receipt.undo != nil {
                action("Undo") { model.undoReceipt() }
            }
        }
        .foregroundStyle(Theme.background)
        .padding(.leading, Space.l)
        .padding(.trailing, Space.xs)
        .frame(minHeight: Metrics.target + 4)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.text))
        .accessibilityElement(children: .contain)
    }

    private func action(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button {
            Haptic.soft.play()
            act()
        } label: {
            Text(title)
                .font(Theme.sans(.subheadline, .semibold))
                .lineLimit(1)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .fixedSize()
    }
}

/// Gives a little under the finger and springs back: the answer that a tap landed comes
/// before anything else on screen moves. `.plain` only dims.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Pressed(configuration: configuration)
    }

    private struct Pressed: View {
        let configuration: Configuration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let down = configuration.isPressed
            configuration.label
                .scaleEffect(down && !reduceMotion ? 0.96 : 1)
                .opacity(down ? 0.82 : 1)
                // Down at once, back with a little spring.
                .animation(down ? .easeOut(duration: 0.06) : .spring(response: 0.3, dampingFraction: 0.55), value: down)
                .onChange(of: down) { _, down in if down { Haptic.ready() } }
        }
    }
}

extension ButtonStyle where Self == PressStyle {
    static var press: PressStyle { PressStyle() }
}
