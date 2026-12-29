import Foundation

enum SpotifyPlaybackError: LocalizedError {
    case unauthorized
    case rateLimited(retryAfter: TimeInterval)
    case httpError(Int)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "Spotify session expired. Refreshing..."
        case .rateLimited(let seconds):
            return "Spotify rate limit hit. Waiting \(Int(ceil(seconds)))s..."
        case .httpError(let code):
            return "Spotify API returned HTTP \(code)."
        case .invalidResponse:
            return "Invalid response from Spotify API."
        }
    }
}

final class SpotifyPlaybackService {
    private static let endpoint = URL(string: "https://api.spotify.com/v1/me/player/currently-playing")!

    private struct CurrentlyPlayingResponse: Decodable {
        let is_playing: Bool
        let progress_ms: Int?
        let currently_playing_type: String?
        let item: TrackItem?
    }

    private struct TrackItem: Decodable {
        let id: String?
        let name: String?
        let duration_ms: Int?
        let artists: [Artist]?
        let album: Album?
        let show: Show?
    }

    private struct Artist: Decodable {
        let name: String
    }

    private struct Album: Decodable {
        let name: String?
        let images: [AlbumImage]?
    }

    private struct Show: Decodable {
        let name: String?
    }

    private struct AlbumImage: Decodable {
        let url: String
        let width: Int?
        let height: Int?
    }

    /// Fetches the user's currently playing Spotify track with half-RTT timestamp compensation.
    /// Gracefully ignores ads and podcast episodes instead of throwing a JSON decode error.
    func fetchCurrentlyPlaying(accessToken: String) async throws -> TrackInfo? {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let requestStart = Date()
        let (data, response) = try await URLSession.shared.data(for: request)
        let requestEnd = Date()

        guard let http = response as? HTTPURLResponse else {
            throw SpotifyPlaybackError.invalidResponse
        }

        switch http.statusCode {
        case 204:
            return nil
        case 401:
            throw SpotifyPlaybackError.unauthorized
        case 429:
            let retryHeader = http.value(forHTTPHeaderField: "Retry-After")
            let retryAfter = TimeInterval(retryHeader ?? "") ?? 5.0
            throw SpotifyPlaybackError.rateLimited(retryAfter: max(1.0, retryAfter))
        case 200:
            break
        default:
            throw SpotifyPlaybackError.httpError(http.statusCode)
        }

        guard !data.isEmpty else { return nil }

        let decoded = try JSONDecoder().decode(CurrentlyPlayingResponse.self, from: data)

        // Ignore ad breaks and podcast episodes (no music lyrics available)
        if let playingType = decoded.currently_playing_type, playingType != "track" {
            return nil
        }

        guard let item = decoded.item,
              let trackName = item.name, !trackName.isEmpty else {
            return nil
        }

        // Half-RTT compensation estimates the local wall-clock time when Spotify measured progress_ms.
        let rtt = requestEnd.timeIntervalSince(requestStart)
        let syncedAt = requestStart.addingTimeInterval(rtt / 2.0)

        let artistNames = (item.artists ?? []).map(\.name).joined(separator: ", ")
        let trackID = item.id ?? "\(trackName)-\(artistNames)"

        return TrackInfo(
            id: trackID,
            name: trackName,
            artist: artistNames.isEmpty ? (item.show?.name ?? "Unknown Artist") : artistNames,
            album: item.album?.name ?? "",
            duration: TimeInterval(item.duration_ms ?? 0) / 1000.0,
            progress: TimeInterval(decoded.progress_ms ?? 0) / 1000.0,
            isPlaying: decoded.is_playing,
            syncedAt: syncedAt,
            albumArtURL: item.album?.images?.first?.url
        )
    }
}
