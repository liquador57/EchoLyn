import ActivityKit
import SwiftUI
import WidgetKit

struct LyricsLiveActivity: Widget {
    private let spotifyGreen = Color(red: 0.114, green: 0.725, blue: 0.329)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsActivityAttributes.self) { context in
            // Lock Screen, CarPlay Dashboard (iOS 26+), and Notification Center
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(spotifyGreen)

                    Text(context.state.trackName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text("•")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.4))

                    Text(context.state.artistName)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text("LyriBar")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(spotifyGreen.opacity(0.9))
                }

                VStack(alignment: .leading, spacing: 3) {
                    if !context.state.previousLine.isEmpty {
                        Text(context.state.previousLine)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.42))
                            .lineLimit(1)
                    }

                    Text(context.state.currentLine)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)

                    if !context.state.nextLine.isEmpty {
                        Text(context.state.nextLine)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.62))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                        Capsule()
                            .fill(spotifyGreen)
                            .frame(width: max(0, geo.size.width * min(max(context.state.progress, 0), 1)))
                    }
                }
                .frame(height: 3.5)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .activityBackgroundTint(Color(red: 0.07, green: 0.08, blue: 0.10))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 5) {
                        Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                            .foregroundStyle(spotifyGreen)
                            .font(.caption)
                        Text(context.state.trackName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.artistName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        if !context.state.previousLine.isEmpty {
                            Text(context.state.previousLine)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.42))
                                .lineLimit(1)
                        }

                        Text(context.state.currentLine)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)

                        if !context.state.nextLine.isEmpty {
                            Text(context.state.nextLine)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.6))
                                .lineLimit(1)
                        }

                        ProgressView(value: min(max(context.state.progress, 0), 1))
                            .tint(spotifyGreen)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(spotifyGreen)
                    .font(.caption)
            } compactTrailing: {
                Text(context.state.currentLine)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(maxWidth: 110, alignment: .trailing)
            } minimal: {
                Image(systemName: "waveform")
                    .foregroundStyle(spotifyGreen)
                    .font(.caption2)
            }
        }
    }
}
