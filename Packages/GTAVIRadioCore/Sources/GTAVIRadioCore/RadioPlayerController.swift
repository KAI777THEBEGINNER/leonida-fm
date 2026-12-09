import AVFoundation
import Foundation
import Observation

@MainActor
@Observable
public final class RadioPlayerController {
    public private(set) var library: LoadedRadioLibrary?
    public private(set) var stations: [Station] = []
    public private(set) var missingAudioIDs: Set<String> = []
    public private(set) var activeStation: Station?
    public private(set) var isPlaying: Bool = false
    public private(set) var libraryError: String?
    public private(set) var playbackNotice: String?
    public private(set) var liveClockDate: Date = Date()
    public private(set) var starredStationIDs: Set<String>

    public var libraryURL: URL {
        didSet {
            defaults.set(libraryURL.path, forKey: RadioDefaults.Keys.libraryPath)
        }
    }

    public var selectedTab: StationTab {
        didSet {
            defaults.set(selectedTab.rawValue, forKey: RadioDefaults.Keys.selectedTab)
        }
    }

    public var sortOrder: StationSortOrder {
        didSet {
            defaults.set(sortOrder.rawValue, forKey: RadioDefaults.Keys.sortOrder)
        }
    }

    public var searchQuery: String = ""

    public var volume: Float {
        didSet {
            let clamped = min(1.0, max(0.0, volume))
            if volume != clamped {
                volume = clamped
                return
            }
            defaults.set(clamped, forKey: RadioDefaults.Keys.volume)
            applyOutputVolume()
        }
    }

    public var isMuted: Bool {
        didSet {
            defaults.set(isMuted, forKey: RadioDefaults.Keys.isMuted)
            applyOutputVolume()
        }
    }

    public var grainLevel: AnalogGrainLevel {
        didSet {
            defaults.set(grainLevel.rawValue, forKey: RadioDefaults.Keys.grainLevel)
            syncNoiseSynthesizer()
        }
    }

    public var tuningStaticEnabled: Bool {
        didSet {
            defaults.set(tuningStaticEnabled, forKey: RadioDefaults.Keys.tuningStaticEnabled)
        }
    }

    public var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: RadioDefaults.Keys.language)
            refreshLocalizedMessages()
        }
    }

    public var heroFontStyle: HeroFontStyle {
        didSet {
            defaults.set(heroFontStyle.rawValue, forKey: RadioDefaults.Keys.heroFontStyle)
        }
    }

    /// Raw user input from Settings. Empty string means "local files only".
    public var remoteAudioBaseURLString: String {
        didSet {
            defaults.set(remoteAudioBaseURLString, forKey: RadioDefaults.Keys.remoteAudioBaseURL)
        }
    }

    /// Validated remote root used for streaming; `nil` for invalid or empty input.
    public var resolvedRemoteAudioBaseURL: URL? {
        Self.validatedRemoteAudioBaseURL(from: remoteAudioBaseURLString)
    }

    /// Shared validation so Settings can flag bad input before it is applied.
    public nonisolated static func validatedRemoteAudioBaseURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else {
            return nil
        }
        return url
    }

    public var resolvedLanguage: ResolvedLanguage {
        language.resolve()
    }

    public var strings: RadioStrings {
        RadioStrings(language: resolvedLanguage)
    }

    private let defaults: UserDefaults
    private let loader: any RadioLibraryLoading
    private let favoritesStore: StationFavoritesStore
    private let noiseSynthesizer: RadioNoiseSynthesizer
    private let nowPlayingBridge: NowPlayingBridge
    private let player: AVPlayer
    private let bundledMetadataURL: URL?

    private var tuneGeneration: UInt64 = 0
    private var fadeTask: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?
    private var timeObserverToken: Any?
    private var endObserver: NSObjectProtocol?
    private var itemFailureObserver: NSObjectProtocol?
    private var itemStatusObservation: NSKeyValueObservation?
    private var lastSkipTimestamp: TimeInterval = 0
    private var lastPublishedTrackKey: String?
    private var lastLibraryError: RadioLibraryError?
    private var lastMissingAudioStation: Station?
    private var lastFailedRemoteStation: Station?
    private var lastFailedRemoteDetail: String?

    public init(
        defaults: UserDefaults = .standard,
        loader: any RadioLibraryLoading = LocalDirectoryLibraryLoader(),
        autoLoad: Bool = true,
        bundledMetadataURL: URL? = Bundle.main.resourceURL?
            .appendingPathComponent("BundledMetadata", isDirectory: true)
    ) {
        self.defaults = defaults
        self.loader = loader
        self.bundledMetadataURL = bundledMetadataURL
        self.favoritesStore = StationFavoritesStore(defaults: defaults)
        self.starredStationIDs = favoritesStore.starredIDs
        self.noiseSynthesizer = RadioNoiseSynthesizer()
        self.nowPlayingBridge = NowPlayingBridge()
        self.player = AVPlayer()
        self.player.automaticallyWaitsToMinimizeStalling = false
        self.remoteAudioBaseURLString =
            defaults.string(forKey: RadioDefaults.Keys.remoteAudioBaseURL) ?? ""

        let savedPath = defaults.string(forKey: RadioDefaults.Keys.libraryPath) ?? RadioDefaults.defaultLibraryPath
        self.libraryURL = URL(fileURLWithPath: savedPath, isDirectory: true)

        if let rawTab = defaults.string(forKey: RadioDefaults.Keys.selectedTab),
           let tab = StationTab(rawValue: rawTab) {
            self.selectedTab = tab
        } else {
            self.selectedTab = .all
        }

        if let rawSort = defaults.string(forKey: RadioDefaults.Keys.sortOrder),
           let sort = StationSortOrder(rawValue: rawSort) {
            self.sortOrder = sort
        } else {
            self.sortOrder = .featured
        }

        if defaults.object(forKey: RadioDefaults.Keys.volume) != nil {
            self.volume = min(1.0, max(0.0, defaults.float(forKey: RadioDefaults.Keys.volume)))
        } else {
            self.volume = 0.85
        }

        self.isMuted = defaults.bool(forKey: RadioDefaults.Keys.isMuted)

        if let rawGrain = defaults.string(forKey: RadioDefaults.Keys.grainLevel),
           let level = AnalogGrainLevel(rawValue: rawGrain) {
            self.grainLevel = level
        } else {
            self.grainLevel = .subtle
        }

        if defaults.object(forKey: RadioDefaults.Keys.tuningStaticEnabled) != nil {
            self.tuningStaticEnabled = defaults.bool(forKey: RadioDefaults.Keys.tuningStaticEnabled)
        } else {
            self.tuningStaticEnabled = true
        }

        if let rawLanguage = defaults.string(forKey: RadioDefaults.Keys.language),
           let savedLanguage = AppLanguage(rawValue: rawLanguage) {
            self.language = savedLanguage
        } else {
            self.language = .system
        }

        if let rawHeroFont = defaults.string(forKey: RadioDefaults.Keys.heroFontStyle),
           let savedHeroFont = HeroFontStyle(rawValue: rawHeroFont) {
            self.heroFontStyle = savedHeroFont
        } else {
            self.heroFontStyle = .mrDafoe
        }

        configureNowPlayingCallbacks()
        startClockLoop()

        if autoLoad {
            loadLibrary(from: libraryURL)
        }
    }

    public var visibleStations: [Station] {
        let filtered = LiveClockEngine.filterStations(
            stations,
            tab: selectedTab,
            starredIDs: starredStationIDs,
            searchQuery: searchQuery
        )
        return LiveClockEngine.sortStations(
            filtered,
            order: sortOrder,
            language: resolvedLanguage
        )
    }

    public var activeLiveTrack: TrackEntry? {
        guard let activeStation else { return nil }
        return liveTrack(for: activeStation)
    }

    public func liveTrack(for station: Station, at date: Date? = nil) -> TrackEntry? {
        let now = date ?? liveClockDate
        let epoch = library?.manifest.clockEpochSeconds ?? 0
        let pos = LiveClockEngine.liveTime(
            at: now.timeIntervalSince1970,
            duration: station.duration,
            skips: station.skips,
            epoch: epoch
        )
        return LiveClockEngine.currentTrack(at: pos, in: station.tracks)
    }

    public func logoURL(for station: Station) -> URL? {
        library?.logoURL(for: station)
    }

    public var loadscreenURLs: [URL] {
        library?.loadscreenURLs ?? []
    }

    public func isStarred(_ station: Station) -> Bool {
        starredStationIDs.contains(station.id)
    }

    public func toggleStar(for station: Station) {
        favoritesStore.toggle(station.id)
        starredStationIDs = favoritesStore.starredIDs
    }

    public func loadLibrary(from directoryURL: URL) {
        libraryURL = directoryURL
        do {
            let loaded = try loader.load(
                from: directoryURL,
                fallbackMetadataURL: bundledMetadataURL,
                audioBaseURL: resolvedRemoteAudioBaseURL
            )
            library = loaded
            stations = loaded.stations
            missingAudioIDs = loaded.missingAudioIDs
            lastLibraryError = nil
            lastMissingAudioStation = nil
            lastFailedRemoteStation = nil
            lastFailedRemoteDetail = nil
            libraryError = nil
            playbackNotice = nil

            let savedStationID = defaults.string(forKey: RadioDefaults.Keys.lastStationID)
            if let activeID = activeStation?.id,
               let refreshed = loaded.stations.first(where: { $0.id == activeID }) {
                activeStation = refreshed
            } else if let savedStationID,
                      let saved = loaded.stations.first(where: { $0.id == savedStationID }) {
                activeStation = saved
            } else {
                activeStation = loaded.stations.first
            }

            if isPlaying, let current = activeStation {
                tune(to: current, fireBurst: false)
            } else {
                updateNowPlaying(force: true)
            }
        } catch {
            library = nil
            stations = []
            missingAudioIDs = []
            lastMissingAudioStation = nil
            lastFailedRemoteStation = nil
            lastFailedRemoteDetail = nil
            pause(immediate: true)
            activeStation = nil
            if let libErr = error as? RadioLibraryError {
                lastLibraryError = libErr
                libraryError = libErr.localizedMessage(in: resolvedLanguage)
            } else {
                lastLibraryError = nil
                libraryError = error.localizedDescription
            }
            updateNowPlaying(force: true)
        }
    }

    public func applyRemoteAudioBaseURL(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        remoteAudioBaseURLString = trimmed
        loadLibrary(from: libraryURL)
    }

    public func tune(to station: Station, fireBurst: Bool = true) {
        guard let library else { return }

        let hadAudibleAudio = player.rate > 0 && player.volume > 0.001 && !isMuted
        let outgoingVolume = player.volume

        tuneGeneration &+= 1
        let gen = tuneGeneration
        fadeTask?.cancel()
        fadeTask = nil
        clearPlayerObservers()

        activeStation = station
        defaults.set(station.id, forKey: RadioDefaults.Keys.lastStationID)
        lastMissingAudioStation = nil
        lastFailedRemoteStation = nil
        lastFailedRemoteDetail = nil
        playbackNotice = nil

        if missingAudioIDs.contains(station.id) {
            player.pause()
            player.volume = 0
            player.replaceCurrentItem(with: nil)
            isPlaying = false
            noiseSynthesizer.stopImmediately()
            lastMissingAudioStation = station
            playbackNotice = strings.missingAudioNotice(
                stationName: strings.stationName(for: station),
                fileName: station.audioFile
            )
            updateNowPlaying(force: true)
            return
        }

        let shouldFadeOutOutgoing = fireBurst && hadAudibleAudio
        let outgoingFadeSeconds = shouldFadeOutOutgoing ? 0.22 : 0.0
        let shouldPlayTuningTransition = fireBurst && tuningStaticEnabled
        let tuningBurstDuration = shouldFadeOutOutgoing ? 0.68 : 0.58
        let totalHoldSeconds = shouldPlayTuningTransition ? (shouldFadeOutOutgoing ? 0.42 : 0.26) : outgoingFadeSeconds
        let fadeInDuration = shouldPlayTuningTransition ? 0.46 : 0.38

        isPlaying = true
        syncNoiseSynthesizer()
        if shouldPlayTuningTransition {
            noiseSynthesizer.triggerTuningBurst(durationSeconds: tuningBurstDuration)
        }
        updateNowPlaying(force: true)

        let audioURL = library.audioURL(for: station)
        let isRemote = !audioURL.isFileURL
        // Remote streams need a buffer before they can start; local files should start instantly.
        player.automaticallyWaitsToMinimizeStalling = isRemote
        let wallStart = ProcessInfo.processInfo.systemUptime
        let epoch = library.manifest.clockEpochSeconds

        Task { @MainActor [weak self] in
            guard let self else { return }
            let asset = AVURLAsset(url: audioURL)
            async let durationProbe = Self.probeDuration(of: asset)

            if shouldFadeOutOutgoing {
                let fadeSteps = 11
                let stepDelayNs = UInt64((outgoingFadeSeconds / Double(fadeSteps)) * 1_000_000_000)
                for step in 1...fadeSteps {
                    try? await Task.sleep(nanoseconds: stepDelayNs)
                    guard !Task.isCancelled, self.tuneGeneration == gen, self.isPlaying else {
                        _ = await durationProbe
                        return
                    }
                    let t = Float(step) / Float(fadeSteps)
                    let factor = (1.0 - t) * (1.0 - t)
                    self.player.volume = outgoingVolume * factor
                }
            }

            self.player.pause()
            self.player.volume = 0

            let probe = await durationProbe
            guard !Task.isCancelled, self.tuneGeneration == gen, self.isPlaying else { return }

            // A 404/HTML response makes the asset undecodable; fail before swapping items.
            guard probe.duration != nil else {
                self.handleStreamFailure(
                    station: station,
                    isRemote: isRemote,
                    generation: gen,
                    detail: probe.failureDescription
                )
                return
            }

            let item = AVPlayerItem(asset: asset)
            self.player.volume = 0
            self.player.isMuted = self.isMuted
            self.player.replaceCurrentItem(with: item)

            self.endObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.tuneGeneration == gen, self.isPlaying else { return }
                    self.tune(to: station, fireBurst: false)
                }
            }

            self.installStreamFailureObservers(
                for: item,
                station: station,
                isRemote: isRemote,
                generation: gen
            )

            let remainingBeforeSeek = max(0, totalHoldSeconds - (ProcessInfo.processInfo.systemUptime - wallStart))
            let targetStart = LiveClockEngine.liveTime(
                at: Date().timeIntervalSince1970 + remainingBeforeSeek,
                duration: station.duration,
                skips: station.skips,
                epoch: epoch
            )
            let initialSeek = CMTime(seconds: targetStart, preferredTimescale: 600)
            await self.player.seek(to: initialSeek, toleranceBefore: .zero, toleranceAfter: .zero)
            guard !Task.isCancelled, self.tuneGeneration == gen, self.isPlaying else { return }

            let remainingAfterSeek = totalHoldSeconds - (ProcessInfo.processInfo.systemUptime - wallStart)
            if remainingAfterSeek > 0.01 {
                try? await Task.sleep(nanoseconds: UInt64(remainingAfterSeek * 1_000_000_000))
                guard !Task.isCancelled, self.tuneGeneration == gen, self.isPlaying else { return }
            }

            let drift = abs((ProcessInfo.processInfo.systemUptime - wallStart) - totalHoldSeconds)
            if drift > 0.20 {
                let livePos = LiveClockEngine.liveTime(
                    at: Date().timeIntervalSince1970,
                    duration: station.duration,
                    skips: station.skips,
                    epoch: epoch
                )
                let adjusted = CMTime(seconds: livePos, preferredTimescale: 600)
                await self.player.seek(to: adjusted, toleranceBefore: .zero, toleranceAfter: .zero)
                guard !Task.isCancelled, self.tuneGeneration == gen, self.isPlaying else { return }
            }

            self.player.play()
            self.installSkipObserver(for: station, generation: gen)
            self.rampPlayerVolume(generation: gen, durationSeconds: fadeInDuration)
        }
    }

    public func play() {
        if let station = activeStation {
            tune(to: station, fireBurst: true)
        } else if let fallback = visibleStations.first ?? stations.first {
            tune(to: fallback, fireBurst: true)
        }
    }

    public func pause() {
        pause(immediate: false)
    }

    private func pause(immediate: Bool) {
        let wasAudible = !immediate
            && ((player.rate > 0 && player.volume > 0.001 && !isMuted)
                || (isPlaying && grainLevel != .off && !isMuted))
        let startPlayerVolume = player.volume
        let startNoiseVolume = isMuted ? 0.0 : Double(volume)
        let currentGrain = grainLevel

        tuneGeneration &+= 1
        let gen = tuneGeneration
        fadeTask?.cancel()
        fadeTask = nil
        clearPlayerObservers()
        isPlaying = false
        updateNowPlaying(force: true)

        guard wasAudible else {
            player.pause()
            player.volume = 0
            noiseSynthesizer.stopImmediately()
            return
        }

        fadeTask = Task { @MainActor [weak self] in
            let steps = 14
            let duration = 0.28
            let stepDelayNs = UInt64((duration / Double(steps)) * 1_000_000_000)
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: stepDelayNs)
                guard let self, !Task.isCancelled, self.tuneGeneration == gen, !self.isPlaying else {
                    return
                }
                let t = Float(step) / Float(steps)
                let factor = (1.0 - t) * (1.0 - t)
                self.player.volume = startPlayerVolume * factor
                self.noiseSynthesizer.update(
                    isPlaying: true,
                    grainLevel: currentGrain,
                    volume: startNoiseVolume * Double(factor)
                )
            }
            guard let self, !Task.isCancelled, self.tuneGeneration == gen, !self.isPlaying else {
                return
            }
            self.player.pause()
            self.player.volume = 0
            self.noiseSynthesizer.stopImmediately()
            self.fadeTask = nil
        }
    }

    public func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    public func tuneNext() {
        stepStation(delta: 1)
    }

    public func tunePrevious() {
        stepStation(delta: -1)
    }

    public func toggleMute() {
        isMuted.toggle()
    }

    private func stepStation(delta: Int) {
        let pool = visibleStations.isEmpty ? stations : visibleStations
        guard !pool.isEmpty else { return }
        let ids = pool.map(\.id)
        guard let nextIndex = LiveClockEngine.stepStation(ids: ids, currentID: activeStation?.id, delta: delta) else {
            return
        }
        tune(to: pool[nextIndex], fireBurst: true)
    }

    private func applyOutputVolume() {
        let effective = isMuted ? 0 : volume
        player.isMuted = isMuted
        if fadeTask == nil && isPlaying {
            player.volume = effective
        }
        syncNoiseSynthesizer()
    }

    private func syncNoiseSynthesizer() {
        let effective = isMuted ? 0.0 : Double(volume)
        noiseSynthesizer.update(isPlaying: isPlaying, grainLevel: grainLevel, volume: effective)
    }

    private func rampPlayerVolume(generation: UInt64, durationSeconds: Double = 0.38) {
        fadeTask?.cancel()
        let target = isMuted ? 0 : volume
        if target <= 0.001 {
            player.volume = 0
            return
        }
        fadeTask = Task { @MainActor [weak self] in
            let steps = 16
            let stepDelayNs = UInt64((max(0.08, durationSeconds) / Double(steps)) * 1_000_000_000)
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: stepDelayNs)
                guard let self, !Task.isCancelled, self.tuneGeneration == generation, self.isPlaying else {
                    return
                }
                let currentTarget = self.isMuted ? 0 : self.volume
                let t = Float(step) / Float(steps)
                let eased = 0.5 * (1.0 - cos(Float.pi * t))
                self.player.volume = currentTarget * eased
            }
            self?.fadeTask = nil
        }
    }

    private func installSkipObserver(for station: Station, generation: UInt64) {
        guard !station.skips.isEmpty else { return }
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let sec = time.seconds
            Task { @MainActor [weak self] in
                guard let self,
                      self.tuneGeneration == generation,
                      self.isPlaying,
                      sec.isFinite else { return }
                let nowUptime = ProcessInfo.processInfo.systemUptime
                guard nowUptime - self.lastSkipTimestamp >= 1.5 else { return }
                if let target = LiveClockEngine.skipTarget(
                    for: sec,
                    duration: station.duration,
                    skips: station.skips
                ) {
                    self.lastSkipTimestamp = nowUptime
                    let cm = CMTime(seconds: target, preferredTimescale: 600)
                    await self.player.seek(to: cm, toleranceBefore: .zero, toleranceAfter: .zero)
                }
            }
        }
    }

    private func clearPlayerObservers() {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        if let itemFailureObserver {
            NotificationCenter.default.removeObserver(itemFailureObserver)
            self.itemFailureObserver = nil
        }
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
    }

    /// Loads the asset duration off the main hop so a dead URL fails fast and loud.
    private nonisolated static func probeDuration(
        of asset: AVURLAsset
    ) async -> (duration: CMTime?, failureDescription: String?) {
        do {
            let duration = try await asset.load(.duration)
            return (duration, nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    private func installStreamFailureObservers(
        for item: AVPlayerItem,
        station: Station,
        isRemote: Bool,
        generation: UInt64
    ) {
        itemFailureObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] notification in
            let detail = (notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? NSError)?
                .localizedDescription
            Task { @MainActor [weak self] in
                self?.handleStreamFailure(
                    station: station,
                    isRemote: isRemote,
                    generation: generation,
                    detail: detail
                )
            }
        }

        itemStatusObservation = item.observe(\.status, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self, self.player.currentItem?.status == .failed else { return }
                self.handleStreamFailure(
                    station: station,
                    isRemote: isRemote,
                    generation: generation,
                    detail: self.player.currentItem?.error?.localizedDescription
                )
            }
        }
    }

    private func handleStreamFailure(
        station: Station,
        isRemote: Bool,
        generation: UInt64,
        detail: String?
    ) {
        guard tuneGeneration == generation, isPlaying else { return }

        player.pause()
        player.volume = 0
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        noiseSynthesizer.stopImmediately()
        clearPlayerObservers()

        if isRemote {
            lastFailedRemoteStation = station
            lastFailedRemoteDetail = detail
            playbackNotice = strings.remoteStreamFailedNotice(
                stationName: strings.stationName(for: station),
                detail: detail
            )
        } else {
            lastMissingAudioStation = station
            playbackNotice = strings.missingAudioNotice(
                stationName: strings.stationName(for: station),
                fileName: station.audioFile
            )
        }
        updateNowPlaying(force: true)
    }

    private func startClockLoop() {
        clockTask?.cancel()
        clockTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled else { break }
                self.liveClockDate = Date()
                self.updateNowPlaying(force: false)
            }
        }
    }

    private func configureNowPlayingCallbacks() {
        nowPlayingBridge.configureRemoteCommands()
        nowPlayingBridge.onPlay = { [weak self] in self?.play() }
        nowPlayingBridge.onPause = { [weak self] in self?.pause() }
        nowPlayingBridge.onTogglePlayPause = { [weak self] in self?.togglePlayPause() }
        nowPlayingBridge.onNextStation = { [weak self] in self?.tuneNext() }
        nowPlayingBridge.onPreviousStation = { [weak self] in self?.tunePrevious() }
    }

    private func refreshLocalizedMessages() {
        if let lastLibraryError {
            libraryError = lastLibraryError.localizedMessage(in: resolvedLanguage)
        }
        if let station = lastMissingAudioStation {
            playbackNotice = strings.missingAudioNotice(
                stationName: strings.stationName(for: station),
                fileName: station.audioFile
            )
        } else if let station = lastFailedRemoteStation {
            playbackNotice = strings.remoteStreamFailedNotice(
                stationName: strings.stationName(for: station),
                detail: lastFailedRemoteDetail
            )
        }
        updateNowPlaying(force: true)
    }

    private func updateNowPlaying(force: Bool) {
        let track = activeLiveTrack
        let key = "\(activeStation?.id ?? "none")|\(isPlaying)|\(track?.id ?? "none")|\(resolvedLanguage.rawValue)"
        guard force || key != lastPublishedTrackKey else { return }
        lastPublishedTrackKey = key
        let logo = activeStation.flatMap { logoURL(for: $0) }
        nowPlayingBridge.update(
            station: activeStation,
            track: track,
            isPlaying: isPlaying,
            logoURL: logo,
            language: resolvedLanguage
        )
    }
}
