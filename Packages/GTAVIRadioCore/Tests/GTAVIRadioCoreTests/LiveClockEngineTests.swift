import XCTest
@testable import GTAVIRadioCore

final class LiveClockEngineTests: XCTestCase {
    func testPlainLiveTimeMatchesModuloDuration() {
        XCTAssertEqual(LiveClockEngine.liveTime(at: 0, duration: 600, skips: []), 0)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 59, duration: 600, skips: []), 59)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 1000, duration: 600, skips: []), 400)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 1_795_000_000, duration: 600, skips: []), 400)
    }

    func testEpochOffsetShiftsClockDeterministically() {
        XCTAssertEqual(LiveClockEngine.liveTime(at: 150, duration: 600, skips: [], epoch: 100), 50)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 50, duration: 600, skips: [], epoch: 100), 550)
    }

    func testSkipsCountsOnlyPlayableParts() {
        let skips = [SkipRange(start: 100, end: 200)]
        XCTAssertEqual(LiveClockEngine.playableDuration(duration: 600, skips: skips), 500)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 50, duration: 600, skips: skips), 50)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 99, duration: 600, skips: skips), 99)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 100, duration: 600, skips: skips), 200)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 499, duration: 600, skips: skips), 599)
        XCTAssertEqual(LiveClockEngine.liveTime(at: 500, duration: 600, skips: skips), 0)
    }

    func testLiveTimeNeverLandsInsideMergedOrBoundarySkips() {
        let skips = [
            SkipRange(start: 550, end: 620),
            SkipRange(start: 100, end: 150),
            SkipRange(start: 140, end: 200),
            SkipRange(start: -10, end: 30)
        ]
        for s in 0..<1000 {
            let t = LiveClockEngine.liveTime(at: Double(s), duration: 600, skips: skips)
            XCTAssertNil(LiveClockEngine.skipTarget(for: t, duration: 600, skips: skips), "Landed in skip at s=\(s), t=\(t)")
        }
    }

    func testSkipTargetJumpsToEndOrWrapsAtEOF() {
        let skips = [
            SkipRange(start: 100, end: 200),
            SkipRange(start: 550, end: 600)
        ]
        XCTAssertNil(LiveClockEngine.skipTarget(for: 99.9, duration: 600, skips: skips))
        XCTAssertEqual(LiveClockEngine.skipTarget(for: 100, duration: 600, skips: skips), 200)
        XCTAssertEqual(LiveClockEngine.skipTarget(for: 150.5, duration: 600, skips: skips), 200)
        XCTAssertNil(LiveClockEngine.skipTarget(for: 200, duration: 600, skips: skips))
        XCTAssertEqual(LiveClockEngine.skipTarget(for: 560, duration: 600, skips: skips), 0)

        let headAndTail = [
            SkipRange(start: 0, end: 20),
            SkipRange(start: 550, end: 600)
        ]
        XCTAssertEqual(LiveClockEngine.skipTarget(for: 560, duration: 600, skips: headAndTail), 20)
    }

    func testCatchUpAndStepStation() {
        XCTAssertEqual(LiveClockEngine.catchUp(start: 100, elapsedSeconds: 1.5, duration: 2000), 101.5)
        XCTAssertEqual(LiveClockEngine.catchUp(start: 1999, elapsedSeconds: 2.0, duration: 2000), 1.0)
        XCTAssertEqual(LiveClockEngine.catchUp(start: 199, elapsedSeconds: 3.0, duration: 200, loop: false), 200.0)

        let ids = ["a", "b", "c"]
        XCTAssertEqual(LiveClockEngine.stepStation(ids: ids, currentID: "a", delta: 1), 1)
        XCTAssertEqual(LiveClockEngine.stepStation(ids: ids, currentID: "c", delta: 1), 0)
        XCTAssertEqual(LiveClockEngine.stepStation(ids: ids, currentID: "a", delta: -1), 2)
        XCTAssertEqual(LiveClockEngine.stepStation(ids: ids, currentID: nil, delta: 1), 0)
        XCTAssertEqual(LiveClockEngine.stepStation(ids: ids, currentID: nil, delta: -1), 2)
        XCTAssertNil(LiveClockEngine.stepStation(ids: [], currentID: nil, delta: 1))
    }

    func testCurrentTrackLookupRespectsStartAndEndGaps() {
        let tracks = [
            TrackEntry(start: 13, end: 180, title: "Song A", artist: "Artist A"),
            TrackEntry(start: 180, end: 320, title: "Song B", artist: "Artist B"),
            TrackEntry(start: 500, end: nil, title: "Song C", artist: "Artist C")
        ]
        XCTAssertNil(LiveClockEngine.currentTrack(at: 5, in: tracks))
        XCTAssertEqual(LiveClockEngine.currentTrack(at: 13, in: tracks)?.title, "Song A")
        XCTAssertEqual(LiveClockEngine.currentTrack(at: 179.9, in: tracks)?.title, "Song A")
        XCTAssertEqual(LiveClockEngine.currentTrack(at: 180, in: tracks)?.title, "Song B")
        XCTAssertNil(LiveClockEngine.currentTrack(at: 320, in: tracks))
        XCTAssertNil(LiveClockEngine.currentTrack(at: 499.5, in: tracks))
        XCTAssertEqual(LiveClockEngine.currentTrack(at: 500, in: tracks)?.title, "Song C")
        XCTAssertEqual(LiveClockEngine.currentTrack(at: 9999, in: tracks)?.title, "Song C")
        XCTAssertNil(LiveClockEngine.currentTrack(at: 10, in: []))
    }

    func testPlayableOffsetAndBroadcastDateMatchLiveTimeWithSkips() {
        let skips = [SkipRange(start: 100, end: 200)]
        XCTAssertEqual(LiveClockEngine.playableOffset(for: 50, duration: 1000, skips: skips), 50)
        XCTAssertEqual(LiveClockEngine.playableOffset(for: 150, duration: 1000, skips: skips), 100)
        XCTAssertEqual(LiveClockEngine.playableOffset(for: 250, duration: 1000, skips: skips), 150)

        let refA = Date(timeIntervalSince1970: 1_795_000_000)
        let refSameCycle = Date(timeIntervalSince1970: 1_795_000_400)
        let nextCycleStart = floor(1_795_000_000.0 / 900.0) * 900.0 + 900.0
        let refNextCycle = Date(timeIntervalSince1970: nextCycleStart + 10)

        for rawPos in [0.0, 42.0, 99.0, 200.0, 512.0, 999.0] {
            let airDate = LiveClockEngine.broadcastDate(
                for: rawPos,
                at: refA,
                duration: 1000,
                skips: skips,
                epoch: 0
            )
            XCTAssertNotNil(airDate)
            if let airDate {
                let roundTrip = LiveClockEngine.liveTime(
                    at: airDate.timeIntervalSince1970,
                    duration: 1000,
                    skips: skips,
                    epoch: 0
                )
                XCTAssertEqual(roundTrip, floor(rawPos))

                let sameCycleDate = LiveClockEngine.broadcastDate(
                    for: rawPos,
                    at: refSameCycle,
                    duration: 1000,
                    skips: skips,
                    epoch: 0
                )
                XCTAssertEqual(sameCycleDate, airDate)

                let nextCycleDate = LiveClockEngine.broadcastDate(
                    for: rawPos,
                    at: refNextCycle,
                    duration: 1000,
                    skips: skips,
                    epoch: 0
                )
                XCTAssertEqual(
                    nextCycleDate?.timeIntervalSince1970 ?? -1,
                    airDate.timeIntervalSince1970 + 900,
                    accuracy: 0.001
                )
            }
        }

        XCTAssertNil(LiveClockEngine.broadcastDate(for: 10, at: refA, duration: 0, skips: []))
        XCTAssertNil(LiveClockEngine.broadcastDate(for: 10, at: refA, duration: 100, skips: [SkipRange(start: 0, end: 100)]))
    }

    func testFormatWallClockTimeUsesProvidedCalendarAndCrossesMidnight() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!

        var beijing = Calendar(identifier: .gregorian)
        beijing.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

        let beforeMidnight = Date(timeIntervalSince1970: 1_700_006_280) // 2023-11-14 23:58:00 UTC
        let afterMidnight = Date(timeIntervalSince1970: 1_700_006_700)  // 2023-11-15 00:05:00 UTC

        XCTAssertEqual(LiveClockEngine.formatWallClockTime(beforeMidnight, calendar: utc), "23:58")
        XCTAssertEqual(LiveClockEngine.formatWallClockTime(afterMidnight, calendar: utc), "00:05")
        XCTAssertEqual(LiveClockEngine.formatWallClockTime(beforeMidnight, calendar: beijing), "07:58")
    }

    func testFormatWallClockTime12Hour24HourAndFuturePrefix() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!

        let midnight = Date(timeIntervalSince1970: 1_700_006_700)   // 00:05 UTC
        let noon = Date(timeIntervalSince1970: 1_700_049_600)       // 12:00 UTC
        let lateNight = Date(timeIntervalSince1970: 1_700_006_280)  // 23:58 UTC

        XCTAssertEqual(LiveClockEngine.formatWallClockTime(midnight, format: .twentyFourHour, calendar: utc), "00:05")
        XCTAssertEqual(LiveClockEngine.formatWallClockTime(noon, format: .twentyFourHour, calendar: utc), "12:00")
        XCTAssertEqual(LiveClockEngine.formatWallClockTime(lateNight, format: .twentyFourHour, calendar: utc), "23:58")

        XCTAssertEqual(LiveClockEngine.formatWallClockTime(midnight, format: .twelveHour, calendar: utc), "12:05 AM")
        XCTAssertEqual(LiveClockEngine.formatWallClockTime(noon, format: .twelveHour, calendar: utc), "12:00 PM")
        XCTAssertEqual(LiveClockEngine.formatWallClockTime(lateNight, format: .twelveHour, calendar: utc), "11:58 PM")

        XCTAssertEqual(
            LiveClockEngine.formatWallClockTime(midnight, format: .twentyFourHour, isFuture: true, calendar: utc),
            "~00:05"
        )
        XCTAssertEqual(
            LiveClockEngine.formatWallClockTime(midnight, format: .twelveHour, isFuture: true, calendar: utc),
            "~12:05 AM"
        )
    }

    func testStitchedScheduleWrapsNeighborsAndShiftsCycleDates() {
        let t1 = TrackEntry(start: 0, end: 100, title: "T1", artist: nil)
        let t2 = TrackEntry(start: 100, end: 200, title: "T2", artist: nil)
        let t3 = TrackEntry(start: 200, end: 300, title: "T3", artist: nil)
        let t4 = TrackEntry(start: 300, end: 400, title: "T4", artist: nil)
        let t5 = TrackEntry(start: 400, end: 500, title: "T5", artist: nil)

        XCTAssertEqual(LiveClockEngine.stitchedSchedule(for: []), [])

        let stitched = LiveClockEngine.stitchedSchedule(for: [t1, t2, t3, t4, t5], padCount: 3)
        XCTAssertEqual(stitched.count, 11)
        XCTAssertEqual(stitched.prefix(3).map(\.cycleOffset), [-1, -1, -1])
        XCTAssertEqual(stitched.prefix(3).map(\.track.title), ["T3", "T4", "T5"])
        XCTAssertEqual(stitched.dropFirst(3).prefix(5).map(\.cycleOffset), [0, 0, 0, 0, 0])
        XCTAssertEqual(stitched.suffix(3).map(\.cycleOffset), [1, 1, 1])
        XCTAssertEqual(stitched.suffix(3).map(\.track.title), ["T1", "T2", "T3"])
        XCTAssertEqual(Set(stitched.map(\.id)).count, stitched.count)

        let shortStitched = LiveClockEngine.stitchedSchedule(for: [t1, t2], padCount: 3)
        XCTAssertEqual(shortStitched.count, 6)
        XCTAssertEqual(shortStitched.prefix(2).map(\.track.title), ["T1", "T2"])
        XCTAssertEqual(shortStitched.suffix(2).map(\.track.title), ["T1", "T2"])

        let ref = Date(timeIntervalSince1970: 1_795_000_000)
        let playable = LiveClockEngine.playableDuration(duration: 600, skips: [SkipRange(start: 100, end: 200)])
        let cur = LiveClockEngine.broadcastDate(for: 50, at: ref, duration: 600, skips: [SkipRange(start: 100, end: 200)])
        let prev = LiveClockEngine.broadcastDate(for: 50, at: ref, duration: 600, skips: [SkipRange(start: 100, end: 200)], cycleOffset: -1)
        let next = LiveClockEngine.broadcastDate(for: 50, at: ref, duration: 600, skips: [SkipRange(start: 100, end: 200)], cycleOffset: 1)
        XCTAssertEqual((cur?.timeIntervalSince1970 ?? 0) - (prev?.timeIntervalSince1970 ?? 0), playable, accuracy: 0.001)
        XCTAssertEqual((next?.timeIntervalSince1970 ?? 0) - (cur?.timeIntervalSince1970 ?? 0), playable, accuracy: 0.001)
    }
}
