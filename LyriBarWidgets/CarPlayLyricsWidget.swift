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
            hasTrack: true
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
                hasTrack: false
            )
        }

        let pos = track.interpolatedProgress(at: date, offset: snapshot.syncOffset)
        let normalized = track.normalizedProgress(at: date, offset: snapshot.syncOffset)

        let surrounding: (previous: String, current: String, next: String)
        if !snapshot.lines.isEmpty {
            // Slight +0.02s nudge ensures exact-boundary scheduled entries resolve to the newly active line.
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
            hasTrack: true
        )
    }
}

struct CarPlayLyricsWidgetView: View {
    let entry: LyricsWidgetEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    private let spotifyGreen = Color(red: 0.114, green: 0.725, blue: 0.329)

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 8) {
            // Track header
            HStack(spacing: 5) {
                Image(systemName: entry.isPlaying ? "waveform" : "music.note")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(renderingMode == .fullColor ? spotifyGreen : .primary)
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

            // Synced lyrics lines
            VStack(alignment: .leading, spacing: family == .systemSmall ? 3 : 4) {
                if family == .systemMedium && !entry.previousLine.isEmpty {
                    Text(entry.previousLine)
                        .font(.caption)
                        .opacity(0.45)
                        .lineLimit(1)
                }

                Text(entry.currentLine)
                    .font(family == .systemSmall ? .subheadline.weight(.bold) : .headline.weight(.bold))
                    .lineLimit(family == .systemSmall ? 3 : 2)
                    .minimumScaleFactor(0.8)
                    .widgetAccentable()

                if !entry.nextLine.isEmpty {
                    Text(entry.nextLine)
                        .font(family == .systemSmall ? .caption2 : .caption)
                        .opacity(0.65)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(renderingMode == .fullColor ? .white : .primary)
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)

            // Progress bar
            if entry.hasTrack {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(renderingMode == .fullColor ? Color.white.opacity(0.18) : Color.primary.opacity(0.2))
                        Capsule()
                            .fill(renderingMode == .fullColor ? spotifyGreen : Color.primary)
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
                LinearGradient(
                    colors: [Color(red: 0.08, green: 0.10, blue: 0.13), Color(red: 0.03, green: 0.04, blue: 0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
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
