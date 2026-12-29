import Foundation
import WidgetKit

struct SharedLyricsSnapshot: Codable, Equatable {
    let track: TrackInfo?
    let lines: [LyricLine]
    let syncOffset: TimeInterval
    let updatedAt: Date
    let statusMessage: String?
    let style: LyricStyleSettings

    init(
        track: TrackInfo?,
        lines: [LyricLine],
        syncOffset: TimeInterval,
        updatedAt: Date,
        statusMessage: String?,
        style: LyricStyleSettings = .default
    ) {
        self.track = track
        self.lines = lines
        self.syncOffset = syncOffset
        self.updatedAt = updatedAt
        self.statusMessage = statusMessage
        self.style = style
    }

    static let empty = SharedLyricsSnapshot(
        track: nil,
        lines: [],
        syncOffset: 0,
        updatedAt: Date(),
        statusMessage: "Open LyriBar to sync",
        style: .default
    )
}

final class SharedLyricsStore {
    static let shared = SharedLyricsStore()

    static let defaultAppGroupID = "group.com.lyribar.shared"
    static let widgetKind = "CarPlayLyricsWidget"
    private static let snapshotKey = "lyribar.shared.snapshot.v2"
    private static let styleKey = "lyribar.shared.style.v1"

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

        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    func save(_ snapshot: SharedLyricsSnapshot, reloadWidget: Bool = true) {
        let encoder = JSONEncoder()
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
            return SharedLyricsSnapshot(
                track: nil,
                lines: [],
                syncOffset: 0,
                updatedAt: Date(),
                statusMessage: "Open LyriBar to sync",
                style: loadStyle()
            )
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return (try? decoder.decode(SharedLyricsSnapshot.self, from: data)) ?? .empty
    }

    func saveStyle(_ style: LyricStyleSettings) {
        if let data = try? JSONEncoder().encode(style) {
            defaults.set(data, forKey: Self.styleKey)
            UserDefaults.standard.set(data, forKey: Self.styleKey)
        }
    }

    func loadStyle() -> LyricStyleSettings {
        if let data = defaults.data(forKey: Self.styleKey),
           let decoded = try? JSONDecoder().decode(LyricStyleSettings.self, from: data) {
            return decoded
        }
        if let data = UserDefaults.standard.data(forKey: Self.styleKey),
           let decoded = try? JSONDecoder().decode(LyricStyleSettings.self, from: data) {
            return decoded
        }
        return .default
    }

    func clear(reloadWidget: Bool = true) {
        defaults.removeObject(forKey: Self.snapshotKey)
        if reloadWidget {
            WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
        }
    }
}
