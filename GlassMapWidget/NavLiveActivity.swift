import WidgetKit
import SwiftUI
import ActivityKit

private let accent = Color(red: 0.55, green: 0.80, blue: 1.00)

struct NavLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NavigationAttributes.self) { context in
            // Lock Screen and banner
            HStack(spacing: 12) {
                Image(systemName: "location.north.fill")
                    .font(.title2)
                    .foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.instruction)
                        .font(.headline)
                        .lineLimit(1)
                    Text("\(context.state.minutesLeft) min · \(String(format: "%.1f km", context.state.remainingKm))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(context.state.arrival, style: .time)
                    .font(.headline)
                    .foregroundStyle(accent)
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.6))
            .activitySystemActionForegroundColor(accent)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "location.north.fill")
                        .foregroundStyle(accent)
                        .font(.title2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.arrival, style: .time)
                        .foregroundStyle(accent)
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.instruction)
                        .font(.subheadline.bold())
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text("\(context.state.minutesLeft) min")
                        Spacer()
                        Text(String(format: "%.1f km", context.state.remainingKm))
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "location.north.fill")
                    .foregroundStyle(accent)
            } compactTrailing: {
                Text("\(context.state.minutesLeft)m")
                    .foregroundStyle(accent)
                    .font(.caption.bold())
            } minimal: {
                Image(systemName: "location.north.fill")
                    .foregroundStyle(accent)
            }
        }
    }
}
