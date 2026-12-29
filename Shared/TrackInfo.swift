import Foundation

struct TrackInfo: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let progress: TimeInterval
    let isPlaying: Bool
    let syncedAt: Date
    let albumArtURL: String?

    /// Computes interpolated playback position using the local clock and optional lyric sync offset.
    func interpolatedProgress(at date: Date = Date(), offset: TimeInterval = 0) -> TimeInterval {
        let elapsed = isPlaying ? max(0, date.timeIntervalSince(syncedAt)) : 0
        let raw = progress + elapsed + offset
        guard duration > 0 else { return max(0, raw) }
        return min(max(0, raw), duration)
    }

    /// Returns playback progress normalized to `0.0...1.0`.
    func normalizedProgress(at date: Date = Date(), offset: TimeInterval = 0) -> Double {
        guard duration > 0 else { return 0 }
        let current = interpolatedProgress(at: date, offset: offset)
        return min(max(0, current / duration), 1.0)
    }
}
