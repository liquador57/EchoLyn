import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var authManager: SpotifyAuthManager
    @EnvironmentObject private var coordinator: LyricsCoordinator

    @State private var showingSetup = false
    @State private var showingStyleSheet = false

    private var style: LyricStyleSettings { coordinator.style }
    private var accentColor: Color { style.accentColor.swiftUIColor }
    private var isPlayingNow: Bool { coordinator.currentTrack?.isPlaying ?? false }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientMotionBackground(
                    accent: accentColor,
                    isAnimating: style.ambientMotionEnabled && isPlayingNow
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
                            .foregroundStyle(accentColor)
                            .font(.title3)
                            .symbolEffect(.pulse, isActive: coordinator.isSyncing && isPlayingNow)
                        Text("LyriBar")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 8) {
                        Button {
                            showingStyleSheet = true
                        } label: {
                            Image(systemName: "paintbrush.pointed.fill")
                                .font(.subheadline)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.11), in: Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.16), lineWidth: 0.75)
                                )
                                .foregroundStyle(accentColor)
                        }
                        .accessibilityLabel("Customize Lyrics")

                        Button {
                            showingSetup = true
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(authManager.isAuthenticated ? accentColor : Color.orange)
                                    .frame(width: 8, height: 8)
                                Image(systemName: "gearshape.fill")
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.11), in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.16), lineWidth: 0.75)
                            )
                            .foregroundStyle(.white)
                        }
                        .accessibilityLabel("Setup")
                    }
                }
            }
            .sheet(isPresented: $showingSetup) {
                SetupView()
                    .environmentObject(authManager)
                    .environmentObject(coordinator)
            }
            .sheet(isPresented: $showingStyleSheet) {
                LyricsStyleView()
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
                    .fill(coordinator.isLiveActivityActive ? accentColor : Color.gray.opacity(0.6))
                    .frame(width: 8, height: 8)
                    .shadow(color: coordinator.isLiveActivityActive ? accentColor.opacity(0.8) : .clear, radius: 5)
                Text(coordinator.isLiveActivityActive ? "Live Activity Active" : "Live Activity Idle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(coordinator.isLiveActivityActive ? .white : .secondary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(
                coordinator.isLiveActivityActive
                    ? accentColor.opacity(0.18)
                    : Color.white.opacity(0.07),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .stroke(
                        coordinator.isLiveActivityActive
                            ? accentColor.opacity(0.35)
                            : Color.white.opacity(0.10),
                        lineWidth: 0.75
                    )
            )
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: coordinator.isLiveActivityActive)

            Spacer()

            Text(coordinator.statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.25), value: coordinator.statusMessage)
        }
    }

    // MARK: - Now Playing Card (Liquid Glass)

    private var nowPlayingCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                albumArtwork
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: accentColor.opacity(isPlayingNow ? 0.30 : 0.08), radius: 10, y: 4)
                    .animation(.easeInOut(duration: 0.4), value: coordinator.currentTrack?.id)

                VStack(alignment: .leading, spacing: 3) {
                    Text(coordinator.currentTrack?.name ?? "Not Playing")
                        .font(.system(.headline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .contentTransition(.opacity)

                    Text(coordinator.currentTrack?.artist ?? "Start Spotify and tap Sync")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .contentTransition(.opacity)
                }
                .animation(.easeInOut(duration: 0.3), value: coordinator.currentTrack?.id)

                Spacer()

                if let track = coordinator.currentTrack {
                    LiveEqualizerBars(accent: accentColor, isPlaying: track.isPlaying)
                        .frame(width: 22, height: 18)
                }
            }

            if let track = coordinator.currentTrack {
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        let fraction = track.duration > 0
                            ? min(max(coordinator.interpolatedProgress / track.duration, 0), 1)
                            : 0
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [accentColor.opacity(0.8), accentColor],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(0, geo.size.width * fraction))
                                .shadow(color: accentColor.opacity(0.55), radius: 5)
                                .animation(.linear(duration: 0.35), value: fraction)
                        }
                    }
                    .frame(height: 4)

                    HStack {
                        Text(formatTime(coordinator.interpolatedProgress))
                            .contentTransition(.numericText())
                        Spacer()
                        Text(formatTime(track.duration))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .animation(.easeOut(duration: 0.2), value: Int(coordinator.interpolatedProgress))
                }
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(glassStroke(cornerRadius: 20))
    }

    @ViewBuilder
    private var albumArtwork: some View {
        if let urlString = coordinator.currentTrack?.albumArtURL,
           let url = URL(string: urlString) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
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
                .foregroundStyle(accentColor.opacity(0.85))
        }
    }

    // MARK: - Animated Karaoke Lyrics Viewport

    private var lyricsViewport: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .opacity(0.65)
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.black.opacity(0.28))
                .overlay(glassStroke(cornerRadius: 22))

            if !coordinator.lyrics.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: style.alignment.horizontalAlignment, spacing: style.lineSpacing) {
                            Spacer().frame(height: 44)

                            ForEach(coordinator.lyrics) { line in
                                let activeIdx = coordinator.activeLineIndex
                                let isActive = line.id == activeIdx
                                let distance = activeIdx.map { abs($0 - line.id) } ?? 2
                                let isPast = (activeIdx ?? -1) > line.id

                                Text(line.text)
                                    .font(
                                        isActive
                                            ? style.activeFont(baseSize: 22)
                                            : style.secondaryFont(baseSize: 17, weight: .medium)
                                    )
                                    .foregroundStyle(lyricForeground(isActive: isActive, isPast: isPast, distance: distance))
                                    .multilineTextAlignment(style.alignment.textAlignment)
                                    .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)
                                    .padding(.vertical, isActive ? 4 : 1)
                                    .blur(radius: lyricBlur(isActive: isActive, distance: distance))
                                    .shadow(
                                        color: (isActive && style.activeGlowEnabled) ? accentColor.opacity(0.50) : .clear,
                                        radius: isActive ? 12 : 0
                                    )
                                    .scaleEffect(
                                        isActive ? 1.04 : (distance == 1 ? 0.98 : 0.95),
                                        anchor: scaleAnchor(for: style.alignment)
                                    )
                                    .offset(y: isActive ? 0 : (isPast ? -2 : 2))
                                    .animation(.spring(response: 0.48, dampingFraction: 0.80), value: activeIdx)
                                    .id(line.id)
                            }

                            Spacer().frame(height: 70)
                        }
                        .padding(.horizontal, 20)
                    }
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .black, location: 0.10),
                                .init(color: .black, location: 0.88),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .id(coordinator.currentTrack?.id ?? "lyrics")
                    .transition(style.transition.swiftUITransition)
                    .onChange(of: coordinator.activeLineIndex) { _, newIndex in
                        guard let idx = newIndex else { return }
                        withAnimation(.spring(response: 0.56, dampingFraction: 0.84)) {
                            proxy.scrollTo(idx, anchor: .center)
                        }
                    }
                }
            } else if let plain = coordinator.plainLyrics {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: style.alignment.horizontalAlignment, spacing: 10) {
                        Label("Unsynced lyrics (no timestamps available)", systemImage: "text.alignleft")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(plain)
                            .font(style.secondaryFont(baseSize: 16))
                            .foregroundStyle(.white.opacity(0.85))
                            .multilineTextAlignment(style.alignment.textAlignment)
                            .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)
                    }
                    .padding(18)
                }
                .transition(.opacity)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: coordinator.isSyncing ? "music.mic" : "car.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(accentColor.opacity(0.9))
                        .symbolEffect(.pulse, isActive: coordinator.isSyncing)

                    Text(coordinator.isSyncing ? coordinator.statusMessage : "Ready for CarPlay Lyrics")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.opacity)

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
                .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: coordinator.lyrics.isEmpty)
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
                .background(Color.red.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Button {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                    if !authManager.isAuthenticated {
                        showingSetup = true
                    } else {
                        coordinator.toggleSync()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: coordinator.isSyncing ? "stop.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                    Text(coordinator.isSyncing ? "Stop CarPlay Sync" : "Start CarPlay Sync")
                        .font(.system(.headline, design: .rounded).weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    coordinator.isSyncing ? Color.red.opacity(0.88) : accentColor,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .shadow(
                    color: (coordinator.isSyncing ? Color.red : accentColor).opacity(0.32),
                    radius: 12,
                    y: 4
                )
                .foregroundStyle(coordinator.isSyncing ? .white : .black)
            }
            .buttonStyle(TactileScaleButtonStyle())

            HStack(spacing: 12) {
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
                        .tint(accentColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(glassStroke(cornerRadius: 14))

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
                                .contentTransition(.numericText())
                                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: coordinator.syncOffset)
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
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(glassStroke(cornerRadius: 14))
            }
        }
    }

    // MARK: - Style & Formatting Helpers

    private func lyricForeground(isActive: Bool, isPast: Bool, distance: Int) -> Color {
        if isActive {
            return style.activeTextColor.swiftUIColor
        }
        if isPast {
            return Color.white.opacity(distance == 1 ? 0.34 : 0.20)
        }
        return Color.white.opacity(distance == 1 ? 0.58 : 0.36)
    }

    private func lyricBlur(isActive: Bool, distance: Int) -> CGFloat {
        guard style.depthBlurEnabled, !isActive else { return 0 }
        return distance == 1 ? 0.7 : 1.6
    }

    private func scaleAnchor(for alignment: LyricAlignmentOption) -> UnitPoint {
        switch alignment {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    private func glassStroke(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .stroke(
                LinearGradient(
                    colors: [Color.white.opacity(0.22), Color.white.opacity(0.05)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.85
            )
    }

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

// MARK: - Ambient iOS 26 Living Background

private struct AmbientMotionBackground: View {
    let accent: Color
    let isAnimating: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let t = isAnimating ? timeline.date.timeIntervalSinceReferenceDate : 0
            let dx1 = sin(t * 0.45) * 0.18
            let dy1 = cos(t * 0.35) * 0.14
            let dx2 = cos(t * 0.38) * 0.20
            let dy2 = sin(t * 0.42) * 0.16

            ZStack {
                Color(red: 0.04, green: 0.05, blue: 0.07)

                RadialGradient(
                    colors: [accent.opacity(isAnimating ? 0.28 : 0.14), Color.clear],
                    center: UnitPoint(x: 0.22 + dx1, y: 0.18 + dy1),
                    startRadius: 20,
                    endRadius: 340
                )

                RadialGradient(
                    colors: [accent.opacity(isAnimating ? 0.18 : 0.08), Color.indigo.opacity(0.10), Color.clear],
                    center: UnitPoint(x: 0.82 + dx2, y: 0.78 + dy2),
                    startRadius: 20,
                    endRadius: 320
                )
            }
            .animation(.easeInOut(duration: 0.8), value: isAnimating)
        }
    }
}

// MARK: - Live Equalizer Waveform Bars

private struct LiveEqualizerBars: View {
    let accent: Color
    let isPlaying: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !isPlaying)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<4, id: \.self) { index in
                    let phase = Double(index) * 1.15
                    let level = isPlaying ? (0.30 + 0.70 * abs(sin(t * 4.2 + phase))) : 0.22
                    Capsule()
                        .fill(isPlaying ? accent : Color.white.opacity(0.35))
                        .frame(width: 3.5, height: max(4, 18 * level))
                        .animation(.easeInOut(duration: 0.22), value: isPlaying)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

// MARK: - Tactile Spring Button Style

private struct TactileScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
    }
}
