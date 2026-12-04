import ActivityKit
import SwiftUI
import WidgetKit

@main
struct WrkWidgetBundle: WidgetBundle {
    var body: some Widget {
        RestLiveActivity()
    }
}

struct RestLiveActivity: Widget {
    static func accent(_ context: ActivityViewContext<RestActivityAttributes>) -> Color {
        (AccentChoice(rawValue: context.attributes.accent) ?? .volt).color
    }

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            RestLockScreenView(context: context, accent: Self.accent(context))
                .activityBackgroundTint(Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let range = context.state.startDate...max(context.state.startDate, context.state.endDate)
            let accent = Self.accent(context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Rest", systemImage: "timer")
                        .font(.headline)
                        .foregroundStyle(accent)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: range, countsDown: true)
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 96, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(context.attributes.exerciseName).font(.headline)
                            Spacer()
                            Text(context.state.nextSet).font(.subheadline).foregroundStyle(.secondary)
                        }
                        ProgressView(timerInterval: range, countsDown: true) {
                            EmptyView()
                        } currentValueLabel: {
                            EmptyView()
                        }
                        .tint(accent)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(accent)
            } compactTrailing: {
                Text(timerInterval: range, countsDown: true)
                    .monospacedDigit()
                    .frame(maxWidth: 46)
                    .foregroundStyle(accent)
            } minimal: {
                ProgressView(timerInterval: range, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    Image(systemName: "timer")
                }
                .progressViewStyle(.circular)
                .tint(accent)
            }
            .keylineTint(accent)
        }
    }
}

private struct RestLockScreenView: View {
    let context: ActivityViewContext<RestActivityAttributes>
    let accent: Color

    var body: some View {
        let range = context.state.startDate...max(context.state.startDate, context.state.endDate)
        HStack(spacing: 16) {
            ProgressView(timerInterval: range, countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                Image(systemName: "figure.strengthtraining.traditional")
                    .foregroundStyle(accent)
            }
            .progressViewStyle(.circular)
            .tint(accent)
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 2) {
                Text("Rest").font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
                Text(context.attributes.exerciseName).font(.headline).lineLimit(1)
                Text("Next: \(context.state.nextSet)").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(timerInterval: range, countsDown: true)
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 120, alignment: .trailing)
        }
        .padding(16)
    }
}
