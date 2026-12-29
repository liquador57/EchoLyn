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
        statusMessage: "Open LyriBar to sync"
    )
}

final class SharedLyricsStore {
    static let shared = SharedLyricsStore()

    static let defaultAppGroupID = "group.com.lyribar.shared"
    static let widgetKind = "CarPlayLyricsWidget"
    private static let snapshotKey = "lyribar.shared.snapshot.v1"

    private let defaults: UserDefaults
    let isUsingAppGroup: Bool
    let activeAppGroupID: String

    private init() {
        // Resolve App Group from Info.plist first so SideStore / AltStore rewritten group IDs work automatically.
        let candidates = Self.candidateAppGroupIDs()
        var resolvedDefaults: UserDefaults?
        var resolvedGroupID: String?

        for groupID in candidates {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil,
               let groupDefaults = UserDefaults(suiteName: groupID) {
                resolvedDefaults = groupDefaults
                resolvedGroupID = groupID
                break
            }
        }

        if let groupDefaults = resolvedDefaults, let groupID = resolvedGroupID {
            self.defaults = groupDefaults
            self.isUsingAppGroup = true
            self.activeAppGroupID = groupID
        } else {
            self.defaults = .standard
            self.isUsingAppGroup = false
            self.activeAppGroupID = "Standard Fallback"
        }
    }

    private static func candidateAppGroupIDs() -> [String] {
        var ids: [String] = []
        if let altGroups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            ids.append(contentsOf: altGroups.filter { !$0.isEmpty })
        }
        if let configured = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String,
           !configured.isEmpty {
            ids.append(configured)
        }
        ids.append(defaultAppGroupID)

        // Preserve order while removing duplicates
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    func save(_ snapshot: SharedLyricsSnapshot, reloadWidget: Bool = true) {
        let encoder = JSONEncoder()
        // Use full Double secondsSince1970 precision (avoid .iso8601 which truncates sub-second timestamps)
        encoder.dateEncodingStrategy = .secondsSince1970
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
        decoder.dateDecodingStrategy = .secondsSince1970
        return (try? decoder.decode(SharedLyricsSnapshot.self, from: data)) ?? .empty
    }

    func clear(reloadWidget: Bool = true) {
        defaults.removeObject(forKey: Self.snapshotKey)
        if reloadWidget {
            WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
        }
    }
}
