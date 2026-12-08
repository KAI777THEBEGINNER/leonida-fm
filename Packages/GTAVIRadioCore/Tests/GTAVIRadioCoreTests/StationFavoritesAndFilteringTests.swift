import XCTest
@testable import GTAVIRadioCore

@MainActor
final class StationFavoritesAndFilteringTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        suiteName = "GTAVIRadioCoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testFavoritesStorePersistsToggleAcrossInstances() {
        let store1 = StationFavoritesStore(defaults: defaults)
        XCTAssertFalse(store1.isStarred("flash-fm"))
        XCTAssertTrue(store1.toggle("flash-fm"))
        XCTAssertTrue(store1.isStarred("flash-fm"))

        let store2 = StationFavoritesStore(defaults: defaults)
        XCTAssertTrue(store2.isStarred("flash-fm"))
        XCTAssertFalse(store2.toggle("flash-fm"))

        let store3 = StationFavoritesStore(defaults: defaults)
        XCTAssertFalse(store3.isStarred("flash-fm"))
    }

    func testTabAndSearchFilteringMatchesStationsAndTracks() {
        let stations = [
            Station(
                id: "flash-fm",
                name: "Flash FM",
                category: .music,
                audioFile: "Flash FM.m4a",
                duration: 19645,
                hosts: "Robyn and Alex Consani",
                tracks: [
                    TrackEntry(start: 0, end: 187, title: "HOT TO GO!", artist: "Chappell Roan")
                ]
            ),
            Station(
                id: "wktt",
                name: "WKTT",
                category: .talk,
                audioFile: "WKTT.m4a",
                duration: 6306,
                hosts: "Richard Bastion",
                tracks: []
            )
        ]

        let starred: Set<String> = ["wktt"]

        XCTAssertEqual(
            LiveClockEngine.filterStations(stations, tab: .all, starredIDs: starred, searchQuery: "").map(\.id),
            ["flash-fm", "wktt"]
        )
        XCTAssertEqual(
            LiveClockEngine.filterStations(stations, tab: .starred, starredIDs: starred, searchQuery: "").map(\.id),
            ["wktt"]
        )

        // Search matches track title / artist and localized Chinese station name
        XCTAssertEqual(
            LiveClockEngine.filterStations(stations, tab: .all, starredIDs: starred, searchQuery: "Chappell").map(\.id),
            ["flash-fm"]
        )
        XCTAssertEqual(
            LiveClockEngine.filterStations(stations, tab: .all, starredIDs: starred, searchQuery: "HOT TO GO").map(\.id),
            ["flash-fm"]
        )
        XCTAssertEqual(
            LiveClockEngine.filterStations(stations, tab: .all, starredIDs: starred, searchQuery: "闪电").map(\.id),
            ["flash-fm"]
        )
        // Search combined with wrong tab returns empty
        XCTAssertEqual(
            LiveClockEngine.filterStations(stations, tab: .starred, starredIDs: starred, searchQuery: "Chappell"),
            []
        )
    }

    func testTrackDisplayTextAndStationNameLocalizationAndSorting() {
        let withArtist = TrackEntry(start: 0, end: 187, title: "HOT TO GO!", artist: "Chappell Roan")
        let talkSegment = TrackEntry(start: 0, end: 60, title: "Commercial break", artist: nil)
        XCTAssertEqual(withArtist.displayText, "HOT TO GO! - Chappell Roan")
        XCTAssertEqual(talkSegment.displayText, "Commercial break")

        let sLaPerle = Station(id: "the-sniper-of-la-perle", name: "The Sniper of La Perle", category: .music, audioFile: "The Sniper of La Perle.m4a", duration: 2387)
        let sLaOla = Station(id: "radio-la-ola", name: "Radio La Ola", category: .music, audioFile: "Radio La Ola.m4a", duration: 7852)
        let sCirco = Station(id: "circoloco-records-radio", name: "CircoLoco Records Radio", category: .music, audioFile: "CircoLoco Records Radio.m4a", duration: 6477)
        let sAfro = Station(id: "afrobank-fm", name: "AfroBank FM", category: .music, audioFile: "AfroBank FM.m4a", duration: 8402)
        let sFlash = Station(id: "flash-fm", name: "Flash FM", category: .music, audioFile: "Flash FM.m4a", duration: 19645)
        let sVice = Station(id: "vice-city-fm", name: "Vice City FM", category: .music, audioFile: "Vice City FM.m4a", duration: 22136)

        let enStrings = RadioStrings(language: .en)
        let zhStrings = RadioStrings(language: .zhHans)
        XCTAssertEqual(enStrings.stationName(for: sFlash), "Flash FM")
        XCTAssertEqual(zhStrings.stationName(for: sFlash), "闪电 FM")
        XCTAssertEqual(zhStrings.stationName(for: sVice), "罪恶城 FM")

        // Verify all 24 manifest station IDs have explicit non-empty Chinese names (where translation exists).
        let allIDs = [
            "flash-fm", "cocoteo-fm", "dirty-south-classics", "back-country-radio",
            "afrobank-fm", "the-chamber-106-6", "vice-city-fm", "v-rock",
            "emotion-98-3", "vcrr", "honey-fm", "stockyard-fm",
            "worldwide-fm", "circoloco-records-radio", "kaleidoscope-fm", "radio-la-ola",
            "radio-on-u", "gloriana-blues-radio", "leonida-jazz-radio", "symphony-fm",
            "the-vault-radio", "the-sniper-of-la-perle", "wktt", "the-wipe",
        ]
        for id in allIDs {
            let localized = RadioStrings.localizedStationName(id: id, fallbackName: "FALLBACK", in: .zhHans)
            XCTAssertNotEqual(localized, "FALLBACK", "Missing zh-Hans translation for \(id)")
            XCTAssertFalse(localized.isEmpty)
        }

        let input = [sVice, sLaOla, sLaPerle, sFlash, sAfro, sCirco]

        // Featured preserves input order
        XCTAssertEqual(
            LiveClockEngine.sortStations(input, order: .featured, language: .zhHans).map(\.id),
            input.map(\.id)
        )

        // English A-Z
        XCTAssertEqual(
            LiveClockEngine.sortStations(input, order: .alphabetical, language: .en).map(\.id),
            ["afrobank-fm", "circoloco-records-radio", "flash-fm", "radio-la-ola", "the-sniper-of-la-perle", "vice-city-fm"]
        )

        // Chinese Pinyin A-Z: CircoLoco -> 非洲乐库 -> 拉佩尔狙击手 -> 浪潮电台 -> 闪电 FM -> 罪恶城 FM
        XCTAssertEqual(
            LiveClockEngine.sortStations(input, order: .alphabetical, language: .zhHans).map(\.id),
            ["circoloco-records-radio", "afrobank-fm", "the-sniper-of-la-perle", "radio-la-ola", "flash-fm", "vice-city-fm"]
        )
    }
}
