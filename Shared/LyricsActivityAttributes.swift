import ActivityKit
import Foundation

struct LyricsActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var trackName: String
        var artistName: String
        var previousLine: String
        var currentLine: String
        var nextLine: String
        var isPlaying: Bool
        var progress: Double
        var style: LyricStyleSettings = .default
    }

    var sessionID: String
}
