import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var authManager: SpotifyAuthManager
    @EnvironmentObject private var coordinator: LyricsCoordinator

    @State private var showingSetup = false

    private let spotifyGreen = Color(red: 0.114, green: 0.725, blue: 0.329)

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.06, green: 0.07, blue: 0.09), Color.black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 14) {
                    statusHeader
                    nowPlayingCard
                    lyricsViewport
                    controlsDock
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform.circle.fill")
                            .foregroundStyle(spotifyGreen)
                            .font(.title3)
                        Text("EchoLyn")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSetup = true
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(authManager.isAuthenticated ? spotifyGreen : Color.orange)
                                .frame(width: 8, height: 8)
                            Image(systemName: "gearshape.fill")
                                .font(.subheadline)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.1), in: Capsule())
                        .foregroundStyle(.white)
                    }
                    .accessibilityLabel("Setup")
                }
            }
            .sheet(isPresented: $showingSetup) {
                SetupView()
                    .environmentObject(authManager)
                    .environmentObject(coordinator)
            }
            .onAppear {
                if !authManager.isAuthenticated {
                    showingSetup = true
                }
            }
        }
    }

    // MARK: - Status Header

    private var statusHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(coordinator.isLiveActivityActive ? spotifyGreen : Color.gray.opacity(0.6))
                    .frame(width: 8, height: 8)
                Text(coordinator.isLiveActivityActive ? "Live Activity Active" : "Live Activity Idle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(coordinator.isLiveActivityActive ? .white : .secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                coordinator.isLiveActivityActive
                    ? spotifyGreen.opacity(0.18)
                    : Color.white.opacity(0.06),
                in: Capsule()
            )

            Spacer()

            Text(coordinator.statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // MARK: - Now Playing Card

    private var nowPlayingCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                albumArtwork
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(coordinator.currentTrack?.name ?? "Not Playing")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(coordinator.currentTrack?.artist ?? "Start Spotify and tap Sync")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                if let track = coordinator.currentTrack {
                    Image(systemName: track.isPlaying ? "speaker.wave.2.fill" : "pause.fill")
                        .foregroundStyle(track.isPlaying ? spotifyGreen : .secondary)
                        .font(.subheadline)
                }
            }

            if let track = coordinator.currentTrack {
                VStack(spacing: 4) {
                    ProgressView(value: track.duration > 0 ? min(max(coordinator.interpolatedProgress / track.duration, 0), 1) : 0)
                        .tint(spotifyGreen)

                    HStack {
                        Text(formatTime(coordinator.interpolatedProgress))
                        Spacer()
                        Text(formatTime(track.duration))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var albumArtwork: some View {
        if let urlString = coordinator.currentTrack?.albumArtURL,
           let url = URL(string: urlString) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    artworkPlaceholder
                }
            }
        } else {
            artworkPlaceholder
        }
    }

    private var artworkPlaceholder: some View {
        ZStack {
            Color.white.opacity(0.08)
            Image(systemName: "music.note")
                .font(.title2)
                .foregroundStyle(spotifyGreen.opacity(0.85))
        }
    }

    // MARK: - Karaoke Lyrics Viewport

    private var lyricsViewport: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )

            if !coordinator.lyrics.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            Spacer().frame(height: 16)

                            ForEach(coordinator.lyrics) { line in
                                let isActive = line.id == coordinator.activeLineIndex
                                let isPast = (coordinator.activeLineIndex ?? -1) > line.id

                                Text(line.text)
                                    .font(isActive ? .title3.weight(.bold) : .body.weight(.medium))
                                    .foregroundStyle(
                                        isActive
                                            ? Color.white
                                            : (isPast ? Color.white.opacity(0.32) : Color.white.opacity(0.55))
                                    )
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 2)
                                    .scaleEffect(isActive ? 1.02 : 1.0, anchor: .leading)
                                    .animation(.easeOut(duration: 0.22), value: isActive)
                                    .id(line.id)
                            }

                            Spacer().frame(height: 40)
                        }
                        .padding(.horizontal, 18)
                    }
                    .onChange(of: coordinator.activeLineIndex) { _, newIndex in
                        guard let idx = newIndex else { return }
                        withAnimation(.easeInOut(duration: 0.3)) {
                            proxy.scrollTo(idx, anchor: .center)
                        }
                    }
                }
            } else if let plain = coordinator.plainLyrics {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Unsynced lyrics (no timestamps available)", systemImage: "text.alignleft")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(plain)
                            .font(.body)
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(18)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: coordinator.isSyncing ? "music.mic" : "car.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(spotifyGreen.opacity(0.85))

                    Text(coordinator.isSyncing ? coordinator.statusMessage : "Ready for CarPlay Lyrics")
                        .font(.headline)
                        .foregroundStyle(.white)

                    Text(
                        authManager.isAuthenticated
                            ? "Play a track in Spotify and tap Start CarPlay Sync."
                            : "Open Setup to add your Spotify Client ID and sign in."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Bottom Controls Dock

    private var controlsDock: some View {
        VStack(spacing: 12) {
            if let error = coordinator.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(10)
                .background(Color.red.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
            }

            Button {
                if !authManager.isAuthenticated {
                    showingSetup = true
                } else {
                    coordinator.toggleSync()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: coordinator.isSyncing ? "stop.fill" : "play.fill")
                    Text(coordinator.isSyncing ? "Stop CarPlay Sync" : "Start CarPlay Sync")
                        .font(.headline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    coordinator.isSyncing ? Color.red.opacity(0.85) : spotifyGreen,
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
                .foregroundStyle(coordinator.isSyncing ? .white : .black)
            }

            HStack(spacing: 12) {
                // Background Keep-Alive toggle
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keep-Alive")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                        Text("Locked CarPlay")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Toggle("", isOn: $coordinator.isBackgroundKeepAliveEnabled)
                        .labelsHidden()
                        .tint(spotifyGreen)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                // Sync Offset Controls (-2.0s to +2.0s)
                HStack(spacing: 6) {
                    Button {
                        coordinator.adjustOffset(by: -0.25)
                    } label: {
                        Image(systemName: "minus")
                            .font(.caption.weight(.bold))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.12), in: Circle())
                    }
                    .disabled(coordinator.syncOffset <= -2.0)

                    Button {
                        coordinator.resetOffset()
                    } label: {
                        VStack(spacing: 1) {
                            Text(formatOffset(coordinator.syncOffset))
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(.white)
                            Text("Offset")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(minWidth: 52)
                    }

                    Button {
                        coordinator.adjustOffset(by: 0.25)
                    } label: {
                        Image(systemName: "plus")
                            .font(.caption.weight(.bold))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.12), in: Circle())
                    }
                    .disabled(coordinator.syncOffset >= 2.0)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    // MARK: - Formatting Helpers

    private func formatTime(_ seconds: TimeInterval) -> String {
        let clamped = max(0, Int(seconds.rounded(.down)))
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }

    private func formatOffset(_ offset: TimeInterval) -> String {
        if abs(offset) < 0.01 {
            return "0.00s"
        }
        return String(format: "%+.2fs", offset)
    }
}
