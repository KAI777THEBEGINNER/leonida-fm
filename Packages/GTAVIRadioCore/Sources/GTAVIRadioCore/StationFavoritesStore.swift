import Foundation

@MainActor
public final class StationFavoritesStore {
    private let defaults: UserDefaults
    private let storageKey: String
    public private(set) var starredIDs: Set<String>

    public init(
        defaults: UserDefaults = .standard,
        storageKey: String = RadioDefaults.Keys.starredStationIDs
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        let saved = defaults.stringArray(forKey: storageKey) ?? []
        self.starredIDs = Set(saved)
    }

    public func isStarred(_ stationID: String) -> Bool {
        starredIDs.contains(stationID)
    }

    @discardableResult
    public func toggle(_ stationID: String) -> Bool {
        let nowStarred: Bool
        if starredIDs.contains(stationID) {
            starredIDs.remove(stationID)
            nowStarred = false
        } else {
            starredIDs.insert(stationID)
            nowStarred = true
        }
        persist()
        return nowStarred
    }

    public func setStarred(_ starred: Bool, for stationID: String) {
        if starred {
            starredIDs.insert(stationID)
        } else {
            starredIDs.remove(stationID)
        }
        persist()
    }

    private func persist() {
        defaults.set(Array(starredIDs).sorted(), forKey: storageKey)
    }
}
