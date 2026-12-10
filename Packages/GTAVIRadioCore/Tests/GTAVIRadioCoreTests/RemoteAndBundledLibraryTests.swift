import Foundation
import os
import XCTest
@testable import GTAVIRadioCore

private enum LibraryFixture {
    static let manifestJSON = """
    {
      "schemaVersion": 1,
      "syncedAt": "2026-01-01T00:00:00Z",
      "sourceRepo": "ShrikarT/gta-radio-player",
      "clockEpochSeconds": 1735689600,
      "loadscreens": ["loadscreens/01.webp"],
      "stations": [
        {
          "id": "flash-fm",
          "name": "Flash FM",
          "category": "music",
          "audioFile": "Flash FM.m4a",
          "logoFile": "logos/flash-fm.png",
          "duration": 19645.289,
          "hosts": "Robyn and Alex Consani",
          "skips": [],
          "tracks": [
            { "start": 0, "end": 187, "title": "HOT TO GO!", "artist": "Chappell Roan" }
          ]
        }
      ]
    }
    """

    static func makeTempDirectory(_ label: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("LeonidaFMTests-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func writeMetadata(into root: URL) throws {
        let fm = FileManager.default
        let logos = root.appendingPathComponent("logos", isDirectory: true)
        let loadscreens = root.appendingPathComponent("loadscreens", isDirectory: true)
        try fm.createDirectory(at: logos, withIntermediateDirectories: true)
        try fm.createDirectory(at: loadscreens, withIntermediateDirectories: true)
        try Data("png".utf8).write(to: logos.appendingPathComponent("flash-fm.png"))
        try Data("webp".utf8).write(to: loadscreens.appendingPathComponent("01.webp"))
        try Data(manifestJSON.utf8).write(to: root.appendingPathComponent("manifest.json"))
    }

    static func writeMetadataIntoLibrary(_ root: URL) throws {
        let metadata = root.appendingPathComponent("metadata", isDirectory: true)
        try FileManager.default.createDirectory(at: metadata, withIntermediateDirectories: true)
        try writeMetadata(into: metadata)
    }

    static func remove(_ urls: [URL]) {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

final class BundledMetadataLibraryTests: XCTestCase {
    private var tempURLs: [URL] = []

    override func tearDown() async throws {
        LibraryFixture.remove(tempURLs)
        tempURLs = []
    }

    private func makeTempDirectory(_ label: String) throws -> URL {
        let url = try LibraryFixture.makeTempDirectory(label)
        tempURLs.append(url)
        return url
    }

    func testBundledMetadataFallbackLoadsWithoutLibraryFolder() throws {
        let bundledDir = try makeTempDirectory("bundled")
        try LibraryFixture.writeMetadata(into: bundledDir)

        let missingLibraryDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LeonidaFMTests-missing-\(UUID().uuidString)", isDirectory: true)
        tempURLs.append(missingLibraryDir)
        XCTAssertFalse(FileManager.default.fileExists(atPath: missingLibraryDir.path))

        let loader = LocalDirectoryLibraryLoader()

        // No fallback: unchanged legacy behavior.
        XCTAssertThrowsError(try loader.load(from: missingLibraryDir)) { error in
            guard let libraryError = error as? RadioLibraryError else {
                return XCTFail("Unexpected error type: \(error)")
            }
            guard case .directoryNotFound = libraryError else {
                return XCTFail("Expected directoryNotFound, got \(libraryError)")
            }
        }

        // With bundled metadata: works even though the library folder does not exist yet.
        let library = try loader.load(
            from: missingLibraryDir,
            fallbackMetadataURL: bundledDir,
            audioBaseURL: nil
        )

        XCTAssertTrue(library.usesBundledMetadata)
        XCTAssertEqual(library.stations.count, 1)
        XCTAssertEqual(library.metadataDirectoryURL.standardizedFileURL, bundledDir.standardizedFileURL)
        XCTAssertEqual(library.directoryURL.standardizedFileURL, missingLibraryDir.standardizedFileURL)

        let station = try XCTUnwrap(library.stations.first)
        XCTAssertEqual(station.id, "flash-fm")
        XCTAssertEqual(library.missingAudioIDs, [station.id])

        let logoURL = try XCTUnwrap(library.logoURL(for: station))
        XCTAssertEqual(
            logoURL.standardizedFileURL,
            bundledDir.appendingPathComponent("logos/flash-fm.png").standardizedFileURL
        )

        XCTAssertEqual(library.loadscreenURLs.count, 1)
        XCTAssertEqual(
            library.loadscreenURLs.first?.standardizedFileURL,
            bundledDir.appendingPathComponent("loadscreens/01.webp").standardizedFileURL
        )

        // No remote base URL: the local (missing) path is reported.
        XCTAssertEqual(
            library.audioURL(for: station).standardizedFileURL,
            missingLibraryDir.appendingPathComponent("Flash FM.m4a").standardizedFileURL
        )
    }

    func testLocalMetadataWinsOverBundledMetadata() throws {        let bundledDir = try makeTempDirectory("bundled-local-wins")
        try LibraryFixture.writeMetadata(into: bundledDir)

        let libraryDir = try makeTempDirectory("library-local-wins")
        try LibraryFixture.writeMetadataIntoLibrary(libraryDir)

        let library = try LocalDirectoryLibraryLoader().load(
            from: libraryDir,
            fallbackMetadataURL: bundledDir,
            audioBaseURL: nil
        )

        XCTAssertFalse(library.usesBundledMetadata)
        XCTAssertEqual(
            library.metadataDirectoryURL.standardizedFileURL,
            libraryDir.appendingPathComponent("metadata").standardizedFileURL
        )
    }

    /// iOS Files drops `GTA VI 电台/` into the app's Documents folder, so the picked parent has
    /// to resolve down to the child that actually holds the library.
    func testChildLibraryFolderIsAutoDiscovered() throws {
        let parentDir = try makeTempDirectory("child-library-parent")
        let childDir = parentDir.appendingPathComponent("GTA VI 电台", isDirectory: true)
        try LibraryFixture.writeMetadataIntoLibrary(childDir)
        try Data("audio".utf8).write(to: childDir.appendingPathComponent("Flash FM.m4a"))

        let library = try LocalDirectoryLibraryLoader().load(
            from: parentDir,
            fallbackMetadataURL: nil,
            audioBaseURL: nil
        )

        XCTAssertFalse(library.usesBundledMetadata)
        XCTAssertEqual(library.directoryURL.standardizedFileURL, childDir.standardizedFileURL)
        XCTAssertEqual(
            library.metadataDirectoryURL.standardizedFileURL,
            childDir.appendingPathComponent("metadata").standardizedFileURL
        )
        XCTAssertTrue(library.missingAudioIDs.isEmpty)

        let station = try XCTUnwrap(library.stations.first)
        XCTAssertEqual(
            library.audioURL(for: station).standardizedFileURL,
            childDir.appendingPathComponent("Flash FM.m4a").standardizedFileURL
        )
    }

    /// Bundled metadata plus an audio-only child folder: the child still supplies the `.m4a` files
    /// and nothing is reported as missing.
    func testBundledMetadataFindsAudioInImmediateChild() throws {
        let bundledDir = try makeTempDirectory("bundled-child-audio")
        try LibraryFixture.writeMetadata(into: bundledDir)

        let parentDir = try makeTempDirectory("child-audio-parent")
        let childDir = parentDir.appendingPathComponent("GTA VI 电台", isDirectory: true)
        try FileManager.default.createDirectory(at: childDir, withIntermediateDirectories: true)
        try Data("audio".utf8).write(to: childDir.appendingPathComponent("Flash FM.m4a"))

        let library = try LocalDirectoryLibraryLoader().load(
            from: parentDir,
            fallbackMetadataURL: bundledDir,
            audioBaseURL: nil
        )

        XCTAssertTrue(library.usesBundledMetadata)
        XCTAssertEqual(library.directoryURL.standardizedFileURL, childDir.standardizedFileURL)
        XCTAssertEqual(library.metadataDirectoryURL.standardizedFileURL, bundledDir.standardizedFileURL)
        XCTAssertTrue(library.missingAudioIDs.isEmpty)
        XCTAssertEqual(library.loadscreenURLs.count, 1)
    }
}

final class RemoteAudioLibraryTests: XCTestCase {
    private var tempURLs: [URL] = []

    override func tearDown() async throws {
        LibraryFixture.remove(tempURLs)
        tempURLs = []
    }

    private func makeTempDirectory(_ label: String) throws -> URL {
        let url = try LibraryFixture.makeTempDirectory(label)
        tempURLs.append(url)
        return url
    }

    func testRemoteAudioBaseURLRemovesMissingAudioAndLocalFilesWin() throws {
        let bundledDir = try makeTempDirectory("bundled-remote")
        try LibraryFixture.writeMetadata(into: bundledDir)

        let libraryDir = try makeTempDirectory("library-remote")
        let audioBaseURL = try XCTUnwrap(URL(string: "https://cdn.example.com/radio"))

        let loader = LocalDirectoryLibraryLoader()
        let library = try loader.load(
            from: libraryDir,
            fallbackMetadataURL: bundledDir,
            audioBaseURL: audioBaseURL
        )

        XCTAssertTrue(library.usesBundledMetadata)
        XCTAssertTrue(library.missingAudioIDs.isEmpty)

        let station = try XCTUnwrap(library.stations.first(where: { $0.id == "flash-fm" }))
        XCTAssertEqual(
            library.audioURL(for: station).absoluteString,
            "https://cdn.example.com/radio/Flash%20FM.m4a"
        )

        // Local files take priority even when a remote mirror is configured.
        let localAudioURL = libraryDir.appendingPathComponent("Flash FM.m4a")
        try Data("audio".utf8).write(to: localAudioURL)

        let resolved = library.audioURL(for: station)
        XCTAssertTrue(resolved.isFileURL)
        XCTAssertEqual(resolved.standardizedFileURL, localAudioURL.standardizedFileURL)

        let reloaded = try loader.load(
            from: libraryDir,
            fallbackMetadataURL: bundledDir,
            audioBaseURL: audioBaseURL
        )
        XCTAssertTrue(reloaded.missingAudioIDs.isEmpty)
        XCTAssertEqual(reloaded.audioURL(for: station).standardizedFileURL, localAudioURL.standardizedFileURL)
    }
}

@MainActor
final class RemoteAudioSettingsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempURLs: [URL] = []

    override func setUp() async throws {
        suiteName = "RemoteAudioSettingsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        LibraryFixture.remove(tempURLs)
        tempURLs = []
    }

    private func makeTempDirectory(_ label: String) throws -> URL {
        let url = try LibraryFixture.makeTempDirectory(label)
        tempURLs.append(url)
        return url
    }

    func testApplyingRemoteAudioURLPersistsTrimsReloadsAndValidates() throws {
        let bundledDir = try makeTempDirectory("bundled-controller")
        try LibraryFixture.writeMetadata(into: bundledDir)

        let libraryDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LeonidaFMTests-controller-library-\(UUID().uuidString)", isDirectory: true)
        tempURLs.append(libraryDir)
        defaults.set(libraryDir.path, forKey: RadioDefaults.Keys.libraryPath)

        let controller = RadioPlayerController(
            defaults: defaults,
            bundledMetadataURL: bundledDir,
            defaultRemoteAudioBaseURL: nil
        )

        XCTAssertNil(controller.libraryError)
        XCTAssertEqual(controller.stations.count, 1)
        XCTAssertEqual(controller.missingAudioIDs, ["flash-fm"])
        XCTAssertTrue(controller.remoteAudioBaseURLString.isEmpty)
        XCTAssertNil(controller.resolvedRemoteAudioBaseURL)

        controller.applyRemoteAudioBaseURL("  https://cdn.example.com/radio  ")

        XCTAssertEqual(controller.remoteAudioBaseURLString, "https://cdn.example.com/radio")
        XCTAssertEqual(
            defaults.string(forKey: RadioDefaults.Keys.remoteAudioBaseURL),
            "https://cdn.example.com/radio"
        )
        XCTAssertEqual(
            controller.resolvedRemoteAudioBaseURL?.absoluteString,
            "https://cdn.example.com/radio"
        )
        XCTAssertTrue(controller.missingAudioIDs.isEmpty)
        XCTAssertTrue(controller.library?.missingAudioIDs.isEmpty ?? false)

        let station = try XCTUnwrap(controller.stations.first(where: { $0.id == "flash-fm" }))
        XCTAssertEqual(
            controller.library?.audioURL(for: station).absoluteString,
            "https://cdn.example.com/radio/Flash%20FM.m4a"
        )

        // Persisted value survives a fresh controller.
        let reloaded = RadioPlayerController(
            defaults: defaults,
            bundledMetadataURL: bundledDir,
            defaultRemoteAudioBaseURL: nil
        )
        XCTAssertEqual(reloaded.remoteAudioBaseURLString, "https://cdn.example.com/radio")
        XCTAssertNotNil(reloaded.resolvedRemoteAudioBaseURL)
        XCTAssertTrue(reloaded.missingAudioIDs.isEmpty)

        // Invalid schemes are rejected instead of being streamed.
        controller.applyRemoteAudioBaseURL("ftp://example.com")
        XCTAssertNil(controller.resolvedRemoteAudioBaseURL)
        XCTAssertEqual(controller.remoteAudioBaseURLString, "ftp://example.com")

        controller.applyRemoteAudioBaseURL("")
        XCTAssertNil(controller.resolvedRemoteAudioBaseURL)
        XCTAssertEqual(controller.remoteAudioBaseURLString, "")
        XCTAssertEqual(controller.missingAudioIDs, ["flash-fm"])

        XCTAssertNil(RadioPlayerController.validatedRemoteAudioBaseURL(from: "not a url"))
        XCTAssertNil(RadioPlayerController.validatedRemoteAudioBaseURL(from: "https://"))
        XCTAssertEqual(
            RadioPlayerController.validatedRemoteAudioBaseURL(from: "  http://192.168.1.10:8080/radio ")?.absoluteString,
            "http://192.168.1.10:8080/radio"
        )
    }

    func testRemapRotatedSandboxDocumentsPathHandlesRootAndSubfolderOnly() {
        let liveDocs = "/var/mobile/Containers/Data/Application/NEW-UUID-9999/Documents"

        let oldDocs = "/private/var/mobile/Containers/Data/Application/OLD-UUID-1111/Documents"
        XCTAssertEqual(
            RadioPlayerController.remapRotatedSandboxDocumentsPath(oldDocs, currentDocumentsPath: liveDocs),
            liveDocs
        )

        let oldSubdir = "/var/mobile/Containers/Data/Application/OLD-UUID-1111/Documents/GTA VI 电台"
        XCTAssertEqual(
            RadioPlayerController.remapRotatedSandboxDocumentsPath(oldSubdir, currentDocumentsPath: liveDocs),
            liveDocs + "/GTA VI 电台"
        )

        let macPath = "/Users/example/Music/Leonida FM"
        XCTAssertEqual(
            RadioPlayerController.remapRotatedSandboxDocumentsPath(macPath, currentDocumentsPath: liveDocs),
            macPath
        )
    }

    func testSlugNamedLocalAudioFilesInSubfolderAreDiscoveredAndPlayable() throws {
        let fm = FileManager.default
        let tempRoot = try LibraryFixture.makeTempDirectory("slug-audio")
        let libraryRoot = tempRoot.appendingPathComponent("Leonida FM", isDirectory: true)
        let slugSubdir = libraryRoot.appendingPathComponent("gta-vi", isDirectory: true)
        let bundledDir = tempRoot.appendingPathComponent("BundledMetadata", isDirectory: true)
        defer { LibraryFixture.remove([tempRoot]) }

        try fm.createDirectory(at: slugSubdir, withIntermediateDirectories: true)
        try fm.createDirectory(at: bundledDir, withIntermediateDirectories: true)
        try LibraryFixture.writeMetadata(into: bundledDir)
        let slugFile = slugSubdir.appendingPathComponent("flash-fm.m4a")
        try Data("slug audio".utf8).write(to: slugFile)

        let loader = LocalDirectoryLibraryLoader()
        let localOnly = try loader.load(
            from: libraryRoot,
            fallbackMetadataURL: bundledDir,
            audioBaseURL: nil
        )
        XCTAssertTrue(localOnly.usesBundledMetadata)
        XCTAssertEqual(localOnly.directoryURL.standardizedFileURL, slugSubdir.standardizedFileURL)
        XCTAssertTrue(localOnly.missingAudioIDs.isEmpty)

        let flashFM = try XCTUnwrap(localOnly.stations.first(where: { $0.id == "flash-fm" }))
        XCTAssertEqual(localOnly.audioURL(for: flashFM).standardizedFileURL, slugFile.standardizedFileURL)

        // Local slug-named file still takes precedence over a configured Remote Audio URL.
        let withRemote = try loader.load(
            from: libraryRoot,
            fallbackMetadataURL: bundledDir,
            audioBaseURL: URL(string: "https://cdn.example.com/radio")!
        )
        XCTAssertEqual(withRemote.audioURL(for: flashFM).standardizedFileURL, slugFile.standardizedFileURL)
    }

    func testImportLocalAudioFilesCopiesM4AAndReloadsLibrary() throws {
        let bundledDir = try makeTempDirectory("bundled-import")
        try LibraryFixture.writeMetadata(into: bundledDir)

        let libraryDir = try makeTempDirectory("library-import")
        let sourceDir = try makeTempDirectory("source-import")
        let validM4A = sourceDir.appendingPathComponent("Flash FM.m4a")
        let ignoredTxt = sourceDir.appendingPathComponent("readme.txt")
        try Data("fake-m4a-bytes".utf8).write(to: validM4A)
        try Data("ignored".utf8).write(to: ignoredTxt)

        defaults.set(libraryDir.path, forKey: RadioDefaults.Keys.libraryPath)
        let controller = RadioPlayerController(
            defaults: defaults,
            bundledMetadataURL: bundledDir,
            defaultRemoteAudioBaseURL: nil
        )
        XCTAssertEqual(controller.missingLocalAudioCount, 1)

        let imported = controller.importLocalAudioFiles(from: [validM4A, ignoredTxt])
        XCTAssertEqual(imported, 1)
        XCTAssertEqual(controller.missingLocalAudioCount, 0)
        XCTAssertTrue(controller.missingAudioIDs.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: libraryDir.appendingPathComponent("Flash FM.m4a").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: libraryDir.appendingPathComponent("readme.txt").path))
    }

    func testOfflineAudioDownloadFetchesMissingWithSlugFallbackAndSkipsExisting() async throws {
        let bundledDir = try makeTempDirectory("bundled-download")
        let fm = FileManager.default
        let logos = bundledDir.appendingPathComponent("logos", isDirectory: true)
        let loadscreens = bundledDir.appendingPathComponent("loadscreens", isDirectory: true)
        try fm.createDirectory(at: logos, withIntermediateDirectories: true)
        try fm.createDirectory(at: loadscreens, withIntermediateDirectories: true)

        let twoStationManifest = """
        {
          "schemaVersion": 1,
          "syncedAt": "2026-01-01T00:00:00Z",
          "sourceRepo": "ShrikarT/gta-radio-player",
          "clockEpochSeconds": 1735689600,
          "loadscreens": [],
          "stations": [
            {
              "id": "flash-fm",
              "name": "Flash FM",
              "category": "music",
              "audioFile": "Flash FM.m4a",
              "duration": 1000,
              "skips": [],
              "tracks": []
            },
            {
              "id": "v-rock",
              "name": "V-Rock",
              "category": "music",
              "audioFile": "V-Rock.m4a",
              "duration": 1000,
              "skips": [],
              "tracks": []
            }
          ]
        }
        """
        try Data(twoStationManifest.utf8).write(to: bundledDir.appendingPathComponent("manifest.json"))

        let libraryDir = try makeTempDirectory("library-download")
        // Pre-populate V-Rock so only Flash FM should be downloaded.
        try Data("existing-vrock".utf8).write(to: libraryDir.appendingPathComponent("V-Rock.m4a"))

        defaults.set(libraryDir.path, forKey: RadioDefaults.Keys.libraryPath)
        let controller = RadioPlayerController(
            defaults: defaults,
            bundledMetadataURL: bundledDir,
            defaultRemoteAudioBaseURL: nil
        )
        controller.applyRemoteAudioBaseURL("https://mock.local/radio")
        XCTAssertEqual(controller.missingLocalAudioCount, 1)

        MockAudioURLProtocol.setHandler { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("/Flash%20FM.m4a") || path.hasSuffix("/Flash FM.m4a") {
                let resp = HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!
                return (resp, Data())
            }
            if path.hasSuffix("/flash-fm.m4a") {
                let payload = Data("downloaded-flash-fm-audio".utf8)
                let resp = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Length": "\(payload.count)"]
                )!
                return (resp, payload)
            }
            let resp = HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
            return (resp, Data())
        }
        defer { MockAudioURLProtocol.setHandler(nil) }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockAudioURLProtocol.self]
        let session = URLSession(configuration: config)

        controller.startOfflineAudioDownload(session: session)
        for _ in 0..<100 {
            if let progress = controller.downloadProgress, !progress.isRunning {
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }

        let finalProgress = try XCTUnwrap(controller.downloadProgress)
        XCTAssertFalse(finalProgress.isRunning)
        XCTAssertEqual(finalProgress.totalCount, 1)
        XCTAssertEqual(finalProgress.completedCount, 1)
        XCTAssertTrue(finalProgress.failedStationIDs.isEmpty)
        XCTAssertEqual(controller.missingLocalAudioCount, 0)

        let downloadedData = try Data(contentsOf: libraryDir.appendingPathComponent("Flash FM.m4a"))
        XCTAssertEqual(String(data: downloadedData, encoding: .utf8), "downloaded-flash-fm-audio")
        let untouchedVRock = try Data(contentsOf: libraryDir.appendingPathComponent("V-Rock.m4a"))
        XCTAssertEqual(String(data: untouchedVRock, encoding: .utf8), "existing-vrock")
    }

    func testDefaultRemoteAudioBaseURLFallbackAndOverride() throws {
        let bundledDir = try makeTempDirectory("bundled-default-mirror")
        try LibraryFixture.writeMetadata(into: bundledDir)

        let libraryDir = try makeTempDirectory("library-default-mirror")
        defaults.set(libraryDir.path, forKey: RadioDefaults.Keys.libraryPath)

        let defaultMirror = try XCTUnwrap(URL(string: "https://mirror.example.com"))
        let controller = RadioPlayerController(
            defaults: defaults,
            bundledMetadataURL: bundledDir,
            defaultRemoteAudioBaseURL: defaultMirror
        )

        XCTAssertTrue(controller.remoteAudioBaseURLString.isEmpty)
        XCTAssertNil(controller.resolvedRemoteAudioBaseURL)
        XCTAssertEqual(controller.effectiveRemoteAudioBaseURL, defaultMirror)
        XCTAssertTrue(controller.missingAudioIDs.isEmpty)
        XCTAssertEqual(controller.missingLocalAudioCount, 1)

        let station = try XCTUnwrap(controller.stations.first(where: { $0.id == "flash-fm" }))
        XCTAssertEqual(
            controller.library?.audioURL(for: station).absoluteString,
            "https://mirror.example.com/Flash%20FM.m4a"
        )

        // Custom remote URL overrides the default mirror.
        controller.applyRemoteAudioBaseURL("https://custom.example.com/radio")
        XCTAssertEqual(
            controller.effectiveRemoteAudioBaseURL?.absoluteString,
            "https://custom.example.com/radio"
        )
        XCTAssertEqual(
            controller.library?.audioURL(for: station).absoluteString,
            "https://custom.example.com/radio/Flash%20FM.m4a"
        )

        // Clearing custom URL falls back to the default mirror.
        controller.applyRemoteAudioBaseURL("")
        XCTAssertEqual(controller.effectiveRemoteAudioBaseURL, defaultMirror)
        XCTAssertEqual(
            controller.library?.audioURL(for: station).absoluteString,
            "https://mirror.example.com/Flash%20FM.m4a"
        )

        // Local .m4a still takes priority over the default remote mirror.
        let localURL = libraryDir.appendingPathComponent("Flash FM.m4a")
        try Data("local-audio".utf8).write(to: localURL)
        controller.reloadLibrary()
        XCTAssertEqual(controller.missingLocalAudioCount, 0)
        XCTAssertEqual(controller.library?.audioURL(for: station).standardizedFileURL, localURL.standardizedFileURL)
    }

    func testOfflineAudioDownloadSelectedStationsOnlyAndTracksBytes() async throws {
        let bundledDir = try makeTempDirectory("bundled-selective-download")
        let fm = FileManager.default
        let logos = bundledDir.appendingPathComponent("logos", isDirectory: true)
        let loadscreens = bundledDir.appendingPathComponent("loadscreens", isDirectory: true)
        try fm.createDirectory(at: logos, withIntermediateDirectories: true)
        try fm.createDirectory(at: loadscreens, withIntermediateDirectories: true)

        let twoStationManifest = """
        {
          "schemaVersion": 1,
          "syncedAt": "2026-01-01T00:00:00Z",
          "sourceRepo": "ShrikarT/gta-radio-player",
          "clockEpochSeconds": 1735689600,
          "loadscreens": [],
          "stations": [
            {
              "id": "flash-fm",
              "name": "Flash FM",
              "category": "music",
              "audioFile": "Flash FM.m4a",
              "duration": 1000,
              "skips": [],
              "tracks": []
            },
            {
              "id": "v-rock",
              "name": "V-Rock",
              "category": "music",
              "audioFile": "V-Rock.m4a",
              "duration": 1000,
              "skips": [],
              "tracks": []
            }
          ]
        }
        """
        try Data(twoStationManifest.utf8).write(to: bundledDir.appendingPathComponent("manifest.json"))

        let libraryDir = try makeTempDirectory("library-selective-download")
        defaults.set(libraryDir.path, forKey: RadioDefaults.Keys.libraryPath)
        let controller = RadioPlayerController(
            defaults: defaults,
            bundledMetadataURL: bundledDir,
            defaultRemoteAudioBaseURL: nil
        )
        controller.applyRemoteAudioBaseURL("https://mock.local/radio")
        XCTAssertEqual(controller.missingLocalAudioCount, 2)

        MockAudioURLProtocol.setHandler { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("/Flash%20FM.m4a") || path.hasSuffix("/Flash FM.m4a") {
                let payload = Data("selective-flash-fm-audio".utf8)
                let resp = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Length": "\(payload.count)"]
                )!
                return (resp, payload)
            }
            let resp = HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
            return (resp, Data())
        }
        defer { MockAudioURLProtocol.setHandler(nil) }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockAudioURLProtocol.self]
        let session = URLSession(configuration: config)

        controller.startOfflineAudioDownload(stationIDs: ["flash-fm"], session: session)
        for _ in 0..<100 {
            if let progress = controller.downloadProgress, !progress.isRunning {
                break
            }
            try await Task.sleep(nanoseconds: 25_000_000)
        }

        let finalProgress = try XCTUnwrap(controller.downloadProgress)
        XCTAssertFalse(finalProgress.isRunning)
        XCTAssertEqual(finalProgress.totalCount, 1)
        XCTAssertEqual(finalProgress.completedCount, 1)
        XCTAssertTrue(finalProgress.failedStationIDs.isEmpty)
        XCTAssertGreaterThan(finalProgress.downloadedBytes, 0)
        XCTAssertGreaterThan(finalProgress.totalExpectedBytes, 0)
        XCTAssertEqual(finalProgress.percentageInt, 100)
        XCTAssertEqual(controller.missingLocalAudioCount, 1)

        XCTAssertTrue(fm.fileExists(atPath: libraryDir.appendingPathComponent("Flash FM.m4a").path))
        XCTAssertFalse(fm.fileExists(atPath: libraryDir.appendingPathComponent("V-Rock.m4a").path))
    }
}

private final class MockAudioURLProtocol: URLProtocol, @unchecked Sendable {
    private static let handlerLock = OSAllocatedUnfairLock<(@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?>(initialState: nil)

    static func setHandler(_ handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        handlerLock.withLock { $0 = handler }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let handler = Self.handlerLock.withLock { $0 }
        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if !data.isEmpty {
                client?.urlProtocol(self, didLoad: data)
            }
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
