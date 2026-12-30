import Foundation
import SwiftUI

enum LyricFontDesignOption: String, Codable, CaseIterable, Identifiable, Hashable {
    case standard = "Default"
    case rounded = "Rounded"
    case serif = "Serif"
    case monospaced = "Mono"

    var id: String { rawValue }

    var swiftUIDesign: Font.Design {
        switch self {
        case .standard: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        }
    }
}

enum LyricFontWeightOption: String, Codable, CaseIterable, Identifiable, Hashable {
    case medium = "Medium"
    case semibold = "Semibold"
    case bold = "Bold"
    case heavy = "Heavy"

    var id: String { rawValue }

    var swiftUIWeight: Font.Weight {
        switch self {
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }
}

enum LyricAlignmentOption: String, Codable, CaseIterable, Identifiable, Hashable {
    case leading = "Left"
    case center = "Center"
    case trailing = "Right"

    var id: String { rawValue }

    var horizontalAlignment: HorizontalAlignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    var textAlignment: TextAlignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    var frameAlignment: Alignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }
}

enum LyricTransitionOption: String, Codable, CaseIterable, Identifiable, Hashable {
    case glide = "Glide"
    case fade = "Fade"
    case zoom = "Zoom"

    var id: String { rawValue }

    var swiftUITransition: AnyTransition {
        switch self {
        case .glide:
            return .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity)
            )
        case .fade:
            return .opacity
        case .zoom:
            return .asymmetric(
                insertion: .scale(scale: 0.90).combined(with: .opacity),
                removal: .scale(scale: 1.06).combined(with: .opacity)
            )
        }
    }
}

struct LyricRGBColor: Codable, Equatable, Hashable {
    var r: Double
    var g: Double
    var b: Double

    var swiftUIColor: Color {
        Color(red: r, green: g, blue: b)
    }

    static let spotifyGreen = LyricRGBColor(r: 0.114, g: 0.725, b: 0.329)
    static let pureWhite = LyricRGBColor(r: 1.0, g: 1.0, b: 1.0)
    static let electricCyan = LyricRGBColor(r: 0.220, g: 0.741, b: 0.973)
    static let neonViolet = LyricRGBColor(r: 0.659, g: 0.333, b: 0.969)
    static let sunsetAmber = LyricRGBColor(r: 0.984, g: 0.573, b: 0.235)
    static let rosePink = LyricRGBColor(r: 0.957, g: 0.247, b: 0.369)
    static let mintTeal = LyricRGBColor(r: 0.176, g: 0.831, b: 0.749)

    static let presets: [(name: String, color: LyricRGBColor)] = [
        ("Spotify", .spotifyGreen),
        ("White", .pureWhite),
        ("Cyan", .electricCyan),
        ("Violet", .neonViolet),
        ("Amber", .sunsetAmber),
        ("Rose", .rosePink),
        ("Mint", .mintTeal)
    ]
}

struct LyricStyleSettings: Codable, Equatable, Hashable {
    var accentColor: LyricRGBColor = .spotifyGreen
    var activeTextColor: LyricRGBColor = .pureWhite
    var fontDesign: LyricFontDesignOption = .rounded
    var fontWeight: LyricFontWeightOption = .bold
    var fontScale: Double = 1.0
    var lineSpacing: Double = 14.0
    var alignment: LyricAlignmentOption = .leading
    var transition: LyricTransitionOption = .glide
    var depthBlurEnabled: Bool = true
    var activeGlowEnabled: Bool = true
    var ambientMotionEnabled: Bool = true
    var showPreviousLine: Bool = true
    var showNextLine: Bool = true

    static let `default` = LyricStyleSettings()

    func activeFont(baseSize: CGFloat) -> Font {
        .system(
            size: max(11, baseSize * fontScale),
            weight: fontWeight.swiftUIWeight,
            design: fontDesign.swiftUIDesign
        )
    }

    func secondaryFont(baseSize: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(
            size: max(10, baseSize * min(max(fontScale, 0.85), 1.25)),
            weight: weight,
            design: fontDesign.swiftUIDesign
        )
    }
}
