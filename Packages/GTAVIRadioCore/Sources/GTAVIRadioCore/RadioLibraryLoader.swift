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

    /// Local `.m4a` files always win so an offline library keeps working
    /// even when a remote mirror is configured.
    public func audioURL(for station: Station) -> URL {
        let localURL = directoryURL.appendingPathComponent(station.audioFile)
        if FileManager.default.fileExists(atPath: localURL.path) {
            return localURL
        }
        if let audioBaseURL {
            return audioBaseURL.appendingPathComponent(station.audioFile)
        }
        return localURL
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
            return "Missing metadata/manifest.json (\(path)). Run the metadata sync script or choose the \"GTA VI 电台\" folder in Settings."
        case (.en, .invalidManifest(let detail)):
            return "Corrupted station metadata: \(detail)"
        case (.zhHans, .directoryNotFound(let path)):
            return "未找到电台目录：\(path)"
        case (.zhHans, .manifestNotFound(let path)):
            return "目录中缺少 metadata/manifest.json（\(path)）。请先运行元数据同步脚本或在设置中选择「GTA VI 电台」目录。"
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

        let localMetadataDir = directoryURL.appendingPathComponent("metadata", isDirectory: true)
        let localManifestURL = localMetadataDir.appendingPathComponent("manifest.json", isDirectory: false)

        let metadataDir: URL
        let manifestURL: URL
        let usesBundled: Bool

        if fm.fileExists(atPath: localManifestURL.path) {
            metadataDir = localMetadataDir
            manifestURL = localManifestURL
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
            throw RadioLibraryError.manifestNotFound(localManifestURL.path)
        }

        let manifest: RadioManifest
        do {
            let data = try Data(contentsOf: manifestURL)
            manifest = try JSONDecoder().decode(RadioManifest.self, from: data)
        } catch {
            throw RadioLibraryError.invalidManifest(error.localizedDescription)
        }

        var missing: Set<String> = []
        if audioBaseURL == nil {
            for station in manifest.stations {
                let audioPath = directoryURL.appendingPathComponent(station.audioFile).path
                if !fm.fileExists(atPath: audioPath) {
                    missing.insert(station.id)
                }
            }
        }

        return LoadedRadioLibrary(
            directoryURL: directoryURL,
            manifest: manifest,
            stations: manifest.stations,
            missingAudioIDs: missing,
            metadataDirectoryURL: metadataDir,
            audioBaseURL: audioBaseURL,
            usesBundledMetadata: usesBundled
        )
    }
}
