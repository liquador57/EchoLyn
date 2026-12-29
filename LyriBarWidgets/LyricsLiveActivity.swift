import ActivityKit
import SwiftUI
import WidgetKit

struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsActivityAttributes.self) { context in
            let style = context.state.style
            let accent = style.accentColor.swiftUIColor
            let activeColor = style.activeTextColor.swiftUIColor

            // Lock Screen, CarPlay Dashboard (iOS 26+), and Notification Center
            VStack(alignment: style.alignment.horizontalAlignment, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accent)
                        .symbolEffect(.variableColor.iterative, isActive: context.state.isPlaying)

                    Text(context.state.trackName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .contentTransition(.opacity)

                    Text("•")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.4))

                    Text(context.state.artistName)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .contentTransition(.opacity)

                    Spacer(minLength: 4)

                    Text("LyriBar")
                        .font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(accent.opacity(0.95))
                }

                VStack(alignment: style.alignment.horizontalAlignment, spacing: max(3, style.lineSpacing * 0.28)) {
                    if style.showPreviousLine && !context.state.previousLine.isEmpty {
                        Text(context.state.previousLine)
                            .id("la-prev-\(context.state.previousLine)")
                            .font(style.secondaryFont(baseSize: 12))
                            .foregroundStyle(.white.opacity(0.40))
                            .blur(radius: style.depthBlurEnabled ? 0.5 : 0)
                            .multilineTextAlignment(style.alignment.textAlignment)
                            .lineLimit(1)
                            .transition(style.transition.swiftUITransition)
                    }

                    Text(context.state.currentLine)
                        .id("la-curr-\(context.state.currentLine)")
                        .font(style.activeFont(baseSize: 17))
                        .foregroundStyle(activeColor)
                        .shadow(color: style.activeGlowEnabled ? accent.opacity(0.48) : .clear, radius: 8)
                        .multilineTextAlignment(style.alignment.textAlignment)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                        .contentTransition(.opacity)
                        .transition(style.transition.swiftUITransition)

                    if style.showNextLine && !context.state.nextLine.isEmpty {
                        Text(context.state.nextLine)
                            .id("la-next-\(context.state.nextLine)")
                            .font(style.secondaryFont(baseSize: 13))
                            .foregroundStyle(.white.opacity(0.62))
                            .multilineTextAlignment(style.alignment.textAlignment)
                            .lineLimit(1)
                            .transition(style.transition.swiftUITransition)
                    }
                }
                .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)
                .clipped()
                .animation(.spring(response: 0.46, dampingFraction: 0.84), value: context.state.currentLine)

                GeometryReader { geo in
                    let clamped = min(max(context.state.progress, 0), 1)
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                        Capsule()
                            .fill(accent)
                            .frame(width: max(0, geo.size.width * clamped))
                            .animation(.easeInOut(duration: 0.45), value: clamped)
                    }
                }
                .frame(height: 3.5)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .activityBackgroundTint(Color(red: 0.06, green: 0.07, blue: 0.10))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let style = context.state.style
            let accent = style.accentColor.swiftUIColor
            let activeColor = style.activeTextColor.swiftUIColor

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 5) {
                        Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                            .foregroundStyle(accent)
                            .font(.caption)
                            .symbolEffect(.variableColor.iterative, isActive: context.state.isPlaying)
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
                                .id("di-prev-\(context.state.previousLine)")
                                .font(style.secondaryFont(baseSize: 11))
                                .foregroundStyle(.white.opacity(0.40))
                                .lineLimit(1)
                                .multilineTextAlignment(style.alignment.textAlignment)
                                .transition(style.transition.swiftUITransition)
                        }

                        Text(context.state.currentLine)
                            .id("di-curr-\(context.state.currentLine)")
                            .font(style.activeFont(baseSize: 15))
                            .foregroundStyle(activeColor)
                            .shadow(color: style.activeGlowEnabled ? accent.opacity(0.45) : .clear, radius: 6)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .multilineTextAlignment(style.alignment.textAlignment)
                            .contentTransition(.opacity)
                            .transition(style.transition.swiftUITransition)

                        if style.showNextLine && !context.state.nextLine.isEmpty {
                            Text(context.state.nextLine)
                                .id("di-next-\(context.state.nextLine)")
                                .font(style.secondaryFont(baseSize: 12))
                                .foregroundStyle(.white.opacity(0.60))
                                .lineLimit(1)
                                .multilineTextAlignment(style.alignment.textAlignment)
                                .transition(style.transition.swiftUITransition)
                        }

                        ProgressView(value: min(max(context.state.progress, 0), 1))
                            .tint(accent)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)
                    .clipped()
                    .animation(.spring(response: 0.45, dampingFraction: 0.84), value: context.state.currentLine)
                }
            } compactLeading: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(accent)
                    .font(.caption)
                    .symbolEffect(.variableColor.iterative, isActive: context.state.isPlaying)
            } compactTrailing: {
                Text(context.state.currentLine)
                    .id("di-compact-\(context.state.currentLine)")
                    .font(.system(size: 11, weight: .semibold, design: style.fontDesign.swiftUIDesign))
                    .foregroundStyle(activeColor)
                    .lineLimit(1)
                    .frame(maxWidth: 110, alignment: .trailing)
                    .contentTransition(.opacity)
                    .transition(style.transition.swiftUITransition)
                    .clipped()
            } minimal: {
                Image(systemName: "waveform")
                    .foregroundStyle(accent)
                    .font(.caption2)
                    .symbolEffect(.variableColor.iterative, isActive: context.state.isPlaying)
            }
        }
    }
}
