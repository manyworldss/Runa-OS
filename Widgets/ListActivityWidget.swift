import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Your list on the Lock Screen and in the Dynamic Island: what's left, each with a circle to
/// tick. A tap anywhere else opens it in Runa.
struct ListActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ListActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                ListActivityHeader(state: context.state)
                ListActivityRows(todoID: context.attributes.todoID, state: context.state)
            }
            .padding(16)
            .activityBackgroundTint(WidgetPalette.background)
            .activitySystemActionForegroundColor(WidgetPalette.text)
            .widgetURL(ListActivityAttributes.link(context.attributes.todoID))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        ListActivityHeader(state: context.state, onBlack: true)
                        ListActivityRows(todoID: context.attributes.todoID, state: context.state, onBlack: true)
                    }
                    .padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: "checklist")
            } compactTrailing: {
                Text("\(context.state.left) left").font(WidgetType.sans(13, medium: true))
            } minimal: {
                Text("\(context.state.left)").font(WidgetType.sans(13, medium: true))
            }
            .widgetURL(ListActivityAttributes.link(context.attributes.todoID))
        }
    }
}

private struct ListActivityHeader: View {
    let state: ListActivityAttributes.ContentState
    /// The Dynamic Island is black in every theme.
    var onBlack = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(state.name).font(WidgetType.sans(15, medium: true))
                .foregroundStyle(onBlack ? .white : WidgetPalette.text)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(state.left == state.total ? "\(state.left) to get" : "\(state.left) of \(state.total) left")
                .font(WidgetType.sans(13))
                .foregroundStyle(onBlack ? .white.opacity(0.7) : WidgetPalette.muted)
                .contentTransition(.numericText())
                .fixedSize()
        }
    }
}

/// A circle that fills the moment you touch it. iOS shows a toggle's new state at once and runs
/// what it does after, so the Lock Screen answers your thumb before Runa has woken up.
private struct TickStyle: ToggleStyle {
    let onBlack: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            Image(systemName: configuration.isOn ? "circle.inset.filled" : "circle")
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(configuration.isOn ? (onBlack ? .white : WidgetPalette.text) : (onBlack ? .white.opacity(0.7) : WidgetPalette.muted))
                .contentTransition(.symbolEffect(.replace))
            configuration.label
                .strikethrough(configuration.isOn)
                .foregroundStyle((onBlack ? .white : WidgetPalette.text).opacity(configuration.isOn ? 0.5 : 1))
        }
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct ListActivityRows: View {
    let todoID: String
    let state: ListActivityAttributes.ContentState
    var onBlack = false

    var body: some View {
        let more = state.left - state.rows.count
        VStack(alignment: .leading, spacing: 0) {
            LazyVGrid(columns: state.rows.count > 3 ? [GridItem(.flexible(), spacing: 12), GridItem(.flexible())] : [GridItem(.flexible())], alignment: .leading, spacing: 0) {
                ForEach(state.rows) { row in
                    Toggle(isOn: false, intent: TickListItem(todoID: todoID, itemID: row.id)) {
                        Text(row.name).font(WidgetType.sans(15)).lineLimit(1)
                    }
                    .toggleStyle(TickStyle(onBlack: onBlack))
                    .accessibilityLabel("Tick off \(row.name)")
                    .transition(.opacity)
                }
            }
            if more > 0 {
                Text("and \(more) more").font(WidgetType.sans(12))
                    .foregroundStyle(onBlack ? .white.opacity(0.7) : WidgetPalette.muted)
            }
        }
    }
}
