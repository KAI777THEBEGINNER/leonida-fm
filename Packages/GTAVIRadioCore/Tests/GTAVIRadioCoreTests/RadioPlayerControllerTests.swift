import MediaPlayer
import XCTest
@testable import GTAVIRadioCore

@MainActor
final class RadioPlayerControllerTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        suiteName = "RadioPlayerControllerTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testControllerLoadsLibraryPersistsPreferencesAndFiltersStarred() async throws {
        let dir: URL
        if let envPath = ProcessInfo.processInfo.environment["LEONIDA_FM_TEST_LIBRARY"], !envPath.isEmpty {
            dir = URL(fileURLWithPath: envPath, isDirectory: true)
        } else {
            dir = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("GTA VI 电台", isDirectory: true)
        }
        guard FileManager.default.fileExists(atPath: dir.path) else {
            throw XCTSkip("Local GTA VI library folder not present at \(dir.path)")
        }

        defaults.set(dir.path, forKey: RadioDefaults.Keys.libraryPath)
        let controller = RadioPlayerController(defaults: defaults, autoLoad: true)

        // Allow async MediaPlayer background artwork requests to run during the test.
        try await Task.sleep(nanoseconds: 150_000_000)

        XCTAssertNil(controller.libraryError)
        XCTAssertEqual(controller.stations.count, 24)
        XCTAssertTrue(controller.missingAudioIDs.isEmpty)
        XCTAssertEqual(controller.activeStation?.id, "flash-fm")
        XCTAssertFalse(controller.isPlaying)

        // Default preferences
        XCTAssertEqual(controller.selectedTab, .all)
        XCTAssertEqual(controller.sortOrder, .featured)
        XCTAssertEqual(controller.grainLevel, .subtle)
        XCTAssertTrue(controller.tuningStaticEnabled)
        XCTAssertEqual(controller.volume, 0.85, accuracy: 0.001)
        XCTAssertEqual(controller.language, .system)
        XCTAssertEqual(controller.heroFontStyle, .mrDafoe)
        XCTAssertEqual(AppLanguage.system.resolve(preferredLanguages: ["en-US"]), .en)
        XCTAssertEqual(AppLanguage.system.resolve(preferredLanguages: ["zh-Hans-CN"]), .zhHans)

        // Language switching and persistence
        controller.language = .en
        XCTAssertEqual(controller.strings.tabTitle(.starred), "Liked")
        XCTAssertEqual(controller.strings.playCTA, "Play")
        XCTAssertEqual(controller.strings.heroFontStyleTitle(.mrDafoe), "Mr Dafoe · 80s Script")
        XCTAssertEqual(controller.strings.heroFontStyleTitle(.pricedown), "Pricedown · Classic GTA")
        controller.language = .zhHans
        XCTAssertEqual(controller.strings.tabTitle(.starred), "收藏")
        XCTAssertEqual(controller.strings.playCTA, "立即播放")
        XCTAssertEqual(controller.strings.heroFontStyleTitle(.mrDafoe), "Mr Dafoe · 80s 霓虹手写")
        XCTAssertEqual(controller.strings.heroFontStyleTitle(.pricedown), "Pricedown · GTA 经典标志")
        controller.language = .en

        // Sort order toggles between featured and A-Z (English & Chinese Pinyin)
        XCTAssertEqual(controller.visibleStations.first?.id, "flash-fm")
        controller.sortOrder = .alphabetical
        XCTAssertEqual(controller.visibleStations.first?.id, "afrobank-fm")
        controller.language = .zhHans
        XCTAssertEqual(controller.visibleStations.first?.id, "circoloco-records-radio")
        controller.language = .en

        // Star toggling + starred tab filtering
        let wktt = try XCTUnwrap(controller.stations.first(where: { $0.id == "wktt" }))
        controller.toggleStar(for: wktt)
        XCTAssertTrue(controller.isStarred(wktt))
        controller.selectedTab = .starred
        XCTAssertEqual(controller.visibleStations.map(\.id), ["wktt"])

        // Search across station name & tracks
        controller.selectedTab = .all
        controller.searchQuery = "Chappell"
        XCTAssertEqual(controller.visibleStations.map(\.id), ["flash-fm"])

        // Preference updates persist to UserDefaults
        controller.grainLevel = .rich
        controller.tuningStaticEnabled = false
        controller.volume = 0.42
        controller.heroFontStyle = .pricedown
        controller.pause()
        XCTAssertFalse(controller.isPlaying)

        let reloaded = RadioPlayerController(defaults: defaults, autoLoad: true)
        XCTAssertEqual(reloaded.sortOrder, .alphabetical)
        XCTAssertEqual(reloaded.grainLevel, .rich)
        XCTAssertFalse(reloaded.tuningStaticEnabled)
        XCTAssertEqual(reloaded.volume, 0.42, accuracy: 0.001)
        XCTAssertEqual(reloaded.language, .en)
        XCTAssertEqual(reloaded.heroFontStyle, .pricedown)
        XCTAssertTrue(reloaded.isStarred(wktt))

        // Legacy removed tabs gracefully fall back to .all
        defaults.set("music", forKey: RadioDefaults.Keys.selectedTab)
        let legacyReloaded = RadioPlayerController(defaults: defaults, autoLoad: false)
        XCTAssertEqual(legacyReloaded.selectedTab, .all)

        // Verify background-thread evaluation of MPNowPlayingInfoCenter artwork closure does not trap.
        let renderedOnBackground = await Task.detached(priority: .utility) {
            let artwork = MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPMediaItemPropertyArtwork] as? MPMediaItemArtwork
            let img = artwork?.image(at: CGSize(width: 128, height: 128))
            return img != nil
        }.value
        XCTAssertTrue(renderedOnBackground)
    }

    func testClockTimeFormatPersistsAndPrefixesFutureBroadcastTimes() {
        let controller = RadioPlayerController(defaults: defaults, autoLoad: false)
        XCTAssertEqual(controller.clockTimeFormat, .twentyFourHour)

        let pastTrack = TrackEntry(start: 60, end: 180, title: "Past Song", artist: "A")
        let currentTrack = TrackEntry(start: 180, end: 360, title: "Live Song", artist: "B")
        let futureTrack = TrackEntry(start: 420, end: 600, title: "Next Song", artist: "C")
        let station = Station(
            id: "test-fm",
            name: "Test FM",
            category: .music,
            audioFile: "test.m4a",
            duration: 600,
            tracks: [pastTrack, currentTrack, futureTrack]
        )

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        // Cycle starts at 1_700_006_400 (2023-11-15 00:00:00 UTC) because 1_700_006_400 % 600 == 0.
        // At +240s (00:04:00 UTC): pastTrack aired at 00:01, currentTrack at 00:03, futureTrack at 00:07.
        let now = Date(timeIntervalSince1970: 1_700_006_400 + 240)

        XCTAssertEqual(controller.formattedBroadcastTime(for: pastTrack, in: station, at: now, calendar: utc), "00:01")
        XCTAssertEqual(controller.formattedBroadcastTime(for: currentTrack, in: station, at: now, calendar: utc), "00:03")
        XCTAssertEqual(controller.formattedBroadcastTime(for: futureTrack, in: station, at: now, calendar: utc), "~00:07")

        controller.clockTimeFormat = .twelveHour
        XCTAssertEqual(controller.formattedBroadcastTime(for: pastTrack, in: station, at: now, calendar: utc), "12:01 AM")
        XCTAssertEqual(controller.formattedBroadcastTime(for: currentTrack, in: station, at: now, calendar: utc), "12:03 AM")
        XCTAssertEqual(controller.formattedBroadcastTime(for: futureTrack, in: station, at: now, calendar: utc), "~12:07 AM")

        XCTAssertEqual(
            controller.formattedBroadcastTime(for: futureTrack, in: station, cycleOffset: -1, at: now, calendar: utc),
            "11:57 PM"
        )
        XCTAssertEqual(
            controller.formattedBroadcastTime(for: pastTrack, in: station, cycleOffset: 1, at: now, calendar: utc),
            "~12:11 AM"
        )

        let reloaded = RadioPlayerController(defaults: defaults, autoLoad: false)
        XCTAssertEqual(reloaded.clockTimeFormat, .twelveHour)
    }
}
