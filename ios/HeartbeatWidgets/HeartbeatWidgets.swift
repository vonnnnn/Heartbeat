import ActivityKit
import AppIntents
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
                if #available(iOS 17.0, *) {
                    PlaybackControlButtons(isPlaying: context.state.isPlaying)
                }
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
                if #available(iOS 17.0, *) {
                    DynamicIslandExpandedRegion(.bottom) {
                        PlaybackControlButtons(isPlaying: context.state.isPlaying)
                            .frame(maxWidth: .infinity)
                    }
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

/// Previous / play-pause / next for the expanded island and the Lock
/// Screen activity. Interactive Live Activity buttons need iOS 17;
/// the intents run in the app process (see PlaybackControlIntents).
@available(iOS 17.0, *)
struct PlaybackControlButtons: View {
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 28) {
            Button(intent: PreviousTrackIntent()) {
                Image(systemName: "backward.fill")
            }
            Button(intent: TogglePlayPauseIntent()) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
            }
            Button(intent: NextTrackIntent()) {
                Image(systemName: "forward.fill")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}
