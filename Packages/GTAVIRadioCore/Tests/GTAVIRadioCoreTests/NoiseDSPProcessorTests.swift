import XCTest
@testable import GTAVIRadioCore

final class NoiseDSPProcessorTests: XCTestCase {
    private func rms(of samples: [Float]) -> Double {
        guard !samples.isEmpty else { return 0 }
        let sumSq = samples.reduce(0.0) { $0 + Double($1) * Double($1) }
        return sqrt(sumSq / Double(samples.count))
    }

    func testOffAndPausedProduceExactSilence() {
        var dsp = NoiseDSPProcessor(sampleRate: 44_100)
        for _ in 0..<2048 {
            let (l1, r1) = dsp.nextStereoSample(isPlaying: true, grainLevel: .off, masterVolume: 1.0)
            XCTAssertEqual(l1, 0)
            XCTAssertEqual(r1, 0)

            let (l2, r2) = dsp.nextStereoSample(isPlaying: false, grainLevel: .rich, masterVolume: 1.0)
            XCTAssertEqual(l2, 0)
            XCTAssertEqual(r2, 0)
        }
    }

    func testSubtleAndRichGrainAreFiniteBoundedAndOrdered() {
        var subtleDSP = NoiseDSPProcessor(sampleRate: 44_100)
        var richDSP = NoiseDSPProcessor(sampleRate: 44_100)

        var subtleSamples: [Float] = []
        var richSamples: [Float] = []
        subtleSamples.reserveCapacity(44_100)
        richSamples.reserveCapacity(44_100)

        for _ in 0..<44_100 {
            let (sl, sr) = subtleDSP.nextStereoSample(isPlaying: true, grainLevel: .subtle, masterVolume: 1.0)
            let (rl, rr) = richDSP.nextStereoSample(isPlaying: true, grainLevel: .rich, masterVolume: 1.0)
            XCTAssertTrue(sl.isFinite && sr.isFinite)
            XCTAssertTrue(rl.isFinite && rr.isFinite)
            XCTAssertLessThanOrEqual(abs(sl), 1.0)
            XCTAssertLessThanOrEqual(abs(rl), 1.0)
            subtleSamples.append(sl)
            richSamples.append(rl)
        }

        let subtleRMS = rms(of: subtleSamples)
        let richRMS = rms(of: richSamples)
        XCTAssertGreaterThan(subtleRMS, 0.0005)
        XCTAssertGreaterThan(richRMS, subtleRMS * 1.8)
        XCTAssertLessThan(richRMS, 0.1)
    }

    func testTuningBurstHasHighInitialEnergyAndDecaysToSilenceWhenOff() {
        var dsp = NoiseDSPProcessor(sampleRate: 44_100)
        dsp.triggerBurst(durationSeconds: 0.20)

        var burstSamples: [Float] = []
        for _ in 0..<8_820 {
            let (l, _) = dsp.nextStereoSample(isPlaying: true, grainLevel: .off, masterVolume: 0.9)
            XCTAssertTrue(l.isFinite)
            XCTAssertLessThanOrEqual(abs(l), 1.0)
            burstSamples.append(l)
        }
        XCTAssertFalse(dsp.isBurstActive)
        XCTAssertGreaterThan(rms(of: burstSamples), 0.01)

        // Immediately after burst completes with grainLevel .off, output must return to silence.
        for _ in 0..<512 {
            let (l, r) = dsp.nextStereoSample(isPlaying: true, grainLevel: .off, masterVolume: 0.9)
            XCTAssertEqual(l, 0)
            XCTAssertEqual(r, 0)
        }
    }

    func testLongerAnalogRetuneBurstHoldsThroughMidpointAndDecaysCleanly() {
        var dsp = NoiseDSPProcessor(sampleRate: 44_100)
        dsp.triggerBurst(durationSeconds: 0.58)

        let quarterSamples = Int((0.25 * 44_100.0).rounded())
        var holdSamples: [Float] = []
        holdSamples.reserveCapacity(quarterSamples)
        for _ in 0..<quarterSamples {
            let (l, _) = dsp.nextStereoSample(isPlaying: true, grainLevel: .off, masterVolume: 0.9)
            XCTAssertTrue(l.isFinite)
            holdSamples.append(l)
        }
        XCTAssertTrue(dsp.isBurstActive)
        XCTAssertGreaterThan(rms(of: holdSamples), 0.01)

        let totalSamples = Int((0.58 * 44_100.0).rounded())
        for _ in quarterSamples..<totalSamples {
            let (l, _) = dsp.nextStereoSample(isPlaying: true, grainLevel: .off, masterVolume: 0.9)
            XCTAssertTrue(l.isFinite)
        }
        XCTAssertFalse(dsp.isBurstActive)

        for _ in 0..<512 {
            let (l, r) = dsp.nextStereoSample(isPlaying: true, grainLevel: .off, masterVolume: 0.9)
            XCTAssertEqual(l, 0)
            XCTAssertEqual(r, 0)
        }
    }
}
