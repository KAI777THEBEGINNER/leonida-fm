import AVFAudio
import Foundation
import os

public struct NoiseDSPProcessor: Sendable {
    public private(set) var sampleRate: Double
    private var rngState: UInt64 = 0x9E3779B97F4A7C15

    // 3-pole Paul Kellet pink noise state
    private var b0: Double = 0
    private var b1: Double = 0
    private var b2: Double = 0

    // Warm FM bandpass biquad state
    private var a1: Double = 0
    private var a2: Double = 0
    private var bpB0: Double = 0
    private var bpB1: Double = 0
    private var bpB2: Double = 0
    private var x1: Double = 0
    private var x2: Double = 0
    private var y1: Double = 0
    private var y2: Double = 0

    // Slow signal drift LFO phases & crackle envelope
    private var driftPhaseA: Double = 0
    private var driftPhaseB: Double = 1.1
    private var crackleEnv: Double = 0
    private var cracklePolarity: Double = 1.0

    // Tuning burst state
    public private(set) var burstRemainingSamples: Int = 0
    private var burstTotalSamples: Int = 0
    private var sweepPhase: Double = 0

    // Stereo decorrelation short delay line (3 samples)
    private var delay0: Double = 0
    private var delay1: Double = 0
    private var delay2: Double = 0

    public init(sampleRate: Double = 44_100, seed: UInt64 = 0x6A09E667F3BCC909) {
        self.sampleRate = max(8_000, sampleRate)
        self.rngState = seed == 0 ? 0x6A09E667F3BCC909 : seed
        configureBandpass(centerHz: 1_450, q: 0.72)
    }

    public mutating func setSampleRate(_ newRate: Double) {
        let clamped = max(8_000, newRate)
        guard abs(clamped - sampleRate) > 1.0 else { return }
        sampleRate = clamped
        configureBandpass(centerHz: 1_450, q: 0.72)
    }

    public mutating func triggerBurst(durationSeconds: Double = 0.58) {
        let count = max(1, Int((max(0.05, durationSeconds) * sampleRate).rounded()))
        burstTotalSamples = count
        burstRemainingSamples = count
        sweepPhase = 0
    }

    public mutating func clearBurst() {
        burstRemainingSamples = 0
        burstTotalSamples = 0
    }

    public var isBurstActive: Bool {
        burstRemainingSamples > 0
    }

    public mutating func nextStereoSample(
        isPlaying: Bool,
        grainLevel: AnalogGrainLevel,
        masterVolume: Double
    ) -> (Float, Float) {
        let vol = min(1.0, max(0.0, masterVolume))
        let burstActive = burstRemainingSamples > 0
        guard isPlaying, vol > 0.0001, (grainLevel != .off || burstActive) else {
            // Advance burst counter even when muted so burst expires cleanly on time.
            if burstRemainingSamples > 0 {
                burstRemainingSamples -= 1
            }
            crackleEnv *= 0.92
            return (0, 0)
        }

        let white = nextBipolar()
        // Paul Kellet pink filter
        b0 = 0.99765 * b0 + white * 0.0990460
        b1 = 0.96300 * b1 + white * 0.2965164
        b2 = 0.57000 * b2 + white * 1.0526913
        let pink = (b0 + b1 + b2 + white * 0.1848) * 0.22
        let rawNoise = 0.72 * pink + 0.28 * white

        // Warm FM bandpass
        let filtered = bpB0 * rawNoise + bpB1 * x1 + bpB2 * x2 - a1 * y1 - a2 * y2
        x2 = x1
        x1 = rawNoise
        y2 = y1
        y1 = filtered

        // Slow analog signal breathing
        driftPhaseA += (2.0 * Double.pi * 0.17) / sampleRate
        driftPhaseB += (2.0 * Double.pi * 0.41) / sampleRate
        if driftPhaseA > 2.0 * Double.pi { driftPhaseA -= 2.0 * Double.pi }
        if driftPhaseB > 2.0 * Double.pi { driftPhaseB -= 2.0 * Double.pi }
        let drift = 0.84 + 0.16 * sin(driftPhaseA) * cos(driftPhaseB)

        // Electrostatic dust / film-grain crackle
        let crackleDecay = exp(-1.0 / (0.0012 * sampleRate))
        crackleEnv *= crackleDecay

        var bedOutput = 0.0
        if grainLevel != .off {
            let bedGain: Double
            let crackleRateHz: Double
            let crackleAmp: Double
            switch grainLevel {
            case .off:
                bedGain = 0
                crackleRateHz = 0
                crackleAmp = 0
            case .subtle:
                bedGain = 0.011
                crackleRateHz = 1.8
                crackleAmp = 0.024
            case .rich:
                bedGain = 0.030
                crackleRateHz = 4.2
                crackleAmp = 0.052
            }

            if nextUnit() < (crackleRateHz / sampleRate) {
                let amp = crackleAmp * (0.45 + 0.55 * nextUnit())
                if amp > crackleEnv {
                    crackleEnv = amp
                    cracklePolarity = nextUnit() < 0.5 ? 1.0 : -1.0
                }
            }
            let crackleSample = crackleEnv * cracklePolarity * (0.65 + 0.35 * abs(white))
            bedOutput = filtered * bedGain * drift + crackleSample
        }

        // Tuning burst (FM static + subtle heterodyne sweep + crackles)
        var burstOutput = 0.0
        if burstRemainingSamples > 0 && burstTotalSamples > 0 {
            let elapsedSamples = burstTotalSamples - burstRemainingSamples
            let progress = Double(elapsedSamples) / Double(burstTotalSamples)
            let elapsedSeconds = Double(elapsedSamples) / sampleRate
            let burstDurationSeconds = Double(burstTotalSamples) / sampleRate

            let attackDuration = burstDurationSeconds > 0.30 ? 0.025 : 0.008
            let attack = min(1.0, elapsedSeconds / attackDuration)
            let attackEnv = sin(0.5 * Double.pi * attack)
            let decayEnv: Double
            if progress < 0.48 {
                decayEnv = 1.0
            } else {
                let tail = (progress - 0.48) / 0.52
                decayEnv = 0.5 * (1.0 + cos(Double.pi * min(1.0, tail)))
            }
            let env = attackEnv * decayEnv

            if nextUnit() < (36.0 / sampleRate) {
                let burstAmp = 0.070 * (0.4 + 0.6 * nextUnit()) * env
                if burstAmp > crackleEnv {
                    crackleEnv = burstAmp
                    cracklePolarity = nextUnit() < 0.5 ? 1.0 : -1.0
                }
            }

            // Subtle downward FM carrier glide scaled proportionally to burst duration
            let chirpDuration = max(0.08, min(0.34, burstDurationSeconds * 0.55))
            let chirpWindow = max(0.0, 1.0 - (elapsedSeconds / chirpDuration))
            let chirpFreq = 1_850.0 * exp(-1.35 * (1.0 - chirpWindow))
            sweepPhase += (2.0 * Double.pi * chirpFreq) / sampleRate
            if sweepPhase > 2.0 * Double.pi { sweepPhase -= 2.0 * Double.pi }
            let chirp = sin(sweepPhase) * 0.028 * chirpWindow * attackEnv

            let burstCrackle = crackleEnv * cracklePolarity * (0.65 + 0.35 * abs(white))
            burstOutput = (filtered * 0.165 + rawNoise * 0.030) * env + chirp + burstCrackle * 0.45 * env
            burstRemainingSamples -= 1
        }

        let mono = tanh((bedOutput + burstOutput) * vol)
        let clampedMono = min(0.95, max(-0.95, mono))

        // Subtle 3-sample decorrelation on right channel for natural stereo FM width
        let right = 0.86 * clampedMono + 0.14 * delay2
        delay2 = delay1
        delay1 = delay0
        delay0 = clampedMono

        return (Float(clampedMono), Float(min(0.95, max(-0.95, right))))
    }

    private mutating func configureBandpass(centerHz: Double, q: Double) {
        let clampedHz = min(sampleRate * 0.42, max(120.0, centerHz))
        let omega = 2.0 * Double.pi * clampedHz / sampleRate
        let alpha = sin(omega) / (2.0 * max(0.1, q))
        let a0 = 1.0 + alpha
        bpB0 = alpha / a0
        bpB1 = 0.0
        bpB2 = -alpha / a0
        a1 = (-2.0 * cos(omega)) / a0
        a2 = (1.0 - alpha) / a0
        x1 = 0
        x2 = 0
        y1 = 0
        y2 = 0
    }

    private mutating func nextUInt64() -> UInt64 {
        var x = rngState
        x ^= x >> 12
        x ^= x << 25
        x ^= x >> 27
        rngState = x
        return x &* 2685821657736338717
    }

    private mutating func nextUnit() -> Double {
        let top53 = nextUInt64() >> 11
        return Double(top53) / Double(1 << 53)
    }

    private mutating func nextBipolar() -> Double {
        nextUnit() * 2.0 - 1.0
    }
}

@MainActor
public final class RadioNoiseSynthesizer {
    private struct ControlState: Sendable {
        var isPlaying: Bool = false
        var grainLevel: AnalogGrainLevel = .subtle
        var masterVolume: Double = 0.85
        var pendingBurstDuration: Double?
        var dsp = NoiseDSPProcessor(sampleRate: 44_100)
    }

    private let stateLock = OSAllocatedUnfairLock(initialState: ControlState())
    nonisolated(unsafe) private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var configTask: Task<Void, Never>?
    private var burstStopTask: Task<Void, Never>?

    public init() {
        configTask = Task { @MainActor [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .AVAudioEngineConfigurationChange) {
                guard !Task.isCancelled else { break }
                self?.handleEngineConfigurationChange()
            }
        }
    }

    deinit {
        configTask?.cancel()
        burstStopTask?.cancel()
        engine?.stop()
    }

    public func update(isPlaying: Bool, grainLevel: AnalogGrainLevel, volume: Double) {
        let burstActive = stateLock.withLock { state in
            state.isPlaying = isPlaying
            state.grainLevel = grainLevel
            state.masterVolume = min(1.0, max(0.0, volume))
            if !isPlaying {
                state.pendingBurstDuration = nil
                state.dsp.clearBurst()
            }
            return state.dsp.isBurstActive
        }
        evaluateEngineLifecycle(isPlaying: isPlaying, grainLevel: grainLevel, burstActive: burstActive)
    }

    public func triggerTuningBurst(durationSeconds: Double = 0.58) {
        let snapshot = stateLock.withLock { state -> (Bool, AnalogGrainLevel) in
            state.pendingBurstDuration = durationSeconds
            return (state.isPlaying, state.grainLevel)
        }
        guard snapshot.0 else { return }
        startEngineIfNeeded()

        burstStopTask?.cancel()
        let waitNs = UInt64((durationSeconds + 0.12) * 1_000_000_000)
        burstStopTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: waitNs)
            guard let self, !Task.isCancelled else { return }
            let status = self.stateLock.withLock { state in
                (state.isPlaying, state.grainLevel, state.dsp.isBurstActive || state.pendingBurstDuration != nil)
            }
            self.evaluateEngineLifecycle(isPlaying: status.0, grainLevel: status.1, burstActive: status.2)
        }
    }

    public func stopImmediately() {
        burstStopTask?.cancel()
        burstStopTask = nil
        stateLock.withLock { state in
            state.isPlaying = false
            state.pendingBurstDuration = nil
            state.dsp.clearBurst()
        }
        stopEngine()
    }

    private func evaluateEngineLifecycle(isPlaying: Bool, grainLevel: AnalogGrainLevel, burstActive: Bool) {
        if isPlaying && (grainLevel != .off || burstActive) {
            startEngineIfNeeded()
        } else {
            stopEngine()
        }
    }

    private func startEngineIfNeeded() {
        if let engine, engine.isRunning {
            return
        }
        let engine = self.engine ?? AVAudioEngine()
        let mixerFormat = engine.mainMixerNode.outputFormat(forBus: 0)
        let sampleRate = mixerFormat.sampleRate > 0 ? mixerFormat.sampleRate : 44_100
        let channels = max(1, min(2, Int(mixerFormat.channelCount > 0 ? mixerFormat.channelCount : 2)))

        guard let renderFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: AVAudioChannelCount(channels),
            interleaved: false
        ) else {
            return
        }

        stateLock.withLock { state in
            state.dsp.setSampleRate(sampleRate)
        }

        if sourceNode == nil {
            let node = Self.makeSourceNode(format: renderFormat, lock: stateLock)
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: renderFormat)
            self.sourceNode = node
            self.engine = engine
        }

        do {
            try engine.start()
        } catch {
            // Audio device unavailable (e.g., headless CI); fail softly without crashing playback.
        }
    }

    private func stopEngine() {
        guard let engine, engine.isRunning else { return }
        engine.stop()
    }

    private func handleEngineConfigurationChange() {
        let shouldRun = stateLock.withLock { state in
            state.isPlaying && (state.grainLevel != .off || state.dsp.isBurstActive)
        }
        if let sourceNode, let engine {
            engine.stop()
            engine.detach(sourceNode)
        }
        sourceNode = nil
        engine = nil
        if shouldRun {
            startEngineIfNeeded()
        }
    }

    // Defined nonisolated so the CoreAudio render callback never inherits @MainActor isolation.
    private nonisolated static func makeSourceNode(
        format: AVAudioFormat,
        lock: OSAllocatedUnfairLock<ControlState>
    ) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard abl.count > 0 else { return noErr }

            let (isPlaying, grainLevel, masterVolume, initialDSP) = lock.withLock { state -> (Bool, AnalogGrainLevel, Double, NoiseDSPProcessor) in
                if let pending = state.pendingBurstDuration {
                    state.dsp.triggerBurst(durationSeconds: pending)
                    state.pendingBurstDuration = nil
                }
                return (state.isPlaying, state.grainLevel, state.masterVolume, state.dsp)
            }
            var dsp = initialDSP

            let frames = Int(frameCount)
            let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self)
            let rightPtr = abl.count > 1 ? abl[1].mData?.assumingMemoryBound(to: Float.self) : nil

            for i in 0..<frames {
                let (l, r) = dsp.nextStereoSample(
                    isPlaying: isPlaying,
                    grainLevel: grainLevel,
                    masterVolume: masterVolume
                )
                leftPtr?[i] = l
                rightPtr?[i] = r
            }

            let updatedDSP = dsp
            lock.withLock { state in
                state.dsp = updatedDSP
            }
            return noErr
        }
    }
}
