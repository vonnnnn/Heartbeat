import ActivityKit
import AppIntents
import SwiftUI
import UIKit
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

/// Playback Live Activity in the NetEase Cloud Music style:
/// compact island is round cover (leading) + lyric fragment /
/// waveform (trailing); the expanded island and the Lock Screen
/// card show cover, title/artist, the current lyric line and
/// playback controls. Every surface links to heartbeat://open so
/// tapping returns to the app.
@available(iOS 16.1, *)
struct PlaybackLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PlaybackActivityAttributes.self) { context in
            // Lock Screen / banner card
            HStack(spacing: 12) {
                CoverArtwork(data: context.state.artwork, side: 56, cornerRadius: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.title)
                        .font(.headline)
                        .lineLimit(1)
                    Text(context.state.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(context.state.lyric ?? context.attributes.album)
                        .font(.subheadline)
                        .foregroundStyle(
                            context.state.lyric == nil
                                ? Color.secondary : Color.pink
                        )
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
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
                    CoverArtwork(
                        data: context.state.artwork, side: 44, cornerRadius: 6
                    )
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
                    Image(
                        systemName: context.state.isPlaying
                            ? "waveform" : "pause.fill"
                    )
                    .foregroundStyle(.pink)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        if let lyric = context.state.lyric {
                            Text(lyric)
                                .font(.subheadline)
                                .foregroundStyle(.pink)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                        }
                        if #available(iOS 17.0, *) {
                            PlaybackControlButtons(
                                isPlaying: context.state.isPlaying
                            )
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            } compactLeading: {
                CoverArtwork(
                    data: context.state.artwork, side: 24, cornerRadius: 12
                )
            } compactTrailing: {
                if context.state.isPlaying, let lyric = context.state.lyric {
                    Text(lyric)
                        .font(.caption2)
                        .foregroundStyle(.pink)
                        .lineLimit(1)
                        .frame(maxWidth: 52, alignment: .leading)
                } else {
                    Image(
                        systemName: context.state.isPlaying
                            ? "waveform" : "pause.fill"
                    )
                    .foregroundStyle(.pink)
                }
            } minimal: {
                CoverArtwork(
                    data: context.state.artwork, side: 20, cornerRadius: 10
                )
            }
            .widgetURL(URL(string: "heartbeat://open"))
        }
    }
}

/// Album cover thumbnail carried in the content state, with a
/// waveform placeholder until it arrives (or if it never fits the
/// size budget).
@available(iOS 16.1, *)
struct CoverArtwork: View {
    let data: Data?
    let side: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color.pink.opacity(0.25)
                    Image(systemName: "waveform")
                        .foregroundStyle(.pink)
                        .font(.system(size: side * 0.45))
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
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
