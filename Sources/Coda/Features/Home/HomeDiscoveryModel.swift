import Foundation
import Combine

@MainActor
final class HomeDiscoveryModel: ObservableObject {
    static let shared = HomeDiscoveryModel()
    typealias Content = HomeDiscoveryContent
    typealias Slot = HomeDiscoverySlot

    @Published private(set) var contents: [Slot: Content] = [:]
    /// Which platform each aggregated playlist came from, for tap-to-switch.
    @Published private(set) var playlistProviders: [Int: MusicProvider] = [:]
    @Published private(set) var failedSlots: Set<Slot> = []
    @Published private(set) var isLoading = false
    @Published private(set) var loadingSlots = Set(Slot.allCases)
    private var authentication: String?
    private var request: UUID?
    private var fetchedAt: Date?
    struct Aggregated {
        var contents: [Slot: Content] = [:]
        var playlistProviders: [Int: MusicProvider] = [:]
    }
    private let fetchHome: (Bool) async throws -> Aggregated
    private let fetchPlaylists: (Bool) async throws -> [PlaylistSummary]
    private let availableSlots: () -> [Slot]
    private let fetchSongs: (Int) async throws -> [Track]

    init(fetchHome: @escaping (Bool) async throws -> Aggregated = { try await HomeDiscoveryModel.fetchAggregated(refresh: $0) },
         fetchPlaylists: @escaping (Bool) async throws -> [PlaylistSummary] = { loggedIn in
             async let general = NeteaseAPI.personalizedPlaylists(limit: 30)
             let daily = loggedIn ? try? await NeteaseAPI.recommendResource() : nil
             let common = try? await general
             guard daily != nil || common != nil else { throw URLError(.cannotLoadFromNetwork) }
             var seen = Set<Int>()
             return ((daily ?? []) + (common ?? [])).filter { seen.insert($0.id).inserted }
         },
         fetchSongs: @escaping (Int) async throws -> [Track] = { try await NeteaseAPI.homeTopSongs(areaID: $0) },
         availableSlots: @escaping () -> [Slot] = { HomeDiscoverySlot.allCases }) {
        self.fetchHome = fetchHome
        self.fetchPlaylists = fetchPlaylists
        self.fetchSongs = fetchSongs
        self.availableSlots = availableSlots
    }

    func load(loggedIn: Bool, force: Bool = false, now: Date = Date()) async {
        let binding = MusicProviderContext.shared.authenticationKey
        if binding != authentication {
            authentication = binding
            contents = [:]; playlistProviders = [:]; failedSlots = []; fetchedAt = nil; request = nil
        }
        if !force {
            guard request == nil else { return }
            if failedSlots.isEmpty, let fetchedAt, now.timeIntervalSince(fetchedAt) >= 0,
               now.timeIntervalSince(fetchedAt) < 900 { return }
        }
        let token = UUID()
        request = token
        isLoading = true
        loadingSlots = Set(availableSlots())
        failedSlots = []
        defer {
            if request == token { request = nil; isLoading = false; loadingSlots = [] }
        }
        let slots = availableSlots()
        let aggregated = (try? await fetchHome(force)) ?? Aggregated()
        let server = aggregated.contents
        playlistProviders = aggregated.playlistProviders
        guard !Task.isCancelled, request == token, binding == MusicProviderContext.shared.authenticationKey else { return }
        // Make server modules visible before any slower fallback completes.
        for slot in slots {
            if let fresh = server[slot] {
                contents[slot] = fresh
                loadingSlots.remove(slot)
            }
        }
        prefetchCovers()
        await withTaskGroup(of: (Slot, Content?).self) { group in
            for slot in slots where server[slot] == nil {
                group.addTask {
                    let content: Content?
                    switch slot {
                    case .playlists: content = await self.fallbackPlaylists(needed: true, loggedIn: loggedIn)
                    case .trending: content = await self.fallbackSongs(needed: true)
                    case .regional: content = nil
                    case .newSongs, .radios, .forYou, .hiddenGems: content = nil
                    // Bodian lists its modules per account; a module it left out is simply absent.
                    case .personalPlaylists, .treasurePlaylists, .themePlaylists: content = .playlists([])
                    case .encounterSongs, .similarSongs: content = .songs([])
                    }
                    return (slot, content)
                }
            }
            var failures = Set<Slot>()
            for await (slot, fresh) in group {
                guard !Task.isCancelled, request == token,
                      binding == MusicProviderContext.shared.authenticationKey else { continue }
                if let fresh { contents[slot] = fresh }
                else if slot == .playlists || slot == .trending {
                    failures.insert(slot); failedSlots.insert(slot)
                }
                loadingSlots.remove(slot)
            }
            guard !Task.isCancelled, request == token,
                  binding == MusicProviderContext.shared.authenticationKey else { return }
            failedSlots = failures
        }
        guard !Task.isCancelled, request == token, binding == MusicProviderContext.shared.authenticationKey else { return }
        prefetchCovers()
        fetchedAt = now
    }

    /// Warm the cover cache for the playlist shelves that just loaded, so
    /// the cards show pixels instead of placeholders when they scroll into
    /// view — and still show them after a tab re-entry recreates the rows.
    private func prefetchCovers() {
        var urls: [URL] = []
        for content in contents.values {
            guard case .playlists(let playlists) = content else { continue }
            urls += playlists.prefix(24).compactMap { $0.coverURL?.resizedImageURL(640) }
        }
        guard !urls.isEmpty else { return }
        Task { await ImageCache.shared.prefetch(urls: urls) }
    }

    private func fallbackPlaylists(needed: Bool, loggedIn: Bool) async -> Content? {
        guard needed else { return nil }
        guard let playlists = try? await fetchPlaylists(loggedIn) else { return nil }
        return .playlists(playlists)
    }

    private func fallbackSongs(needed: Bool) async -> Content? {
        guard needed else { return nil }
        guard let songs = try? await fetchSongs(0) else { return nil }
        return .songs(Self.mergeSongs([songs], limit: 100))
    }

    private func fallbackRegional(needed: Bool) async -> Content? {
        guard needed else { return nil }
        let fetch = fetchSongs
        return await withTaskGroup(of: (Int, [Track]?).self) { group in
            for (index, area) in [7, 96, 8, 16].enumerated() {
                group.addTask { (index, try? await fetch(area)) }
            }
            var batches: [Int: [Track]] = [:]
            for await (index, songs) in group { if let songs { batches[index] = songs } }
            guard !batches.isEmpty else { return nil }
            return .songs(Self.mergeSongs((0..<4).compactMap { batches[$0] }, limit: 100))
        }
    }

    /// Recommendation shelves from every platform at once. Each platform is
    /// fetched independently: one failing or signed-out platform is skipped
    /// instead of blocking the page behind its login prompt.
    static func fetchAggregated(refresh: Bool) async throws -> Aggregated {
        let current = MusicProviderContext.shared.current
        let providers = [current] + MusicProvider.allCases.filter { $0 != current }
        var batches: [MusicProvider: [Slot: Content]] = [:]
        await withTaskGroup(of: (MusicProvider, [Slot: Content]?).self) { group in
            for provider in providers {
                group.addTask {
                    let content: [Slot: Content]?
                    if provider == .netease {
                        content = try? await NeteaseAPI.aggregatedHomeDiscovery(refresh: refresh)
                    } else {
                        content = try? await PlatformMusicAPI.shared.homeDiscovery(for: provider)
                    }
                    return (provider, content)
                }
            }
            for await (provider, content) in group {
                if let content, !content.isEmpty { batches[provider] = content }
            }
        }
        guard !batches.isEmpty else { throw URLError(.cannotLoadFromNetwork) }
        var result = Aggregated()
        for slot in Slot.allCases {
            let perPlatform = providers.compactMap { provider in
                batches[provider]?[slot].map { (provider, $0) }
            }
            guard !perPlatform.isEmpty else { continue }
            if slot.showsSongRows {
                let groups = perPlatform.compactMap { entry -> [Track]? in
                    if case .songs(let songs) = entry.1 { return songs }
                    return nil
                }
                let merged = mergeSongs(groups, limit: 100)
                if !merged.isEmpty { result.contents[slot] = .songs(merged) }
            } else {
                var groups: [[PlaylistSummary]] = []
                for (provider, content) in perPlatform {
                    guard case .playlists(let lists) = content else { continue }
                    groups.append(lists.map { playlist in
                        var playlist = playlist
                        let label = provider.name
                        playlist.copywriter = playlist.copywriter.map { "\(label) · \($0)" } ?? label
                        result.playlistProviders[playlist.id] = provider
                        return playlist
                    })
                }
                let merged = interleave(groups, limit: 60)
                if !merged.isEmpty { result.contents[slot] = .playlists(merged) }
            }
        }
        return result
    }

    nonisolated static func interleave<T>(_ groups: [[T]], limit: Int) -> [T] {
        var result: [T] = []
        var index = 0
        while result.count < limit {
            var added = false
            for group in groups where index < group.count {
                result.append(group[index])
                added = true
                if result.count >= limit { break }
            }
            if !added { break }
            index += 1
        }
        return result
    }

    /// Interleave regions so a full first page represents every available region.
    static func mergeSongs(_ groups: [[Track]], limit: Int) -> [Track] {
        HomeSongSuggestionSelection.select(groups, excluding: [], limit: limit)
    }
}
