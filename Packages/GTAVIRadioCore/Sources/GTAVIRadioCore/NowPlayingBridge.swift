import Foundation
import MediaPlayer

#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

@MainActor
public final class NowPlayingBridge {
    private var targetsRegistered = false
    private var artworkCache: [URL: MPMediaItemArtwork] = [:]

    public var onPlay: (() -> Void)?
    public var onPause: (() -> Void)?
    public var onTogglePlayPause: (() -> Void)?
    public var onNextStation: (() -> Void)?
    public var onPreviousStation: (() -> Void)?

    public init() {}

    public func configureRemoteCommands() {
        guard !targetsRegistered else { return }
        targetsRegistered = true

        let center = MPRemoteCommandCenter.shared()

        Self.registerTarget(on: center.playCommand) { [weak self] in
            Task { @MainActor in self?.onPlay?() }
        }
        Self.registerTarget(on: center.pauseCommand) { [weak self] in
            Task { @MainActor in self?.onPause?() }
        }
        Self.registerTarget(on: center.togglePlayPauseCommand) { [weak self] in
            Task { @MainActor in self?.onTogglePlayPause?() }
        }
        Self.registerTarget(on: center.nextTrackCommand) { [weak self] in
            Task { @MainActor in self?.onNextStation?() }
        }
        Self.registerTarget(on: center.previousTrackCommand) { [weak self] in
            Task { @MainActor in self?.onPreviousStation?() }
        }

        // Live radio: explicitly disable seeking / scrubbing in Control Center.
        center.changePlaybackPositionCommand.isEnabled = false
        center.seekForwardCommand.isEnabled = false
        center.seekBackwardCommand.isEnabled = false
        center.skipForwardCommand.isEnabled = false
        center.skipBackwardCommand.isEnabled = false
    }

    public func update(
        station: Station?,
        track: TrackEntry?,
        isPlaying: Bool,
        logoURL: URL?,
        language: ResolvedLanguage = .en
    ) {
        let infoCenter = MPNowPlayingInfoCenter.default()
        guard let station else {
            infoCenter.nowPlayingInfo = nil
            #if os(macOS)
            infoCenter.playbackState = .stopped
            #endif
            return
        }

        let stationName = RadioStrings(language: language).stationName(for: station)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track?.title ?? stationName,
            MPMediaItemPropertyArtist: track?.artist ?? station.hosts ?? stationName,
            MPMediaItemPropertyAlbumTitle: "\(stationName) · Leonida FM",
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]

        if let logoURL, let artwork = loadArtwork(from: logoURL) {
            info[MPMediaItemPropertyArtwork] = artwork
        }

        infoCenter.nowPlayingInfo = info
        #if os(macOS)
        infoCenter.playbackState = isPlaying ? .playing : .paused
        #endif
    }

    private func loadArtwork(from url: URL) -> MPMediaItemArtwork? {
        if let cached = artworkCache[url] {
            return cached
        }
        guard let artwork = Self.makeArtwork(from: url) else {
            return nil
        }
        artworkCache[url] = artwork
        return artwork
    }

    // Defined nonisolated so the ObjC callback does not inherit @MainActor isolation:
    // MPRemoteCommandCenter invokes targets off the main thread.
    private nonisolated static func registerTarget(
        on command: MPRemoteCommand,
        handler: @escaping @Sendable () -> Void
    ) {
        command.isEnabled = true
        command.addTarget { _ in
            handler()
            return .success
        }
    }

    // Defined nonisolated so MPMediaItemArtwork's requestHandler is safe when MediaPlayer
    // evaluates it on a background GCD worker queue.
    private nonisolated static func makeArtwork(from url: URL) -> MPMediaItemArtwork? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        #if canImport(AppKit)
        guard let probe = NSImage(data: data) else { return nil }
        let bounds = probe.size
        return MPMediaItemArtwork(boundsSize: bounds) { _ in
            NSImage(data: data) ?? NSImage(size: bounds)
        }
        #elseif canImport(UIKit)
        guard let probe = UIImage(data: data) else { return nil }
        let bounds = probe.size
        return MPMediaItemArtwork(boundsSize: bounds) { _ in
            UIImage(data: data) ?? UIImage()
        }
        #else
        return nil
        #endif
    }
}
