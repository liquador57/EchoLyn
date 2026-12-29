import ActivityKit
import Foundation

@MainActor
final class LyricsCoordinator: ObservableObject {
    private static let offsetDefaultsKey = "lyribar.syncOffset"
    private static let keepAliveDefaultsKey = "lyribar.keepAliveEnabled"
    private static let pollIntervalSeconds: TimeInterval = 4.0
    private static let lyricTickNanoseconds: UInt64 = 350_000_000

    @Published private(set) var currentTrack: TrackInfo?
    @Published private(set) var lyrics: [LyricLine] = []
    @Published private(set) var plainLyrics: String?
    @Published private(set) var isInstrumental: Bool = false
    @Published private(set) var activeLineIndex: Int?
    @Published private(set) var interpolatedProgress: TimeInterval = 0
    @Published private(set) var isSyncing: Bool = false
    @Published private(set) var isLiveActivityActive: Bool = false
    @Published private(set) var statusMessage: String = "Ready to sync"
    @Published var errorMessage: String?

    @Published var style: LyricStyleSettings {
        didSet {
            guard style != oldValue else { return }
            SharedLyricsStore.shared.saveStyle(style)
            refreshLocalLineAndLiveActivity(forceActivityUpdate: true)
            persistSharedSnapshot(reloadWidget: true)
        }
    }

    @Published var isBackgroundKeepAliveEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isBackgroundKeepAliveEnabled, forKey: Self.keepAliveDefaultsKey)
            if isSyncing {
                if isBackgroundKeepAliveEnabled {
                    audioKeeper.start()
                } else {
                    audioKeeper.stop()
                }
            }
        }
    }

    @Published var syncOffset: TimeInterval {
        didSet {
            let clamped = min(max(syncOffset, -2.0), 2.0)
            if clamped != syncOffset {
                syncOffset = clamped
                return
            }
            UserDefaults.standard.set(syncOffset, forKey: Self.offsetDefaultsKey)
            refreshLocalLineAndLiveActivity(forceActivityUpdate: true)
            persistSharedSnapshot(reloadWidget: true)
        }
    }

    private let authManager: SpotifyAuthManager
    private let playbackService = SpotifyPlaybackService()
    private let lrcLibService = LrcLibService()
    private let audioKeeper = BackgroundAudioKeeper()

    private var pollTask: Task<Void, Never>?
    private var tickTask: Task<Void, Never>?
    private var liveActivity: Activity<LyricsActivityAttributes>?
    private var lastSentState: LyricsActivityAttributes.ContentState?
    private var lastActivityUpdateDate: Date = .distantPast
    private var lastFetchedTrackID: String?

    init(authManager: SpotifyAuthManager) {
        self.authManager = authManager
        self.style = SharedLyricsStore.shared.loadStyle()

        if UserDefaults.standard.object(forKey: Self.keepAliveDefaultsKey) != nil {
            self.isBackgroundKeepAliveEnabled = UserDefaults.standard.bool(forKey: Self.keepAliveDefaultsKey)
        } else {
            self.isBackgroundKeepAliveEnabled = true
        }

        let storedOffset = UserDefaults.standard.double(forKey: Self.offsetDefaultsKey)
        self.syncOffset = min(max(storedOffset, -2.0), 2.0)

        if let active = Activity<LyricsActivityAttributes>.activities.first(where: { $0.activityState == .active }) {
            self.liveActivity = active
            self.isLiveActivityActive = true
        }
    }

    // MARK: - Public Controls

    func startSync() {
        guard !isSyncing else { return }
        guard authManager.isAuthenticated else {
            errorMessage = "Sign in to Spotify in Setup before starting sync."
            return
        }

        errorMessage = nil
        isSyncing = true
        statusMessage = "Connecting to Spotify..."

        if isBackgroundKeepAliveEnabled {
            audioKeeper.start()
        }

        startOrReuseLiveActivity()

        pollTask = Task { [weak self] in
            await self?.runPollingLoop()
        }

        tickTask = Task { [weak self] in
            await self?.runLyricTickLoop()
        }
    }

    func stopSync() {
        guard isSyncing else { return }
        isSyncing = false

        pollTask?.cancel()
        pollTask = nil
        tickTask?.cancel()
        tickTask = nil

        audioKeeper.stop()
        statusMessage = "Sync stopped"

        Task {
            await endLiveActivity()
        }
        persistSharedSnapshot(reloadWidget: true)
    }

    func toggleSync() {
        if isSyncing {
            stopSync()
        } else {
            startSync()
        }
    }

    func adjustOffset(by delta: TimeInterval) {
        let stepped = ((syncOffset + delta) * 100).rounded() / 100
        syncOffset = min(max(stepped, -2.0), 2.0)
    }

    func resetOffset() {
        syncOffset = 0
    }

    func resetStyle() {
        style = .default
    }

    // MARK: - Polling & Local Sync Loops

    private func runPollingLoop() async {
        while !Task.isCancelled && isSyncing {
            var sleepSeconds = Self.pollIntervalSeconds

            do {
                let token = try await authManager.validAccessToken()
                let track = try await pollWithAutoRetry(initialToken: token)
                await handlePolledTrack(track)
            } catch let error as SpotifyPlaybackError {
                switch error {
                case .rateLimited(let retryAfter):
                    statusMessage = error.localizedDescription
                    sleepSeconds = retryAfter
                case .unauthorized:
                    errorMessage = "Spotify session expired. Please sign in again."
                    stopSync()
                    return
                default:
                    statusMessage = error.localizedDescription
                }
            } catch let error as SpotifyAuthError {
                errorMessage = error.localizedDescription
                switch error {
                case .notAuthenticated, .refreshTokenRevoked, .missingClientID:
                    stopSync()
                    return
                default:
                    break
                }
            } catch {
                if !Task.isCancelled {
                    statusMessage = "Network error — retrying..."
                }
            }

            try? await Task.sleep(nanoseconds: UInt64(sleepSeconds * 1_000_000_000))
        }
    }

    private func pollWithAutoRetry(initialToken: String) async throws -> TrackInfo? {
        do {
            return try await playbackService.fetchCurrentlyPlaying(accessToken: initialToken)
        } catch SpotifyPlaybackError.unauthorized {
            let refreshedToken = try await authManager.validAccessToken(forceRefresh: true)
            return try await playbackService.fetchCurrentlyPlaying(accessToken: refreshedToken)
        }
    }

    private func runLyricTickLoop() async {
        while !Task.isCancelled && isSyncing {
            refreshLocalLineAndLiveActivity(forceActivityUpdate: false)
            try? await Task.sleep(nanoseconds: Self.lyricTickNanoseconds)
        }
    }

    private func handlePolledTrack(_ track: TrackInfo?) async {
        guard let track = track else {
            let hadTrack = currentTrack != nil
            currentTrack = nil
            lyrics = []
            plainLyrics = nil
            isInstrumental = false
            activeLineIndex = nil
            interpolatedProgress = 0
            lastFetchedTrackID = nil
            statusMessage = "Nothing playing on Spotify"
            if hadTrack {
                refreshLocalLineAndLiveActivity(forceActivityUpdate: true)
                persistSharedSnapshot(reloadWidget: true)
            }
            return
        }

        let isNewTrack = track.id != lastFetchedTrackID
        let playStateChanged = currentTrack?.isPlaying != track.isPlaying
        let previousDrift = currentTrack.map { abs($0.interpolatedProgress(at: track.syncedAt) - track.progress) } ?? 999

        currentTrack = track
        errorMessage = nil
        statusMessage = track.isPlaying ? "Synced with Spotify" : "Paused"

        if isNewTrack {
            lastFetchedTrackID = track.id
            lyrics = []
            plainLyrics = nil
            isInstrumental = false
            activeLineIndex = nil
            statusMessage = "Fetching lyrics..."

            let result = await lrcLibService.fetchLyrics(for: track)
            guard let latest = currentTrack, latest.id == track.id else { return }

            switch result {
            case .synced(let lines):
                lyrics = lines
                plainLyrics = nil
                isInstrumental = false
                statusMessage = latest.isPlaying ? "Synced with Spotify" : "Paused"
            case .plain(let plain):
                lyrics = []
                plainLyrics = plain
                isInstrumental = false
                statusMessage = "Unsynced lyrics only"
            case .instrumental:
                lyrics = []
                plainLyrics = nil
                isInstrumental = true
                statusMessage = "Instrumental track"
            case .notFound:
                lyrics = []
                plainLyrics = nil
                isInstrumental = false
                statusMessage = "No synced lyrics found"
            case .networkError:
                lastFetchedTrackID = nil
                lyrics = []
                plainLyrics = nil
                isInstrumental = false
                statusMessage = "Lyrics network error — retrying..."
            }

            refreshLocalLineAndLiveActivity(forceActivityUpdate: true)
            persistSharedSnapshot(reloadWidget: true)
        } else if playStateChanged || previousDrift > 1.5 {
            refreshLocalLineAndLiveActivity(forceActivityUpdate: true)
            persistSharedSnapshot(reloadWidget: true)
        }
    }

    // MARK: - Local Line Sync & ActivityKit

    private func refreshLocalLineAndLiveActivity(forceActivityUpdate: Bool) {
        if let activity = liveActivity, activity.activityState != .active {
            liveActivity = nil
            isLiveActivityActive = false
        }

        guard let track = currentTrack else {
            let idleState = LyricsActivityAttributes.ContentState(
                trackName: "LyriBar",
                artistName: "Spotify",
                previousLine: "",
                currentLine: statusMessage,
                nextLine: "Play a song on Spotify",
                isPlaying: false,
                progress: 0,
                style: style
            )
            pushLiveActivityUpdateIfNeeded(state: idleState, force: forceActivityUpdate)
            return
        }

        let now = Date()
        let currentPos = track.interpolatedProgress(at: now, offset: syncOffset)
        interpolatedProgress = currentPos
        let normalized = track.normalizedProgress(at: now, offset: syncOffset)

        let newIndex = LRCParser.activeIndex(in: lyrics, at: currentPos)
        let lineChanged = newIndex != activeLineIndex
        activeLineIndex = newIndex

        let surrounding: (previous: String, current: String, next: String)
        if !lyrics.isEmpty {
            surrounding = LRCParser.surroundingLines(in: lyrics, at: currentPos)
        } else if isInstrumental {
            surrounding = ("", "♪ Instrumental ♪", "")
        } else if plainLyrics != nil {
            surrounding = ("", "Unsynced lyrics only", track.artist)
        } else {
            surrounding = ("", statusMessage, "")
        }

        let state = LyricsActivityAttributes.ContentState(
            trackName: track.name,
            artistName: track.artist,
            previousLine: surrounding.previous,
            currentLine: surrounding.current,
            nextLine: surrounding.next,
            isPlaying: track.isPlaying,
            progress: normalized,
            style: style
        )

        let periodicProgressDue = Date().timeIntervalSince(lastActivityUpdateDate) >= 3.0
        pushLiveActivityUpdateIfNeeded(
            state: state,
            force: forceActivityUpdate || lineChanged || periodicProgressDue
        )
    }

    private func startOrReuseLiveActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            isLiveActivityActive = false
            return
        }

        if let existing = Activity<LyricsActivityAttributes>.activities.first(where: { $0.activityState == .active }) {
            liveActivity = existing
            isLiveActivityActive = true
            return
        }

        let attributes = LyricsActivityAttributes(sessionID: UUID().uuidString)
        let initialState = LyricsActivityAttributes.ContentState(
            trackName: currentTrack?.name ?? "LyriBar",
            artistName: currentTrack?.artist ?? "Spotify",
            previousLine: "",
            currentLine: "Connecting to Spotify...",
            nextLine: "",
            isPlaying: currentTrack?.isPlaying ?? false,
            progress: 0,
            style: style
        )

        do {
            let content = ActivityContent(state: initialState, staleDate: Date().addingTimeInterval(60))
            let activity = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            liveActivity = activity
            lastSentState = initialState
            lastActivityUpdateDate = Date()
            isLiveActivityActive = true
        } catch {
            isLiveActivityActive = false
        }
    }

    private func pushLiveActivityUpdateIfNeeded(state: LyricsActivityAttributes.ContentState, force: Bool) {
        guard isSyncing else { return }

        if liveActivity == nil || liveActivity?.activityState != .active {
            if ActivityAuthorizationInfo().areActivitiesEnabled {
                startOrReuseLiveActivity()
            } else {
                isLiveActivityActive = false
                return
            }
        }

        guard let activity = liveActivity, activity.activityState == .active else { return }
        if !force, lastSentState == state { return }

        lastSentState = state
        lastActivityUpdateDate = Date()

        let staleInterval: TimeInterval = state.isPlaying ? 60 : 900
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(staleInterval))
        Task {
            await activity.update(content)
        }
    }

    private func endLiveActivity() async {
        let finalState = LyricsActivityAttributes.ContentState(
            trackName: currentTrack?.name ?? "LyriBar",
            artistName: currentTrack?.artist ?? "Spotify",
            previousLine: "",
            currentLine: "Sync stopped",
            nextLine: "",
            isPlaying: false,
            progress: 0,
            style: style
        )
        let finalContent = ActivityContent(state: finalState, staleDate: nil)

        for activity in Activity<LyricsActivityAttributes>.activities {
            await activity.end(finalContent, dismissalPolicy: .immediate)
        }

        liveActivity = nil
        lastSentState = nil
        isLiveActivityActive = false
    }

    // MARK: - Shared Widget Snapshot

    private func persistSharedSnapshot(reloadWidget: Bool) {
        let snapshot = SharedLyricsSnapshot(
            track: currentTrack,
            lines: lyrics,
            syncOffset: syncOffset,
            updatedAt: Date(),
            statusMessage: isSyncing ? statusMessage : "Sync paused — open LyriBar",
            style: style
        )
        SharedLyricsStore.shared.save(snapshot, reloadWidget: reloadWidget)
    }
}
