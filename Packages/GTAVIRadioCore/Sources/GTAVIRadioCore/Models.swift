import Foundation

public enum StationCategory: String, Codable, Sendable, CaseIterable {
    case music
    case talk
}

public enum ResolvedLanguage: String, Equatable, Sendable {
    case en
    case zhHans
}

public enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case system
    case en
    case zhHans

    public var id: Self { self }

    public func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> ResolvedLanguage {
        switch self {
        case .en:
            return .en
        case .zhHans:
            return .zhHans
        case .system:
            if let primary = preferredLanguages.first?.lowercased(), primary.hasPrefix("zh") {
                return .zhHans
            }
            return .en
        }
    }
}

public enum StationTab: String, CaseIterable, Identifiable, Sendable {
    case all
    case starred

    public var id: Self { self }

    public func displayName(in language: ResolvedLanguage) -> String {
        switch (language, self) {
        case (.en, .all):
            return "All"
        case (.en, .starred):
            return "Liked"
        case (.zhHans, .all):
            return "全部"
        case (.zhHans, .starred):
            return "收藏"
        }
    }

    public var displayName: String {
        displayName(in: .zhHans)
    }
}

public enum StationSortOrder: String, CaseIterable, Codable, Identifiable, Sendable {
    case featured
    case alphabetical

    public var id: Self { self }

    public func displayName(in language: ResolvedLanguage) -> String {
        switch (language, self) {
        case (.en, .featured):
            return "Featured"
        case (.en, .alphabetical):
            return "A–Z"
        case (.zhHans, .featured):
            return "主打-普通"
        case (.zhHans, .alphabetical):
            return "A–Z"
        }
    }

    public var displayName: String {
        displayName(in: .zhHans)
    }
}

public struct SkipRange: Codable, Equatable, Hashable, Sendable {
    public let start: Double
    public let end: Double

    public init(start: Double, end: Double) {
        self.start = start
        self.end = end
    }
}

public struct TrackEntry: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let start: Double
    public let end: Double?
    public let title: String
    public let artist: String?

    public init(start: Double, end: Double? = nil, title: String, artist: String? = nil) {
        self.start = start
        self.end = end
        self.title = title
        self.artist = artist
    }

    public var id: String {
        "\(Int(start.rounded()))-\(title)"
    }

    public var displayText: String {
        if let artist, !artist.isEmpty {
            return "\(title) - \(artist)"
        }
        return title
    }

    public var formattedStartTime: String {
        Self.formatTimestamp(start)
    }

    public static func formatTimestamp(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }
}

public struct Station: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let category: StationCategory
    public let audioFile: String
    public let logoFile: String?
    public let duration: Double
    public let hosts: String?
    public let genre: String?
    public let skips: [SkipRange]
    public let tracks: [TrackEntry]

    public init(
        id: String,
        name: String,
        category: StationCategory,
        audioFile: String,
        logoFile: String? = nil,
        duration: Double,
        hosts: String? = nil,
        genre: String? = nil,
        skips: [SkipRange] = [],
        tracks: [TrackEntry] = []
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.audioFile = audioFile
        self.logoFile = logoFile
        self.duration = duration
        self.hosts = hosts
        self.genre = genre
        self.skips = skips
        self.tracks = tracks
    }

    public func matches(searchQuery query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        if name.localizedCaseInsensitiveContains(needle) { return true }
        let localizedZh = RadioStrings.localizedStationName(id: id, fallbackName: name, in: .zhHans)
        if localizedZh.localizedCaseInsensitiveContains(needle) { return true }
        if let hosts, hosts.localizedCaseInsensitiveContains(needle) { return true }
        if let genre, genre.localizedCaseInsensitiveContains(needle) { return true }
        return tracks.contains {
            $0.title.localizedCaseInsensitiveContains(needle)
                || ($0.artist?.localizedCaseInsensitiveContains(needle) ?? false)
        }
    }
}

public struct RadioManifest: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let syncedAt: String
    public let sourceRepo: String
    public let clockEpochSeconds: Double
    public let loadscreens: [String]
    public let stations: [Station]

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case syncedAt
        case sourceRepo
        case clockEpochSeconds
        case loadscreens
        case stations
    }

    public init(
        schemaVersion: Int,
        syncedAt: String,
        sourceRepo: String,
        clockEpochSeconds: Double,
        loadscreens: [String] = [],
        stations: [Station]
    ) {
        self.schemaVersion = schemaVersion
        self.syncedAt = syncedAt
        self.sourceRepo = sourceRepo
        self.clockEpochSeconds = clockEpochSeconds
        self.loadscreens = loadscreens
        self.stations = stations
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        self.syncedAt = try container.decode(String.self, forKey: .syncedAt)
        self.sourceRepo = try container.decode(String.self, forKey: .sourceRepo)
        self.clockEpochSeconds = try container.decode(Double.self, forKey: .clockEpochSeconds)
        self.loadscreens = try container.decodeIfPresent([String].self, forKey: .loadscreens) ?? []
        self.stations = try container.decode([Station].self, forKey: .stations)
    }
}

public enum AnalogGrainLevel: String, CaseIterable, Codable, Identifiable, Sendable {
    case off
    case subtle
    case rich

    public var id: Self { self }

    public func displayName(in language: ResolvedLanguage) -> String {
        switch (language, self) {
        case (.en, .off):
            return "Off"
        case (.en, .subtle):
            return "Subtle"
        case (.en, .rich):
            return "Rich"
        case (.zhHans, .off):
            return "关"
        case (.zhHans, .subtle):
            return "轻微"
        case (.zhHans, .rich):
            return "明显"
        }
    }

    public var displayName: String {
        displayName(in: .zhHans)
    }
}

public enum HeroFontStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case mrDafoe
    case pricedown

    public var id: Self { self }

    public func displayName(in language: ResolvedLanguage) -> String {
        switch (language, self) {
        case (.en, .mrDafoe):
            return "Mr Dafoe · 80s Script"
        case (.en, .pricedown):
            return "Pricedown · Classic GTA"
        case (.zhHans, .mrDafoe):
            return "Mr Dafoe · 80s 霓虹手写"
        case (.zhHans, .pricedown):
            return "Pricedown · GTA 经典标志"
        }
    }

    public var displayName: String {
        displayName(in: .zhHans)
    }
}

public enum ClockTimeFormat: String, CaseIterable, Codable, Identifiable, Sendable {
    case twentyFourHour = "24h"
    case twelveHour = "12h"

    public var id: Self { self }
}

public struct BroadcastScheduleItem: Identifiable, Equatable, Sendable {
    public let cycleOffset: Int
    public let track: TrackEntry

    public var id: String { "\(cycleOffset):\(track.id)" }

    public init(cycleOffset: Int, track: TrackEntry) {
        self.cycleOffset = cycleOffset
        self.track = track
    }
}

public enum RadioDefaults {
    public static var defaultLibraryPath: String {
        #if os(iOS)
        // On iOS the app's Documents folder is visible in Files → On My iPhone → Leonida FM,
        // so the archive can be dropped in without a folder picker round trip.
        // (`homeDirectoryForCurrentUser` is macOS-only, hence the NSHomeDirectory fallback.)
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.path
            ?? (NSHomeDirectory() as NSString).appendingPathComponent("Documents")
        #else
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Music/Leonida FM", isDirectory: true)
            .path
        #endif
    }

    public enum Keys {
        public static let libraryPath = "gta_vi_radio.library_path"
        public static let libraryBookmark = "gta_vi_radio.library_bookmark"
        public static let volume = "gta_vi_radio.volume"
        public static let isMuted = "gta_vi_radio.is_muted"
        public static let grainLevel = "gta_vi_radio.grain_level"
        public static let tuningStaticEnabled = "gta_vi_radio.tuning_static_enabled"
        public static let lastStationID = "gta_vi_radio.last_station_id"
        public static let selectedTab = "gta_vi_radio.selected_tab"
        public static let sortOrder = "gta_vi_radio.sort_order"
        public static let starredStationIDs = "gta_vi_radio.starred_station_ids"
        public static let language = "gta_vi_radio.language"
        public static let heroFontStyle = "gta_vi_radio.hero_font_style"
        public static let remoteAudioBaseURL = "gta_vi_radio.remote_audio_base_url"
        public static let clockTimeFormat = "gta_vi_radio.clock_time_format"
    }
}
