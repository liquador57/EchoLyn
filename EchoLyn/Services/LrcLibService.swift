import Foundation

enum LyricsFetchResult: Equatable {
    case synced([LyricLine])
    case plain(String)
    case notFound
}

actor LrcLibService {
    private var cache: [String: LyricsFetchResult] = [:]

    private struct LrcLibRecord: Decodable {
        let id: Int?
        let trackName: String?
        let artistName: String?
        let albumName: String?
        let duration: Double?
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
    }

    func fetchLyrics(for track: TrackInfo) async -> LyricsFetchResult {
        if let cached = cache[track.id] {
            return cached
        }

        // 1. Direct match via /api/get
        if let exact = await fetchExact(track: track) {
            let parsed = convert(record: exact)
            if case .synced = parsed {
                cache[track.id] = parsed
                return parsed
            }
        }

        // 2. Fallback search via /api/search picking closest duration with synced lyrics
        if let searched = await searchClosest(track: track) {
            let parsed = convert(record: searched)
            cache[track.id] = parsed
            return parsed
        }

        cache[track.id] = .notFound
        return .notFound
    }

    func clearCache() {
        cache.removeAll()
    }

    // MARK: - Private API Calls

    private func fetchExact(track: TrackInfo) async -> LrcLibRecord? {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        var items = [
            URLQueryItem(name: "track_name", value: track.name),
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "duration", value: String(Int(track.duration.rounded())))
        ]
        if !track.album.isEmpty {
            items.append(URLQueryItem(name: "album_name", value: track.album))
        }
        components?.queryItems = items

        guard let url = components?.url else { return nil }
        guard let data = await performGET(url: url) else { return nil }
        return try? JSONDecoder().decode(LrcLibRecord.self, from: data)
    }

    private func searchClosest(track: TrackInfo) async -> LrcLibRecord? {
        let primaryArtist = track.artist.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces) ?? track.artist

        var components = URLComponents(string: "https://lrclib.net/api/search")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: track.name),
            URLQueryItem(name: "artist_name", value: primaryArtist)
        ]

        guard let url = components?.url,
              let data = await performGET(url: url),
              let results = try? JSONDecoder().decode([LrcLibRecord].self, from: data),
              !results.isEmpty else {
            return nil
        }

        let syncedCandidates = results.filter { record in
            if let synced = record.syncedLyrics, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
            return false
        }

        let pool = syncedCandidates.isEmpty ? results : syncedCandidates
        return pool.min { lhs, rhs in
            let lhsDiff = abs((lhs.duration ?? track.duration) - track.duration)
            let rhsDiff = abs((rhs.duration ?? track.duration) - track.duration)
            return lhsDiff < rhsDiff
        }
    }

    private func performGET(url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue("EchoLyn/1.0.0 (CarPlay Synced Lyrics)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }

    private func convert(record: LrcLibRecord) -> LyricsFetchResult {
        if let synced = record.syncedLyrics,
           !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let lines = LRCParser.parse(synced)
            if !lines.isEmpty {
                return .synced(lines)
            }
        }
        if let plain = record.plainLyrics,
           !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .plain(plain)
        }
        return .notFound
    }
}
