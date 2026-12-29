import Foundation

enum LyricsFetchResult: Equatable {
    case synced([LyricLine])
    case plain(String)
    case instrumental
    case notFound
    case networkError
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

    private enum FetchResponse {
        case success(Data)
        case notFound
        case networkError
    }

    func fetchLyrics(for track: TrackInfo) async -> LyricsFetchResult {
        if let cached = cache[track.id] {
            return cached
        }

        let primaryArtist = Self.primaryArtist(from: track.artist)
        var sawNetworkError = false

        // 1. Direct exact signature match via /api/get
        let exactResp = await fetchExact(track: track, artist: primaryArtist)
        switch exactResp {
        case .success(let data):
            if let record = try? JSONDecoder().decode(LrcLibRecord.self, from: data) {
                let parsed = convert(record: record)
                if case .synced = parsed {
                    cache[track.id] = parsed
                    return parsed
                }
                if case .instrumental = parsed {
                    cache[track.id] = parsed
                    return parsed
                }
            }
        case .networkError:
            sawNetworkError = true
        case .notFound:
            break
        }

        // 2. Search fallback via /api/search with original track name
        let searchResp = await searchClosest(trackName: track.name, artist: primaryArtist, targetDuration: track.duration)
        switch searchResp {
        case .found(let record):
            let parsed = convert(record: record)
            if case .synced = parsed {
                cache[track.id] = parsed
                return parsed
            }
            if case .instrumental = parsed {
                cache[track.id] = parsed
                return parsed
            }
            if case .plain = parsed {
                // Keep plain as fallback only if cleaned search also doesn't find synced lyrics
                let cleanedName = Self.cleanTrackName(track.name)
                if cleanedName != track.name,
                   case .found(let cleanedRecord) = await searchClosest(trackName: cleanedName, artist: primaryArtist, targetDuration: track.duration) {
                    let cleanedParsed = convert(record: cleanedRecord)
                    if case .synced = cleanedParsed {
                        cache[track.id] = cleanedParsed
                        return cleanedParsed
                    }
                }
                cache[track.id] = parsed
                return parsed
            }
        case .networkError:
            sawNetworkError = true
        case .none:
            break
        }

        // 3. Cleaned title search fallback (strips "(Remastered)", "(feat. ...)", "- Radio Edit")
        let cleanedName = Self.cleanTrackName(track.name)
        if cleanedName != track.name {
            switch await searchClosest(trackName: cleanedName, artist: primaryArtist, targetDuration: track.duration) {
            case .found(let record):
                let parsed = convert(record: record)
                cache[track.id] = parsed
                return parsed
            case .networkError:
                sawNetworkError = true
            case .none:
                break
            }
        }

        // Never permanently cache transient offline/tunnel failures so the next poll retries automatically
        if sawNetworkError {
            return .networkError
        }

        cache[track.id] = .notFound
        return .notFound
    }

    func clearCache() {
        cache.removeAll()
    }

    // MARK: - Private API Calls

    private enum SearchOutcome {
        case found(LrcLibRecord)
        case none
        case networkError
    }

    private func fetchExact(track: TrackInfo, artist: String) async -> FetchResponse {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        var items = [
            URLQueryItem(name: "track_name", value: track.name),
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "duration", value: String(Int(track.duration.rounded())))
        ]
        if !track.album.isEmpty {
            items.append(URLQueryItem(name: "album_name", value: track.album))
        }
        components?.queryItems = items

        guard let url = components?.url else { return .notFound }
        return await performGET(url: url)
    }

    private func searchClosest(trackName: String, artist: String, targetDuration: TimeInterval) async -> SearchOutcome {
        var components = URLComponents(string: "https://lrclib.net/api/search")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: trackName),
            URLQueryItem(name: "artist_name", value: artist)
        ]

        guard let url = components?.url else { return .none }

        switch await performGET(url: url) {
        case .networkError:
            return .networkError
        case .notFound:
            return .none
        case .success(let data):
            guard let results = try? JSONDecoder().decode([LrcLibRecord].self, from: data),
                  !results.isEmpty else {
                return .none
            }

            // Prefer records within 15 seconds of Spotify's track duration so remixes/live cuts don't desync
            let durationMatched = results.filter { record in
                guard targetDuration > 0, let d = record.duration else { return true }
                return abs(d - targetDuration) <= 15.0
            }
            let candidates = durationMatched.isEmpty ? results : durationMatched

            let syncedCandidates = candidates.filter { record in
                if let synced = record.syncedLyrics,
                   !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return true
                }
                return false
            }

            let pool = syncedCandidates.isEmpty ? candidates : syncedCandidates
            guard let best = pool.min(by: { lhs, rhs in
                let lhsDiff = abs((lhs.duration ?? targetDuration) - targetDuration)
                let rhsDiff = abs((rhs.duration ?? targetDuration) - targetDuration)
                return lhsDiff < rhsDiff
            }) else {
                return .none
            }
            return .found(best)
        }
    }

    private func performGET(url: URL) async -> FetchResponse {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue("LyriBar/1.0.0 (https://github.com/liquador57/LyriBar)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .networkError
            }
            if http.statusCode == 200 {
                return .success(data)
            }
            if http.statusCode == 404 {
                return .notFound
            }
            return .networkError
        } catch {
            return .networkError
        }
    }

    private func convert(record: LrcLibRecord) -> LyricsFetchResult {
        if record.instrumental == true {
            return .instrumental
        }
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

    private static func primaryArtist(from artist: String) -> String {
        artist.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces) ?? artist
    }

    /// Removes common Spotify suffixes like "(Remastered 2011)", "[Live]", or " - Radio Edit".
    private static func cleanTrackName(_ name: String) -> String {
        let withoutBrackets = name.replacingOccurrences(
            of: #"\s*[\(\[].*?[\)\]]"#,
            with: "",
            options: .regularExpression
        )
        let primary = withoutBrackets.components(separatedBy: " - ").first ?? withoutBrackets
        return primary.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
