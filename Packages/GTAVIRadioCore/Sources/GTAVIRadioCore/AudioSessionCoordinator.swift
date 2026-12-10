#if os(iOS)
import AVFoundation
import Foundation
import os

/// Owns the process-wide `AVAudioSession` for Leonida FM on iOS.
///
/// Configured for `.playback` so the radio keeps running with the screen locked and ignores the
/// silent switch, and translates hardware interruptions (calls, Siri) plus route changes
/// (AirPods / headphone disconnect) into simple main-actor callbacks for `RadioPlayerController`.
@MainActor
public final class AudioSessionCoordinator {
    /// Playback was interrupted by the system (phone call, Siri, another app taking the session).
    public var onInterruptionBegan: (() -> Void)?
    /// The interruption ended (`shouldResume` reflects the system hint).
    public var onInterruptionEnded: ((Bool) -> Void)?
    /// The active output route went away (AirPods removed, headphones unplugged).
    public var onOutputDeviceUnavailable: (() -> Void)?

    // `nonisolated(unsafe)`: observer tokens are only written on the main actor; they are read
    // from `deinit` so the coordinator can tear down its notifications when it goes away.
    nonisolated(unsafe) private var interruptionObserver: NSObjectProtocol?
    nonisolated(unsafe) private var routeChangeObserver: NSObjectProtocol?
    private var didConfigureCategory = false
    private var interruptionIsActive = false
    private let sessionQueue = DispatchQueue(label: "local.leonidafm.audio-session", qos: .utility)
    private let activationGeneration = OSAllocatedUnfairLock<UInt64>(initialState: 0)

    public init() {
        startObserving()
    }

    deinit {
        let center = NotificationCenter.default
        if let interruptionObserver {
            center.removeObserver(interruptionObserver)
        }
        if let routeChangeObserver {
            center.removeObserver(routeChangeObserver)
        }
    }

    /// Applies the playback category once at launch without forcing activation.
    public func configure() {
        guard !didConfigureCategory else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
            didConfigureCategory = true
        } catch {
            didConfigureCategory = false
        }
    }

    /// Ensures the session is `.playback` and active. Returns whether activation succeeded.
    @discardableResult
    public func activate() -> Bool {
        activationGeneration.withLock { $0 &+= 1 }
        let session = AVAudioSession.sharedInstance()
        do {
            if !didConfigureCategory || session.category != .playback {
                try session.setCategory(.playback, mode: .default, options: [])
                didConfigureCategory = true
            }
            try session.setActive(true)
            return true
        } catch {
            return false
        }
    }

    /// Deactivates the session off the main thread so pause animations never hitch,
    /// while guarding against a race if playback resumes immediately.
    public func deactivate() {
        let expectedGeneration = activationGeneration.withLock { state -> UInt64 in
            state &+= 1
            return state
        }
        let generation = activationGeneration
        sessionQueue.async {
            guard generation.withLock({ $0 }) == expectedGeneration else { return }
            do {
                try AVAudioSession.sharedInstance().setActive(
                    false,
                    options: [.notifyOthersOnDeactivation]
                )
            } catch {
                // Nothing to recover from: the session is already inactive.
            }
            // If playback resumed while `setActive(false)` was in flight, ensure the session stays active.
            if generation.withLock({ $0 }) != expectedGeneration {
                try? AVAudioSession.sharedInstance().setActive(true)
            }
        }
    }

    /// Removes the notification observers; safe to call more than once.
    public func stopObserving() {
        let center = NotificationCenter.default
        if let interruptionObserver {
            center.removeObserver(interruptionObserver)
            self.interruptionObserver = nil
        }
        if let routeChangeObserver {
            center.removeObserver(routeChangeObserver)
            self.routeChangeObserver = nil
        }
    }

    private func startObserving() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        interruptionObserver = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            // Extract plain `UInt` payloads before hopping actors: `Notification`/`userInfo`
            // are not `Sendable`, raw values are.
            let typeRaw = (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue
            let optionsRaw = (notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? NSNumber)?.uintValue
            Task { @MainActor [weak self] in
                guard let self, let typeRaw else { return }
                self.handleInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw ?? 0)
            }
        }

        routeChangeObserver = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            let reasonRaw = (notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue
            Task { @MainActor [weak self] in
                guard let self, let reasonRaw else { return }
                self.handleRouteChange(reasonRaw: reasonRaw)
            }
        }
    }

    private func handleInterruption(typeRaw: UInt, optionsRaw: UInt) {
        guard let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }

        switch type {
        case .began:
            guard !interruptionIsActive else { return }
            interruptionIsActive = true
            onInterruptionBegan?()
        case .ended:
            guard interruptionIsActive else { return }
            interruptionIsActive = false
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
            let shouldResume = options.contains(.shouldResume)
            if shouldResume {
                // Reactivate before playback restarts so the very first buffer is audible.
                _ = activate()
            }
            onInterruptionEnded?(shouldResume)
        @unknown default:
            interruptionIsActive = false
        }
    }

    private func handleRouteChange(reasonRaw: UInt) {
        guard let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
        // Standard iOS behavior: pause when AirPods / wired headphones disconnect instead of
        // blasting the radio through the built-in speaker.
        if reason == .oldDeviceUnavailable {
            onOutputDeviceUnavailable?()
        }
    }
}
#endif
