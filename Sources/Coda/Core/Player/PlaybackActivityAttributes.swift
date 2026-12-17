#if os(iOS)
import ActivityKit
import Foundation

/// Live Activity attributes for the currently playing track.
///
/// Shared between the app (CodaCore) and the HeartbeatWidgets extension:
/// this file is compiled into both targets (see ios/project.yml).
/// The activity exists so the Dynamic Island / Lock Screen presence is
/// ours: tapping it opens `heartbeat://open` and returns to the app,
/// which the system Now Playing island does not reliably do in
/// re-signed builds.
@available(iOS 16.1, *)
struct PlaybackActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var isPlaying: Bool
        /// Current lyric line, NetEase-style: shown in the expanded
        /// island and on the Lock Screen card, with a fragment in the
        /// compact trailing slot. Nil when no synced lyric is
        /// available (or lock-screen lyrics are turned off) — the
        /// surfaces then show title/artist/album only.
        var lyric: String?
        /// Album cover as a tiny JPEG thumbnail. There is no App
        /// Group between the app and the widget extension (adding
        /// one risks the re-signing flow), so the cover rides inside
        /// the content state. ActivityKit caps attributes + state at
        /// ~4 KB and `Data` is base64 in the JSON payload, so the
        /// producer keeps this at or below ~2.3 KB raw; nil falls
        /// back to a waveform placeholder.
        var artwork: Data?
    }

    var album: String
}
#endif
