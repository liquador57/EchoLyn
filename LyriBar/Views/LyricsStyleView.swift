import SwiftUI
import UIKit

struct LyricsStyleView: View {
    @EnvironmentObject private var coordinator: LyricsCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var previewIndex = 1

    private let sampleLines = [
        "I've been tryna call",
        "I've been on my own for long enough",
        "Maybe you can show me how to love, maybe",
        "I said, ooh, I'm blinded by the lights",
        "No, I can't sleep until I feel your touch"
    ]

    private var accentColorBinding: Binding<Color> {
        Binding(
            get: { coordinator.style.accentColor.swiftUIColor },
            set: { newColor in
                coordinator.style.accentColor = Self.extractRGB(from: newColor, fallback: .spotifyGreen)
            }
        )
    }

    private var activeTextColorBinding: Binding<Color> {
        Binding(
            get: { coordinator.style.activeTextColor.swiftUIColor },
            set: { newColor in
                coordinator.style.activeTextColor = Self.extractRGB(from: newColor, fallback: .pureWhite)
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    livePreviewCard
                        .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                        .listRowBackground(Color.clear)
                } header: {
                    HStack {
                        Text("Live Preview")
                        Spacer()
                        Button("Test Transition") {
                            advancePreview()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(coordinator.style.accentColor.swiftUIColor)
                        .textCase(nil)
                    }
                }

                Section("Colors") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Accent & Glow Color")
                                .font(.subheadline)
                            Spacer()
                            ColorPicker("", selection: accentColorBinding, supportsOpacity: false)
                                .labelsHidden()
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(LyricRGBColor.presets, id: \.name) { preset in
                                    let isSelected = coordinator.style.accentColor == preset.color
                                    Button {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                            coordinator.style.accentColor = preset.color
                                        }
                                    } label: {
                                        Circle()
                                            .fill(preset.color.swiftUIColor)
                                            .frame(width: 28, height: 28)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.white, lineWidth: isSelected ? 2.5 : 0)
                                                    .padding(2)
                                            )
                                            .scaleEffect(isSelected ? 1.12 : 1.0)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(preset.name)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    HStack {
                        Text("Active Lyric Text Color")
                            .font(.subheadline)
                        Spacer()
                        ColorPicker("", selection: activeTextColorBinding, supportsOpacity: false)
                            .labelsHidden()
                    }
                }

                Section("Typography & Layout") {
                    Picker("Font Style", selection: $coordinator.style.fontDesign) {
                        ForEach(LyricFontDesignOption.allCases) { design in
                            Text(design.rawValue).tag(design)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Font Weight", selection: $coordinator.style.fontWeight) {
                        ForEach(LyricFontWeightOption.allCases) { weight in
                            Text(weight.rawValue).tag(weight)
                        }
                    }

                    Picker("Alignment", selection: $coordinator.style.alignment) {
                        ForEach(LyricAlignmentOption.allCases) { align in
                            Text(align.rawValue).tag(align)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Text Size")
                            Spacer()
                            Text("\(Int((coordinator.style.fontScale * 100).rounded()))%")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $coordinator.style.fontScale, in: 0.8...1.45, step: 0.05)
                            .tint(coordinator.style.accentColor.swiftUIColor)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Line Spacing")
                            Spacer()
                            Text("\(Int(coordinator.style.lineSpacing.rounded())) pt")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $coordinator.style.lineSpacing, in: 8...24, step: 2)
                            .tint(coordinator.style.accentColor.swiftUIColor)
                    }
                }

                Section("Animation & Visual Effects") {
                    Picker("Lyric Transition", selection: $coordinator.style.transition) {
                        ForEach(LyricTransitionOption.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Depth Blur on Inactive Lines", isOn: $coordinator.style.depthBlurEnabled)
                        .tint(coordinator.style.accentColor.swiftUIColor)

                    Toggle("Active Line Neon Glow", isOn: $coordinator.style.activeGlowEnabled)
                        .tint(coordinator.style.accentColor.swiftUIColor)

                    Toggle("Ambient Motion Background", isOn: $coordinator.style.ambientMotionEnabled)
                        .tint(coordinator.style.accentColor.swiftUIColor)
                }

                Section("CarPlay & Live Activity Lines") {
                    Toggle("Show Previous Line", isOn: $coordinator.style.showPreviousLine)
                        .tint(coordinator.style.accentColor.swiftUIColor)

                    Toggle("Show Next Line", isOn: $coordinator.style.showNextLine)
                        .tint(coordinator.style.accentColor.swiftUIColor)
                }

                Section {
                    Button(role: .destructive) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                            coordinator.resetStyle()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            Text("Reset Lyrics Style to Default")
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Customize Lyrics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 2_300_000_000)
                    advancePreview()
                }
            }
        }
    }

    private var livePreviewCard: some View {
        let style = coordinator.style
        let accent = style.accentColor.swiftUIColor
        let prev = previewIndex > 0 ? sampleLines[previewIndex - 1] : ""
        let curr = sampleLines[previewIndex]
        let next = previewIndex + 1 < sampleLines.count ? sampleLines[previewIndex + 1] : ""

        return VStack(alignment: style.alignment.horizontalAlignment, spacing: max(4, style.lineSpacing * 0.45)) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(accent)
                    .symbolEffect(.variableColor.iterative)
                Text("LyriBar • CarPlay & App")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Text(style.transition.rawValue)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(accent.opacity(0.16), in: Capsule())
            }

            VStack(alignment: style.alignment.horizontalAlignment, spacing: max(3, style.lineSpacing * 0.35)) {
                if style.showPreviousLine && !prev.isEmpty {
                    Text(prev)
                        .id("prev-\(prev)")
                        .font(style.secondaryFont(baseSize: 12))
                        .foregroundStyle(.white.opacity(0.38))
                        .blur(radius: style.depthBlurEnabled ? 0.7 : 0)
                        .lineLimit(1)
                        .multilineTextAlignment(style.alignment.textAlignment)
                        .transition(style.transition.swiftUITransition)
                }

                Text(curr)
                    .id("curr-\(curr)")
                    .font(style.activeFont(baseSize: 18))
                    .foregroundStyle(style.activeTextColor.swiftUIColor)
                    .shadow(color: style.activeGlowEnabled ? accent.opacity(0.55) : .clear, radius: 10, x: 0, y: 0)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(style.alignment.textAlignment)
                    .transition(style.transition.swiftUITransition)

                if style.showNextLine && !next.isEmpty {
                    Text(next)
                        .id("next-\(next)")
                        .font(style.secondaryFont(baseSize: 13))
                        .foregroundStyle(.white.opacity(0.58))
                        .blur(radius: style.depthBlurEnabled ? 0.5 : 0)
                        .lineLimit(1)
                        .multilineTextAlignment(style.alignment.textAlignment)
                        .transition(style.transition.swiftUITransition)
                }
            }
            .frame(maxWidth: .infinity, alignment: style.alignment.frameAlignment)
            .clipped()
            .animation(.spring(response: 0.5, dampingFraction: 0.84), value: previewIndex)
        }
        .padding(16)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(red: 0.07, green: 0.08, blue: 0.11))
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: [accent.opacity(0.24), Color.clear],
                            center: .topLeading,
                            startRadius: 10,
                            endRadius: 220
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), accent.opacity(0.22), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .onTapGesture {
            advancePreview()
        }
    }

    private func advancePreview() {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.84)) {
            previewIndex = (previewIndex + 1) % sampleLines.count
        }
    }

    private static func extractRGB(from color: Color, fallback: LyricRGBColor) -> LyricRGBColor {
        let uiColor = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
            return LyricRGBColor(r: Double(r), g: Double(g), b: Double(b))
        }
        return fallback
    }
}
