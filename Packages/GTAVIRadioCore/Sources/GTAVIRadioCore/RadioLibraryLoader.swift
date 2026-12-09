import Foundation

public struct LoadedRadioLibrary: Sendable {
    public let directoryURL: URL
    public let manifest: RadioManifest
    public let stations: [Station]
    public let missingAudioIDs: Set<String>
    /// Where `logos/`, `loadscreens/` and `manifest.json` actually live.
    /// Either `<library>/metadata` or the app-bundled `BundledMetadata` folder.
    public let metadataDirectoryURL: URL
    /// Optional remote root that serves the same `<station.audioFile>` names.
    public let audioBaseURL: URL?
    /// True when metadata came from the app bundle instead of the library folder.
    public let usesBundledMetadata: Bool

    public init(
        directoryURL: URL,
        manifest: RadioManifest,
        stations: [Station],
        missingAudioIDs: Set<String>,
        metadataDirectoryURL: URL? = nil,
        audioBaseURL: URL? = nil,
        usesBundledMetadata: Bool = false
    ) {
        self.directoryURL = directoryURL
        self.manifest = manifest
        self.stations = stations
        self.missingAudioIDs = missingAudioIDs
        self.metadataDirectoryURL = metadataDirectoryURL
            ?? directoryURL.appendingPathComponent("metadata", isDirectory: true)
        self.audioBaseURL = audioBaseURL
        self.usesBundledMetadata = usesBundledMetadata
    }

    /// Candidate local filenames accepted for a station: canonical `Flash FM.m4a` plus
    /// upstream slug naming (`flash-fm.m4a`).
    public static func candidateLocalFilenames(for station: Station) -> [String] {
        let slugFilename = "\(station.id).m4a"
        if station.audioFile.lowercased() == slugFilename.lowercased() {
            return [station.audioFile]
        }
        return [station.audioFile, slugFilename]
    }

    public static func existingLocalAudioURL(
        for station: Station,
        in directoryURL: URL,
        fileManager fm: FileManager = .default
    ) -> URL? {
        for filename in candidateLocalFilenames(for: station) {
            let candidate = directoryURL.appendingPathComponent(filename)
            if fm.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    /// Local `.m4a` files always win so an offline library keeps working
    /// even when a remote mirror is configured.
    public func audioURL(for station: Station) -> URL {
        if let localURL = Self.existingLocalAudioURL(for: station, in: directoryURL) {
            return localURL
        }
        if let audioBaseURL {
            return audioBaseURL.appendingPathComponent(station.audioFile)
        }
        return directoryURL.appendingPathComponent(station.audioFile)
    }

    public func logoURL(for station: Station) -> URL? {
        guard let logoFile = station.logoFile else { return nil }
        let url = metadataDirectoryURL.appendingPathComponent(logoFile)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public var loadscreenURLs: [URL] {
        let fm = FileManager.default
        return manifest.loadscreens.compactMap { rel in
            let url = metadataDirectoryURL.appendingPathComponent(rel)
            return fm.fileExists(atPath: url.path) ? url : nil
        }
    }
}

public enum RadioLibraryError: LocalizedError, Sendable {
    case directoryNotFound(String)
    case manifestNotFound(String)
    case invalidManifest(String)

    public func localizedMessage(in language: ResolvedLanguage) -> String {
        switch (language, self) {
        case (.en, .directoryNotFound(let path)):
            return "Library folder not found: \(path)"
        case (.en, .manifestNotFound(let path)):
            return "Missing metadata/manifest.json (\(path)). Choose your radio library folder in Settings, or copy the \"GTA VI 电台\" folder into Leonida FM on your iPhone."
        case (.en, .invalidManifest(let detail)):
            return "Corrupted station metadata: \(detail)"
        case (.zhHans, .directoryNotFound(let path)):
            return "未找到电台目录：\(path)"
        case (.zhHans, .manifestNotFound(let path)):
            return "目录中缺少 metadata/manifest.json（\(path)）。请在设置中选择电台目录，或将「GTA VI 电台」目录拷贝到本应用文件夹。"
        case (.zhHans, .invalidManifest(let detail)):
            return "电台元数据损坏：\(detail)"
        }
    }

    public var errorDescription: String? {
        localizedMessage(in: AppLanguage.system.resolve())
    }
}

public protocol RadioLibraryLoading: Sendable {
    func load(from directoryURL: URL) throws -> LoadedRadioLibrary

    /// Load with an app-bundled metadata fallback and an optional remote audio root.
    func load(
        from directoryURL: URL,
        fallbackMetadataURL: URL?,
        audioBaseURL: URL?
    ) throws -> LoadedRadioLibrary
}

public extension RadioLibraryLoading {
    /// Default keeps simple/mock loaders compiling: they only know about one folder.
    func load(
        from directoryURL: URL,
        fallbackMetadataURL: URL?,
        audioBaseURL: URL?
    ) throws -> LoadedRadioLibrary {
        try load(from: directoryURL)
    }
}

public struct LocalDirectoryLibraryLoader: RadioLibraryLoading {
    public init() {}

    public func load(from directoryURL: URL) throws -> LoadedRadioLibrary {
        try load(from: directoryURL, fallbackMetadataURL: nil, audioBaseURL: nil)
    }

    public func load(
        from directoryURL: URL,
        fallbackMetadataURL: URL?,
        audioBaseURL: URL?
    ) throws -> LoadedRadioLibrary {
        let fm = FileManager.default

        // Accept either the library root itself or a parent folder that contains a library
        // child — e.g. dropping `GTA VI 电台/` straight into iOS Files → On My iPhone →
        // Leonida FM, which lands in .../Documents/GTA VI 电台.
        let localLibraryDirectoryURL = Self.resolveLocalLibraryDirectory(from: directoryURL, fileManager: fm)

        let metadataDir: URL
        let manifestURL: URL
        let usesBundled: Bool

        if let localLibraryDirectoryURL {
            metadataDir = localLibraryDirectoryURL.appendingPathComponent("metadata", isDirectory: true)
            manifestURL = Self.manifestURL(in: localLibraryDirectoryURL)
            usesBundled = false
        } else if let fallbackMetadataURL,
                  fm.fileExists(
                      atPath: fallbackMetadataURL
                          .appendingPathComponent("manifest.json", isDirectory: false)
                          .path
                  ) {
            // Bundled metadata lets a fresh install show all 24 stations before
            // the user has downloaded (or even created) the audio folder.
            metadataDir = fallbackMetadataURL
            manifestURL = fallbackMetadataURL.appendingPathComponent("manifest.json", isDirectory: false)
            usesBundled = true
        } else {
            var isDirectory: ObjCBool = false
            let exists = fm.fileExists(atPath: directoryURL.path, isDirectory: &isDirectory)
            guard exists, isDirectory.boolValue else {
                throw RadioLibraryError.directoryNotFound(directoryURL.path)
            }
            throw RadioLibraryError.manifestNotFound(Self.manifestURL(in: directoryURL).path)
        }

        let manifest: RadioManifest
        do {
            let data = try Data(contentsOf: manifestURL)
            manifest = try JSONDecoder().decode(RadioManifest.self, from: data)
        } catch {
            throw RadioLibraryError.invalidManifest(error.localizedDescription)
        }

        // Local metadata always wins and pins the audio root to the folder that holds it.
        // With bundled metadata the picked folder is used as-is, unless the station audio
        // actually sits in one of its immediate children.
        let resolvedDirectoryURL: URL
        if let localLibraryDirectoryURL {
            resolvedDirectoryURL = localLibraryDirectoryURL
        } else {
            resolvedDirectoryURL = Self.resolveAudioDirectory(
                from: directoryURL,
                manifest: manifest,
                fileManager: fm
            )
        }

        // A station is only missing when there is neither a local .m4a nor a remote mirror.
        var missing: Set<String> = []
        if audioBaseURL == nil {
            for station in manifest.stations {
                if LoadedRadioLibrary.existingLocalAudioURL(
                    for: station,
                    in: resolvedDirectoryURL,
                    fileManager: fm
                ) == nil {
                    missing.insert(station.id)
                }
            }
        }

        return LoadedRadioLibrary(
            directoryURL: resolvedDirectoryURL,
            manifest: manifest,
            stations: manifest.stations,
            missingAudioIDs: missing,
            metadataDirectoryURL: metadataDir,
            audioBaseURL: audioBaseURL,
            usesBundledMetadata: usesBundled
        )
    }

    static func manifestURL(in directoryURL: URL) -> URL {
        directoryURL
            .appendingPathComponent("metadata", isDirectory: true)
            .appendingPathComponent("manifest.json", isDirectory: false)
    }

    /// Returns `directoryURL` when it holds `metadata/manifest.json`, otherwise the deterministically
    /// first immediate child directory that does (hidden directories are ignored).
    static func resolveLocalLibraryDirectory(from directoryURL: URL, fileManager fm: FileManager) -> URL? {
        if fm.fileExists(atPath: manifestURL(in: directoryURL).path) {
            return directoryURL
        }

        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: directoryURL.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return nil }

        let children = (try? fm.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let sortedChildren = children.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }

        for child in sortedChildren {
            var childIsDirectory: ObjCBool = false
            guard fm.fileExists(atPath: child.path, isDirectory: &childIsDirectory),
                  childIsDirectory.boolValue else { continue }
            if fm.fileExists(atPath: manifestURL(in: child).path) {
                return child
            }
        }

        return nil
    }

    /// Picks the folder whose `.m4a` files belong to this manifest: `directoryURL` itself, then its
    /// deterministically first immediate child directory that holds at least one station audio file.
    /// This covers `Documents/Flash FM.m4a` and `Documents/GTA VI 电台/Flash FM.m4a` alike.
    static func resolveAudioDirectory(
        from directoryURL: URL,
        manifest: RadioManifest,
        fileManager fm: FileManager
    ) -> URL {
        func holdsStationAudio(_ url: URL) -> Bool {
            manifest.stations.contains {
                LoadedRadioLibrary.existingLocalAudioURL(for: $0, in: url, fileManager: fm) != nil
            }
        }

        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: directoryURL.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return directoryURL }
        if holdsStationAudio(directoryURL) {
            return directoryURL
        }

        let children = (try? fm.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let sortedChildren = children.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }

        for child in sortedChildren {
            var childIsDirectory: ObjCBool = false
            guard fm.fileExists(atPath: child.path, isDirectory: &childIsDirectory),
                  childIsDirectory.boolValue else { continue }
            if holdsStationAudio(child) {
                return child
            }
        }

        return directoryURL
    }
}
