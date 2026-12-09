import XCTest
@testable import GTAVIRadioCore

final class ManifestDecodingTests: XCTestCase {
    private static func resolveTestLibraryURL(fromFile filePath: String = #filePath) -> URL {
        if let envPath = ProcessInfo.processInfo.environment["LEONIDA_FM_TEST_LIBRARY"], !envPath.isEmpty {
            return URL(fileURLWithPath: envPath, isDirectory: true)
        }
        return URL(fileURLWithPath: filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("GTA VI 电台", isDirectory: true)
    }

    func testDecodesRealLocalGTAVIManifestWith24StationsAndZeroPodcasts() throws {
        let dir = Self.resolveTestLibraryURL()
        guard FileManager.default.fileExists(atPath: dir.path) else {
            throw XCTSkip("Local GTA VI library folder not present at \(dir.path)")
        }

        let loader = LocalDirectoryLibraryLoader()
        let library = try loader.load(from: dir)

        XCTAssertEqual(library.manifest.schemaVersion, 1)
        XCTAssertEqual(library.stations.count, 24)
        XCTAssertEqual(library.stations.filter { $0.category == .music }.count, 22)
        XCTAssertEqual(library.stations.filter { $0.category == .talk }.count, 2)
        XCTAssertEqual(library.loadscreenURLs.count, 39)
        XCTAssertTrue(library.missingAudioIDs.isEmpty, "Missing audio files: \(library.missingAudioIDs)")

        let excludedPodcastIDs: Set<String> = [
            "drunk-kings",
            "final-act",
            "fuck-marry-murder",
            "the-safe-trap",
            "vice-city-true-stories"
        ]
        XCTAssertTrue(library.stations.allSatisfy { !excludedPodcastIDs.contains($0.id) })

        for station in library.stations {
            XCTAssertNotNil(library.logoURL(for: station), "Missing logo for \(station.id)")
            if station.category == .music {
                XCTAssertFalse(station.tracks.isEmpty, "Expected tracklist for music station \(station.id)")
            } else {
                XCTAssertTrue(station.tracks.isEmpty, "Talk station \(station.id) should have empty tracks")
            }
        }
    }

    func testChildFolderAutoDiscoveryResolvesLibraryRoot() throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory
            .appendingPathComponent("LeonidaFMTests-\(UUID().uuidString)", isDirectory: true)
        let libraryRoot = tempRoot.appendingPathComponent("GTA VI 电台", isDirectory: true)
        let metadataDir = libraryRoot.appendingPathComponent("metadata", isDirectory: true)
        try fm.createDirectory(at: metadataDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempRoot) }

        // Hidden sibling folders must be ignored by the deterministic child scan.
        try fm.createDirectory(
            at: tempRoot.appendingPathComponent(".hidden-work", isDirectory: true),
            withIntermediateDirectories: true
        )

        let manifest = """
        {
          "schemaVersion": 1,
          "syncedAt": "2026-12-08T00:00:00Z",
          "sourceRepo": "ShrikarT/gta-radio-player",
          "clockEpochSeconds": 0,
          "loadscreens": [],
          "stations": [
            {
              "id": "flash-fm",
              "name": "Flash FM",
              "category": "music",
              "audioFile": "flash-fm.m4a",
              "duration": 3600,
              "skips": [],
              "tracks": []
            }
          ]
        }
        """
        try manifest.write(
            to: metadataDir.appendingPathComponent("manifest.json"),
            atomically: true,
            encoding: .utf8
        )
        try Data([0x00, 0x00, 0x00, 0x00]).write(
            to: libraryRoot.appendingPathComponent("flash-fm.m4a")
        )

        let library = try LocalDirectoryLibraryLoader().load(from: tempRoot)

        XCTAssertEqual(library.directoryURL.standardizedFileURL, libraryRoot.standardizedFileURL)
        XCTAssertEqual(library.stations.map(\.id), ["flash-fm"])
        XCTAssertTrue(library.missingAudioIDs.isEmpty)
        XCTAssertEqual(
            library.audioURL(for: library.stations[0]).standardizedFileURL,
            libraryRoot.appendingPathComponent("flash-fm.m4a").standardizedFileURL
        )

        // Loading the resolved child directory directly must behave identically.
        let direct = try LocalDirectoryLibraryLoader().load(from: libraryRoot)
        XCTAssertEqual(direct.directoryURL.standardizedFileURL, libraryRoot.standardizedFileURL)
        XCTAssertEqual(direct.stations.count, 1)
    }
}
