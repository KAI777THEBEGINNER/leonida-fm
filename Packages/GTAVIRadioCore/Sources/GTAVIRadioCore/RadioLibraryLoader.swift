import Foundation

public struct LoadedRadioLibrary: Sendable {
    public let directoryURL: URL
    public let manifest: RadioManifest
    public let stations: [Station]
    public let missingAudioIDs: Set<String>

    public init(
        directoryURL: URL,
        manifest: RadioManifest,
        stations: [Station],
        missingAudioIDs: Set<String>
    ) {
        self.directoryURL = directoryURL
        self.manifest = manifest
        self.stations = stations
        self.missingAudioIDs = missingAudioIDs
    }

    public func audioURL(for station: Station) -> URL {
        directoryURL.appendingPathComponent(station.audioFile)
    }

    public func logoURL(for station: Station) -> URL? {
        guard let logoFile = station.logoFile else { return nil }
        let url = directoryURL.appendingPathComponent("metadata").appendingPathComponent(logoFile)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public var loadscreenURLs: [URL] {
        let metadataDir = directoryURL.appendingPathComponent("metadata", isDirectory: true)
        return manifest.loadscreens.compactMap { rel in
            let url = metadataDir.appendingPathComponent(rel)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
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
}

public struct LocalDirectoryLibraryLoader: RadioLibraryLoading {
    public init() {}

    public func load(from directoryURL: URL) throws -> LoadedRadioLibrary {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: directoryURL.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw RadioLibraryError.directoryNotFound(directoryURL.path)
        }

        // Accept either the library root itself or a parent folder that contains exactly one
        // (or the first valid) library child — e.g. dropping `GTA VI 电台/` straight into
        // iOS Files → On My iPhone → Leonida FM, which lands in .../Documents/GTA VI 电台.
        let resolvedDirectoryURL = try Self.resolveLibraryDirectory(from: directoryURL, fileManager: fm)

        let manifestURL = Self.manifestURL(in: resolvedDirectoryURL)
        let data: Data
        let manifest: RadioManifest
        do {
            data = try Data(contentsOf: manifestURL)
            manifest = try JSONDecoder().decode(RadioManifest.self, from: data)
        } catch {
            throw RadioLibraryError.invalidManifest(error.localizedDescription)
        }

        var missing: Set<String> = []
        for station in manifest.stations {
            let audioPath = resolvedDirectoryURL.appendingPathComponent(station.audioFile).path
            if !fm.fileExists(atPath: audioPath) {
                missing.insert(station.id)
            }
        }

        return LoadedRadioLibrary(
            directoryURL: resolvedDirectoryURL,
            manifest: manifest,
            stations: manifest.stations,
            missingAudioIDs: missing
        )
    }

    static func manifestURL(in directoryURL: URL) -> URL {
        directoryURL
            .appendingPathComponent("metadata", isDirectory: true)
            .appendingPathComponent("manifest.json", isDirectory: false)
    }

    /// Returns `directoryURL` when it holds `metadata/manifest.json`, otherwise the deterministically
    /// first immediate child directory that does (hidden directories are ignored).
    static func resolveLibraryDirectory(from directoryURL: URL, fileManager fm: FileManager) throws -> URL {
        if fm.fileExists(atPath: manifestURL(in: directoryURL).path) {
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
            if fm.fileExists(atPath: manifestURL(in: child).path) {
                return child
            }
        }

        throw RadioLibraryError.manifestNotFound(manifestURL(in: directoryURL).path)
    }
}
