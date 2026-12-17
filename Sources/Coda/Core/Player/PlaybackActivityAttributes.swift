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
    }

    var album: String
}
#endif
