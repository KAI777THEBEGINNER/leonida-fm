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
}
