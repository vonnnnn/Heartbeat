import ActivityKit
import SwiftUI
import WidgetKit

@main
struct HeartbeatWidgets: WidgetBundle {
    var body: some Widget {
        // Live Activities / Dynamic Island require iOS 16.1; the app
        // still deploys to iOS 16.0, so gate the widget here.
        if #available(iOS 16.1, *) {
            PlaybackLiveActivity()
        }
    }
}

/// Playback Live Activity: Dynamic Island (expanded / compact /
/// minimal) and Lock Screen. Every surface links to heartbeat://open
/// so tapping returns to the app.
@available(iOS 16.1, *)
struct PlaybackLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PlaybackActivityAttributes.self) { context in
            // Lock Screen / banner
            HStack(spacing: 12) {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .font(.title3)
                    .foregroundStyle(.pink)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.title)
                        .font(.headline)
                        .lineLimit(1)
                    Text(context.state.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.6))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "heartbeat://open"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .foregroundStyle(.pink)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.state.title)
                            .font(.headline)
                            .lineLimit(1)
                        Text(context.state.artist)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: "music.note")
                        .foregroundStyle(.pink)
                }
            } compactLeading: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(.pink)
            } compactTrailing: {
                Image(systemName: "music.note")
                    .foregroundStyle(.pink)
            } minimal: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(.pink)
            }
            .widgetURL(URL(string: "heartbeat://open"))
        }
    }
}
