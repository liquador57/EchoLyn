import SwiftUI
import WidgetKit

struct LyricsWidgetEntry: TimelineEntry {
    let date: Date
    let trackName: String
    let artistName: String
    let previousLine: String
    let currentLine: String
    let nextLine: String
    let isPlaying: Bool
    let progress: Double
    let hasTrack: Bool
    let style: LyricStyleSettings
}

struct CarPlayLyricsProvider: TimelineProvider {
    func placeholder(in context: Context) -> LyricsWidgetEntry {
        LyricsWidgetEntry(
            date: Date(),
            trackName: "LyriBar",
            artistName: "Spotify Lyrics",
            previousLine: "Synced in real time",
            currentLine: "Your live lyrics appear here",
            nextLine: "CarPlay & StandBy ready",
            isPlaying: true,
            progress: 0.42,
            hasTrack: true,
            style: SharedLyricsStore.shared.loadStyle()
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (LyricsWidgetEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        let snapshot = SharedLyricsStore.shared.load()
        completion(makeEntry(from: snapshot, at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LyricsWidgetEntry>) -> Void) {
        let snapshot = SharedLyricsStore.shared.load()
        let now = Date()

        guard let track = snapshot.track else {
            let idleEntry = makeEntry(from: snapshot, at: now)
            completion(Timeline(entries: [idleEntry], policy: .after(now.addingTimeInterval(600))))
            return
        }

        var entries: [LyricsWidgetEntry] = [makeEntry(from: snapshot, at: now)]

        // Pre-schedule upcoming lyric line transitions so CarPlay & StandBy widgets stay synced automatically.
        if track.isPlaying && !snapshot.lines.isEmpty {
            let currentPos = track.interpolatedProgress(at: now, offset: snapshot.syncOffset)
            let upcomingLines = snapshot.lines.filter { $0.time > currentPos }.prefix(60)

            for line in upcomingLines {
                let delta = line.time - currentPos
                guard delta > 0.05 else { continue }
                let entryDate = now.addingTimeInterval(delta)
                entries.append(makeEntry(from: snapshot, at: entryDate))
            }
        }

        let reloadInterval: TimeInterval = track.isPlaying ? 120 : 600
        let minReload = now.addingTimeInterval(15)
        let lastEntryReload = entries.last?.date.addingTimeInterval(15) ?? now.addingTimeInterval(reloadInterval)
        let boundedReload = max(minReload, min(lastEntryReload, now.addingTimeInterval(reloadInterval)))
        completion(Timeline(entries: entries, policy: .after(boundedReload)))
    }

    private func makeEntry(from snapshot: SharedLyricsSnapshot, at date: Date) -> LyricsWidgetEntry {
        guard let track = snapshot.track else {
            return LyricsWidgetEntry(
                date: date,
                trackName: "LyriBar",
                artistName: "Not Playing",
                previousLine: "",
                currentLine: snapshot.statusMessage ?? "Open LyriBar to sync",
                nextLine: "",
                isPlaying: false,
                progress: 0,
                hasTrack: false,
                style: snapshot.style
            )
        }

        let pos = track.interpolatedProgress(at: date, offset: snapshot.syncOffset)
        let normalized = track.normalizedProgress(at: date, offset: snapshot.syncOffset)

        let surrounding: (previous: String, current: String, next: String)
        if !snapshot.lines.isEmpty {
            surrounding = LRCParser.surroundingLines(in: snapshot.lines, at: pos + 0.02)
        } else {
            surrounding = ("", snapshot.statusMessage ?? "No synced lyrics", "")
        }

        return LyricsWidgetEntry(
            date: date,
            trackName: track.name,
            artistName: track.artist,
            previousLine: surrounding.previous,
            currentLine: surrounding.current,
            nextLine: surrounding.next,
            isPlaying: track.isPlaying,
            progress: normalized,
            hasTrack: true,
            style: snapshot.style
        )
    }
}

struct CarPlayLyricsWidgetView: View {
    let entry: LyricsWidgetEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var style: LyricStyleSettings { entry.style }
    private var accent: Color { style.accentColor.swiftUIColor }
    private var activeColor: Color { style.activeTextColor.swiftUIColor }

    var body: some View {
        VStack(alignment: style.alignment.horizontalAlignment, spacing: family == .systemSmall ? 6 : 8) {
            // Track header
            HStack(spacing: 5) {
                Image(systemName: entry.isPlaying ? "waveform" : "music.note")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(renderingMode == .fullColor ? accent : .primary)
                    .widgetAccentable()

                Text(entry.trackName)
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)

                if family == .systemMedium && entry.hasTrack {
                    Text("•")
                        .font(.caption2)
                        .opacity(0.5)
                    Text(entry.artistName)
                        .font(.caption2)
                        .opacity(0.75)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .foregroundStyle(renderingMode == .fullColor ? .white : .primary)

            Spacer(minLength: 0)

            // Synced lyrics lines with smooth transition between scheduled timeline entries
            VStack(alignment: style.alignment.horizontalAlignment, spacing: family == .systemSmall ? 3 : 4) {
                if family == .systemMedium && style.showPreviousLine && !entry.previousLine.isEmpty {
                    Text(entry.previousLine)
                        .id("cw-prev-\(entry.previousLine)")
                        .font(style.secondaryFont(baseSize: 12))
                        .opacity(0.45)
                        .multilineTextAlignment(style.alignment.textAlignment)
                        .lineLimit(1)
                        .transition(style.transition.swiftUITransition)
                }

                Text(entry.currentLine)
                    .id("cw-curr-\(entry.currentLine)")
                    .font(style.activeFont(baseSize: family == .systemSmall ? 15 : 17))
                    .foregroundStyle(renderingMode == .fullColor ? activeColor : .primary)
                    .shadow(
                        color: (renderingMode == .fullColor && style.activeGlowEnabled) ? accent.opacity(0.45) : .clear,
                        radius: 8
                    )
                    .multilineTextAlignment(style.alignment.textAlignment)
                    .lineLimit(family == .systemSmall ? 3 : 2)
                    .minimumScaleFactor(0.78)
                    .contentTransition(.opacity)
                    .transition(style.transition.swiftUITransition)
                    .widgetAccentable()

                if style.showNextLine && !entry.nextLine.isEmpty {
                    Text(entry.nextLine)
                        .id("cw-next-\(entry.nextLine)")
                        .font(style.secondaryFont(baseSize: family == .systemSmall ? 11 : 12))
                        .opacity(0.65)
                        .multilineTextAlignment(style.alignment.textAlignment)
                        .lineLimit(1)
                        .transition(style.transition.swiftUITransition)
                }
            }
            .foregroundStyle(renderingMode == .fullColor ? .white : .primary)
            .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)
            .clipped()

            Spacer(minLength: 0)

            // Progress bar
            if entry.hasTrack {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(renderingMode == .fullColor ? Color.white.opacity(0.18) : Color.primary.opacity(0.2))
                        Capsule()
                            .fill(renderingMode == .fullColor ? accent : Color.primary)
                            .frame(width: max(0, geo.size.width * min(max(entry.progress, 0), 1)))
                            .widgetAccentable()
                    }
                }
                .frame(height: 3)
            }
        }
        .padding(family == .systemSmall ? 12 : 14)
        .containerBackground(for: .widget) {
            if renderingMode == .fullColor {
                ZStack {
                    LinearGradient(
                        colors: [Color(red: 0.08, green: 0.10, blue: 0.13), Color(red: 0.03, green: 0.04, blue: 0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    RadialGradient(
                        colors: [accent.opacity(0.20), Color.clear],
                        center: .topLeading,
                        startRadius: 5,
                        endRadius: 180
                    )
                }
            } else {
                Color.clear
            }
        }
    }
}

struct CarPlayLyricsWidget: Widget {
    let kind: String = SharedLyricsStore.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CarPlayLyricsProvider()) { entry in
            CarPlayLyricsWidgetView(entry: entry)
        }
        .configurationDisplayName("LyriBar Lyrics")
        .description("Live synced Spotify lyrics for iOS 26 CarPlay, StandBy, and Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
