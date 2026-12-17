#if os(iOS)
import ActivityKit
import Foundation

/// Owns the playback Live Activity (Dynamic Island + Lock Screen).
///
/// Started/updated from NowPlayingManager alongside the system Now
/// Playing info. State is deduplicated so the frequent elapsed-time
/// updates do not spam ActivityKit; only track or play/pause changes
/// are pushed.
// ActivityContent-based request/update/end APIs require iOS 16.2.
@available(iOS 16.2, *)
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private var activity: Activity<PlaybackActivityAttributes>?
    private var lastState: PlaybackActivityAttributes.ContentState?
    private var lastAlbum: String?

    private init() {}

    func update(title: String, artist: String, album: String, isPlaying: Bool) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = PlaybackActivityAttributes.ContentState(
            title: title,
            artist: artist,
            isPlaying: isPlaying
        )
        if state == lastState, album == lastAlbum, activity != nil {
            return
        }
        lastState = state
        lastAlbum = album

        // Adopt an activity left over from a previous app run instead
        // of stacking a second one; end any extras.
        if activity == nil {
            let existing = Activity<PlaybackActivityAttributes>.activities
            activity = existing.first
            for extra in existing.dropFirst() {
                Task { await extra.end(nil, dismissalPolicy: .immediate) }
            }
        }

        if let activity {
            // Album is part of the static attributes, so a new album
            // needs a fresh activity.
            if activity.attributes.album == album {
                Task {
                    await activity.update(
                        ActivityContent(state: state, staleDate: nil)
                    )
                }
                return
            }
            self.activity = nil
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }

        do {
            activity = try Activity.request(
                attributes: PlaybackActivityAttributes(album: album),
                content: ActivityContent(state: state, staleDate: nil),
                pushType: nil
            )
        } catch {
            // Live Activities can be disabled per-app in Settings;
            // playback itself must never fail because of this.
            activity = nil
        }
    }

    func end() {
        lastState = nil
        lastAlbum = nil
        let current = activity
        activity = nil
        Task {
            await current?.end(nil, dismissalPolicy: .immediate)
            for extra in Activity<PlaybackActivityAttributes>.activities {
                await extra.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
#endif
