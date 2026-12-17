#if os(iOS)
import AppIntents
import Foundation

/// Playback controls for the Live Activity (Dynamic Island expanded
/// region and Lock Screen), so suppressing the system Now Playing
/// island does not lose play/pause and skip buttons.
///
/// Shared between the app (CodaCore) and the HeartbeatWidgets
/// extension: this file is compiled into both targets (see
/// ios/project.yml). It must not reference app-only types such as
/// PlayerService, which the extension cannot link. LiveActivityIntent
/// `perform()` runs in the app process, so posting a notification is
/// enough — NowPlayingManager observes these and drives the player.
///
/// Interactive Live Activity buttons require iOS 17; below that the
/// activity is tap-to-open only.
extension Notification.Name {
    static let heartbeatTogglePlayPause =
        Notification.Name("heartbeat.control.togglePlayPause")
    static let heartbeatNextTrack =
        Notification.Name("heartbeat.control.nextTrack")
    static let heartbeatPreviousTrack =
        Notification.Name("heartbeat.control.previousTrack")
}

@available(iOS 17.0, *)
struct LiveActivityTogglePlayPauseIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "播放/暂停"

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .heartbeatTogglePlayPause, object: nil)
        return .result()
    }
}

@available(iOS 17.0, *)
struct LiveActivityNextTrackIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "下一首"

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .heartbeatNextTrack, object: nil)
        return .result()
    }
}

@available(iOS 17.0, *)
struct LiveActivityPreviousTrackIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "上一首"

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .heartbeatPreviousTrack, object: nil)
        return .result()
    }
}
#endif
