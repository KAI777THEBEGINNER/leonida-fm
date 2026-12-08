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
}
