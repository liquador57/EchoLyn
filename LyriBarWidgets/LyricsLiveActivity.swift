import ActivityKit
import SwiftUI
import WidgetKit

struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsActivityAttributes.self) { context in
            let style = context.state.style
            let accent = style.accentColor.swiftUIColor
            let activeColor = style.activeTextColor.swiftUIColor
            // Keep Lock Screen banner safely within iOS's 160pt height limit
            let clampedScale = min(max(style.fontScale, 0.85), 1.22)
            let clampedProgress = min(max(context.state.progress, 0), 1)

            // Lock Screen, CarPlay Dashboard (iOS 26+), and Notification Center
            VStack(alignment: style.alignment.horizontalAlignment, spacing: 7) {
                HStack(spacing: 8) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accent)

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
                        .font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(accent.opacity(0.95))
                }

                VStack(alignment: style.alignment.horizontalAlignment, spacing: 3) {
                    if style.showPreviousLine && !context.state.previousLine.isEmpty {
                        Text(context.state.previousLine)
                            .font(.system(size: 12 * clampedScale, weight: .medium, design: style.fontDesign.swiftUIDesign))
                            .foregroundStyle(.white.opacity(0.42))
                            .multilineTextAlignment(style.alignment.textAlignment)
                            .lineLimit(1)
                            .contentTransition(.opacity)
                    }

                    Text(context.state.currentLine)
                        .font(.system(size: 17 * clampedScale, weight: style.fontWeight.swiftUIWeight, design: style.fontDesign.swiftUIDesign))
                        .foregroundStyle(activeColor)
                        .shadow(color: style.activeGlowEnabled ? accent.opacity(0.45) : .clear, radius: 6)
                        .multilineTextAlignment(style.alignment.textAlignment)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                        .contentTransition(.opacity)

                    if style.showNextLine && !context.state.nextLine.isEmpty {
                        Text(context.state.nextLine)
                            .font(.system(size: 13 * clampedScale, weight: .medium, design: style.fontDesign.swiftUIDesign))
                            .foregroundStyle(.white.opacity(0.62))
                            .multilineTextAlignment(style.alignment.textAlignment)
                            .lineLimit(1)
                            .contentTransition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)

                // Use native ProgressView (never GeometryReader) to prevent Lock Screen layout crashes
                ProgressView(value: clampedProgress)
                    .tint(accent)
                    .scaleEffect(x: 1, y: 0.85, anchor: .center)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .activityBackgroundTint(Color(red: 0.06, green: 0.07, blue: 0.10))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let style = context.state.style
            let accent = style.accentColor.swiftUIColor
            let activeColor = style.activeTextColor.swiftUIColor
            let clampedScale = min(max(style.fontScale, 0.85), 1.18)
            let clampedProgress = min(max(context.state.progress, 0), 1)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 5) {
                        Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                            .foregroundStyle(accent)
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
                    VStack(alignment: style.alignment.horizontalAlignment, spacing: 4) {
                        if style.showPreviousLine && !context.state.previousLine.isEmpty {
                            Text(context.state.previousLine)
                                .font(.system(size: 11 * clampedScale, weight: .medium, design: style.fontDesign.swiftUIDesign))
                                .foregroundStyle(.white.opacity(0.42))
                                .lineLimit(1)
                                .multilineTextAlignment(style.alignment.textAlignment)
                                .contentTransition(.opacity)
                        }

                        Text(context.state.currentLine)
                            .font(.system(size: 15 * clampedScale, weight: style.fontWeight.swiftUIWeight, design: style.fontDesign.swiftUIDesign))
                            .foregroundStyle(activeColor)
                            .shadow(color: style.activeGlowEnabled ? accent.opacity(0.40) : .clear, radius: 5)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .multilineTextAlignment(style.alignment.textAlignment)
                            .contentTransition(.opacity)

                        if style.showNextLine && !context.state.nextLine.isEmpty {
                            Text(context.state.nextLine)
                                .font(.system(size: 12 * clampedScale, weight: .medium, design: style.fontDesign.swiftUIDesign))
                                .foregroundStyle(.white.opacity(0.60))
                                .lineLimit(1)
                                .multilineTextAlignment(style.alignment.textAlignment)
                                .contentTransition(.opacity)
                        }

                        ProgressView(value: clampedProgress)
                            .tint(accent)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)
                }
            } compactLeading: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(accent)
                    .font(.caption)
            } compactTrailing: {
                Text(context.state.currentLine)
                    .font(.system(size: 11, weight: .semibold, design: style.fontDesign.swiftUIDesign))
                    .foregroundStyle(activeColor)
                    .lineLimit(1)
                    .frame(maxWidth: 110, alignment: .trailing)
                    .contentTransition(.opacity)
            } minimal: {
                Image(systemName: "waveform")
                    .foregroundStyle(accent)
                    .font(.caption2)
            }
        }
    }
}
