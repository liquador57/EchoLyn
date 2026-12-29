import Foundation
import WidgetKit

struct SharedLyricsSnapshot: Codable, Equatable {
    let track: TrackInfo?
    let lines: [LyricLine]
    let syncOffset: TimeInterval
    let updatedAt: Date
    let statusMessage: String?

    static let empty = SharedLyricsSnapshot(
        track: nil,
        lines: [],
        syncOffset: 0,
        updatedAt: Date(),
        statusMessage: "Open EchoLyn to sync"
    )
}

final class SharedLyricsStore {
    static let shared = SharedLyricsStore()

    static let appGroupID = "group.com.echolyn.shared"
    static let widgetKind = "CarPlayLyricsWidget"
    private static let snapshotKey = "echolyn.shared.snapshot.v1"

    private let defaults: UserDefaults
    let isUsingAppGroup: Bool

    private init() {
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) != nil,
           let groupDefaults = UserDefaults(suiteName: Self.appGroupID) {
            self.defaults = groupDefaults
            self.isUsingAppGroup = true
        } else {
            self.defaults = .standard
            self.isUsingAppGroup = false
        }
    }

    func save(_ snapshot: SharedLyricsSnapshot, reloadWidget: Bool = true) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(snapshot) {
            defaults.set(data, forKey: Self.snapshotKey)
        }
        if reloadWidget {
            WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
        }
    }

    func load() -> SharedLyricsSnapshot {
        guard let data = defaults.data(forKey: Self.snapshotKey) else {
            return .empty
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(SharedLyricsSnapshot.self, from: data)) ?? .empty
    }

    func clear(reloadWidget: Bool = true) {
        defaults.removeObject(forKey: Self.snapshotKey)
        if reloadWidget {
            WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
        }
    }
}
