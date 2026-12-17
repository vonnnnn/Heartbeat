#if os(iOS)
import ActivityKit
import Foundation

/// Owns the playback Live Activity (Dynamic Island + Lock Screen).
///
/// Started/updated from NowPlayingManager alongside the system Now
/// Playing info. State is deduplicated so the frequent elapsed-time
/// updates do not spam ActivityKit; only track, play/pause, cover or
/// lyric-line changes are pushed. Lyric-only changes are additionally
/// coalesced to at most one push per `lyricPushInterval`: lines
/// normally arrive seconds apart, but a fast passage must not burn
/// the ActivityKit update budget (the system throttles frequent
/// Live Activity updates and would start dropping them). The latest
/// line is never lost — a trailing flush delivers it.
// ActivityContent-based request/update/end APIs require iOS 16.2.
@available(iOS 16.2, *)
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    /// Minimum spacing between lyric-only pushes.
    private static let lyricPushInterval: TimeInterval = 1.2

    private var activity: Activity<PlaybackActivityAttributes>?
    private var lastState: PlaybackActivityAttributes.ContentState?
    private var lastAlbum: String?
    private var lastPushDate: Date?
    private var pendingState: PlaybackActivityAttributes.ContentState?
    private var pendingAlbum: String?
    private var flushTask: Task<Void, Never>?

    private init() {}

    func update(
        title: String,
        artist: String,
        album: String,
        isPlaying: Bool,
        lyric: String? = nil,
        artwork: Data? = nil,
        progressStart: Date? = nil,
        progressEnd: Date? = nil,
        pausedProgress: Double? = nil
    ) {
        guard SettingsManager.shared.dynamicIslandTapToOpenEnabled else {
            if activity != nil { end() }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = PlaybackActivityAttributes.ContentState(
            title: title,
            artist: artist,
            isPlaying: isPlaying,
            lyric: lyric,
            artwork: artwork,
            progressStart: progressStart,
            progressEnd: progressEnd,
            pausedProgress: pausedProgress
        )
        if state == lastState, album == lastAlbum, activity != nil {
            return
        }

        // Only the lyric line moved and the last push was very
        // recent: hold this state and flush it once the interval
        // has passed. Track / play-pause / cover changes always go
        // out immediately below.
        if var previous = lastState, album == lastAlbum, activity != nil,
           let lastPushDate {
            previous.lyric = state.lyric
            if previous == state {
                let wait = Self.lyricPushInterval
                    - Date().timeIntervalSince(lastPushDate)
                if wait > 0 {
                    pendingState = state
                    pendingAlbum = album
                    scheduleFlush(after: wait)
                    return
                }
            }
        }

        push(state: state, album: album)
    }

    private func scheduleFlush(after delay: TimeInterval) {
        guard flushTask == nil else { return }
        flushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard let self, !Task.isCancelled else { return }
            self.flushTask = nil
            guard let state = self.pendingState,
                  let album = self.pendingAlbum else { return }
            self.pendingState = nil
            self.pendingAlbum = nil
            if state != self.lastState || album != self.lastAlbum {
                self.push(state: state, album: album)
            }
        }
    }

    private func push(
        state: PlaybackActivityAttributes.ContentState,
        album: String
    ) {
        // An immediate push supersedes any coalesced lyric update.
        flushTask?.cancel()
        flushTask = nil
        pendingState = nil
        pendingAlbum = nil
        lastState = state
        lastAlbum = album
        lastPushDate = Date()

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
        flushTask?.cancel()
        flushTask = nil
        pendingState = nil
        pendingAlbum = nil
        lastState = nil
        lastAlbum = nil
        lastPushDate = nil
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
