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
            // Lock Screen / banner card, NetEase immersive style:
            // the cover fills the whole card (blurred, under a
            // dark gradient), with cover + title/artist/lyric,
            // progress and controls along the bottom. This is as
            // close to the system fullscreen artwork as a Live
            // Activity gets — the true fullscreen cover needs
            // nowPlayingInfo, which the tap-to-open setting
            // withholds.
            ZStack(alignment: .bottomLeading) {
                LockScreenCoverBackground(data: context.state.artwork)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        CoverArtwork(
                            data: context.state.artwork,
                            side: 64,
                            cornerRadius: 8
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(context.state.title)
                                .font(.headline)
                                .lineLimit(1)
                            Text(context.state.artist)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(1)
                            Text(
                                context.state.lyric
                                    ?? context.attributes.album
                            )
                            .font(.subheadline)
                            .foregroundStyle(
                                context.state.lyric == nil
                                    ? Color.white.opacity(0.6) : Color.pink
                            )
                            .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    LockScreenProgress(state: context.state)
                    if #available(iOS 17.0, *) {
                        PlaybackControlButtons(
                            isPlaying: context.state.isPlaying
                        )
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(14)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.45), radius: 4, y: 1)
            }
            .frame(height: 176)
            .activityBackgroundTint(Color.black)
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
                    // Extracted into its own view: the
                    // DynamicIslandExpandedContentBuilder rejects
                    // control flow (if let / if #available) inline.
                    ExpandedIslandBottom(state: context.state)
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

/// Expanded island bottom region: lyric line + controls.
@available(iOS 16.1, *)
struct ExpandedIslandBottom: View {
    let state: PlaybackActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 8) {
            if let lyric = state.lyric {
                Text(lyric)
                    .font(.subheadline)
                    .foregroundStyle(.pink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
            if #available(iOS 17.0, *) {
                PlaybackControlButtons(isPlaying: state.isPlaying)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

/// Full-bleed cover background for the Lock Screen card: the
/// thumbnail is far too small to show sharp at card size, so it
/// is blurred and darkened under a bottom gradient — the
/// NetEase immersive look, and the blur hides the softness.
@available(iOS 16.1, *)
struct LockScreenCoverBackground: View {
    let data: Data?

    var body: some View {
        ZStack {
            Color.black
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(1.25)
                    .blur(radius: 22)
            } else {
                LinearGradient(
                    colors: [.pink.opacity(0.45), .black],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            LinearGradient(
                colors: [
                    .black.opacity(0.15),
                    .black.opacity(0.45),
                    .black.opacity(0.78),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipped()
    }
}

/// NetEase-style progress row for the Lock Screen card: elapsed
/// time, bar, remaining time. While playing the bar and times
/// are timer-driven from the anchor dates, so they advance
/// without ActivityKit updates; paused shows a static bar.
@available(iOS 16.1, *)
struct LockScreenProgress: View {
    let state: PlaybackActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            if state.isPlaying,
               let start = state.progressStart,
               let end = state.progressEnd, end > start {
                Text(start, style: .timer)
                ProgressView(
                    timerInterval: start...end,
                    countsDown: false
                ) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                Text(end, style: .timer)
            } else {
                ProgressView(value: state.pausedProgress ?? 0)
            }
        }
        .font(.caption2.monospacedDigit())
        .foregroundStyle(.white.opacity(0.85))
        .tint(.white)
        .frame(height: 14)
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
            Button(intent: LiveActivityPreviousTrackIntent()) {
                Image(systemName: "backward.fill")
            }
            Button(intent: LiveActivityTogglePlayPauseIntent()) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
            }
            Button(intent: LiveActivityNextTrackIntent()) {
                Image(systemName: "forward.fill")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}
