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
    public private(set) var downloadProgress: AudioDownloadProgress?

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

    public var clockTimeFormat: ClockTimeFormat {
        didSet {
            defaults.set(clockTimeFormat.rawValue, forKey: RadioDefaults.Keys.clockTimeFormat)
        }
    }

    /// Raw user input from Settings. Empty string means "local files only".
    public var remoteAudioBaseURLString: String {
        didSet {
            defaults.set(remoteAudioBaseURLString, forKey: RadioDefaults.Keys.remoteAudioBaseURL)
        }
    }

    /// Built-in default remote audio mirror used when no custom remote URL is configured.
    public let defaultRemoteAudioBaseURL: URL?

    /// Validated custom remote root used for streaming; `nil` for invalid or empty input.
    public var resolvedRemoteAudioBaseURL: URL? {
        Self.validatedRemoteAudioBaseURL(from: remoteAudioBaseURLString)
    }

    /// Active remote base URL (user override first, otherwise the built-in default mirror).
    public var effectiveRemoteAudioBaseURL: URL? {
        resolvedRemoteAudioBaseURL ?? defaultRemoteAudioBaseURL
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

    #if os(iOS)
    private let audioSession: AudioSessionCoordinator
    private let securityScope: LibrarySecurityScope
    private var shouldResumeAfterInterruption = false
    #endif

    private var tuneGeneration: UInt64 = 0
    private var fadeTask: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?
    private var downloadTask: Task<Void, Never>?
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
            .appendingPathComponent("BundledMetadata", isDirectory: true),
        defaultRemoteAudioBaseURL: URL? = URL(string: RadioDefaults.defaultRemoteAudioBaseURL)
    ) {
        self.defaults = defaults
        self.loader = loader
        self.bundledMetadataURL = bundledMetadataURL
        self.defaultRemoteAudioBaseURL = defaultRemoteAudioBaseURL
        self.favoritesStore = StationFavoritesStore(defaults: defaults)
        self.starredStationIDs = favoritesStore.starredIDs
        self.noiseSynthesizer = RadioNoiseSynthesizer()
        self.nowPlayingBridge = NowPlayingBridge()
        self.player = AVPlayer()
        self.player.automaticallyWaitsToMinimizeStalling = false
        self.remoteAudioBaseURLString =
            defaults.string(forKey: RadioDefaults.Keys.remoteAudioBaseURL) ?? ""

        #if os(iOS)
        self.audioSession = AudioSessionCoordinator()
        let scope = LibrarySecurityScope()
        self.securityScope = scope
        #endif

        let savedPath = defaults.string(forKey: RadioDefaults.Keys.libraryPath) ?? RadioDefaults.defaultLibraryPath
        #if os(iOS)
        let initialLibraryURL = Self.resolveInitialLibraryDirectory(defaults: defaults, fallbackPath: savedPath)
        self.libraryURL = initialLibraryURL
        if initialLibraryURL.path != savedPath {
            defaults.set(initialLibraryURL.path, forKey: RadioDefaults.Keys.libraryPath)
        }
        scope.begin(initialLibraryURL)
        #else
        self.libraryURL = URL(fileURLWithPath: savedPath, isDirectory: true)
        #endif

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
            #if os(iOS)
            self.volume = 1.0
            #else
            self.volume = 0.85
            #endif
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

        self.clockTimeFormat = defaults.string(forKey: RadioDefaults.Keys.clockTimeFormat)
            .flatMap(ClockTimeFormat.init(rawValue:)) ?? .twentyFourHour

        configureNowPlayingCallbacks()
        #if os(iOS)
        configureAudioSessionCallbacks()
        #endif
        startClockLoop()

        if autoLoad {
            loadLibrary(from: libraryURL)
        }
    }

    deinit {
        #if os(iOS)
        securityScope.stop()
        #endif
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

    public func formattedBroadcastTime(
        for track: TrackEntry,
        in station: Station,
        cycleOffset: Int = 0,
        at date: Date? = nil,
        calendar: Calendar = .current
    ) -> String {
        let now = date ?? liveClockDate
        let epoch = library?.manifest.clockEpochSeconds ?? 0
        guard let airDate = LiveClockEngine.broadcastDate(
            for: track.start,
            at: now,
            duration: station.duration,
            skips: station.skips,
            epoch: epoch,
            cycleOffset: cycleOffset
        ) else {
            return track.formattedStartTime
        }
        let isFuture = airDate.timeIntervalSince1970 > now.timeIntervalSince1970
        return LiveClockEngine.formatWallClockTime(
            airDate,
            format: clockTimeFormat,
            isFuture: isFuture,
            calendar: calendar
        )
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
                audioBaseURL: effectiveRemoteAudioBaseURL
            )
            applyLoadedLibrary(loaded)
        } catch {
            applyLibraryLoadError(error)
        }
    }

    public func reloadLibrary() {
        loadLibrary(from: libraryURL)
    }

    /// Applies a user-picked radio library folder.
    ///
    /// Validates the folder before mutating active library state or overwriting a working
    /// security-scoped bookmark, so picking an unrelated directory never destroys a working library.
    public func selectLibraryFolder(_ url: URL) {
        #if os(iOS)
        let alreadyScoped = securityScope.isHolding(url)
        let didStartTemp = alreadyScoped ? false : url.startAccessingSecurityScopedResource()
        do {
            // No bundled-metadata fallback while validating: an unrelated empty folder must
            // fail here instead of silently succeeding and overwriting a working bookmark.
            let loaded = try loader.load(
                from: url,
                fallbackMetadataURL: nil,
                audioBaseURL: effectiveRemoteAudioBaseURL
            )
            securityScope.adopt(url, acquiredInCaller: didStartTemp)
            persistLibraryBookmark(for: url)
            libraryURL = url
            applyLoadedLibrary(loaded)
        } catch {
            if didStartTemp {
                url.stopAccessingSecurityScopedResource()
            }
            if library == nil {
                libraryURL = url
                applyLibraryLoadError(error)
            } else {
                playbackNotice = (error as? RadioLibraryError)?.localizedMessage(in: resolvedLanguage)
                    ?? error.localizedDescription
            }
        }
        #else
        loadLibrary(from: url)
        #endif
    }

    private func applyLoadedLibrary(_ loaded: LoadedRadioLibrary) {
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
    }

    private func applyLibraryLoadError(_ error: Error) {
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

    public func applyRemoteAudioBaseURL(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        remoteAudioBaseURLString = trimmed
        loadLibrary(from: libraryURL)
    }

    private var audioStorageDirectoryURL: URL {
        library?.directoryURL ?? libraryURL
    }

    public var missingLocalAudioCount: Int {
        let targetDir = audioStorageDirectoryURL
        return stations.filter {
            LoadedRadioLibrary.existingLocalAudioURL(for: $0, in: targetDir) == nil
        }.count
    }

    @discardableResult
    public func importLocalAudioFiles(from urls: [URL]) -> Int {
        guard !urls.isEmpty else { return 0 }
        let fm = FileManager.default
        let destinationDir = audioStorageDirectoryURL
        do {
            try fm.createDirectory(at: destinationDir, withIntermediateDirectories: true)
        } catch {
            return 0
        }

        var importedCount = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            guard url.pathExtension.lowercased() == "m4a" else { continue }
            let destination = destinationDir.appendingPathComponent(url.lastPathComponent)
            if destination.standardizedFileURL == url.standardizedFileURL {
                importedCount += 1
                continue
            }
            do {
                if fm.fileExists(atPath: destination.path) {
                    try fm.removeItem(at: destination)
                }
                try fm.copyItem(at: url, to: destination)
                importedCount += 1
            } catch {
                continue
            }
        }

        if importedCount > 0 {
            reloadLibrary()
        }
        return importedCount
    }

    public func isLocallyDownloaded(_ station: Station) -> Bool {
        LoadedRadioLibrary.existingLocalAudioURL(for: station, in: audioStorageDirectoryURL) != nil
    }

    public func startOfflineAudioDownload(
        stationIDs: Set<String>? = nil,
        session: URLSession = .shared
    ) {
        guard let baseURL = effectiveRemoteAudioBaseURL else { return }
        downloadTask?.cancel()
        downloadTask = nil

        let targetDir = audioStorageDirectoryURL
        let targets = stations.filter { station in
            guard !isLocallyDownloaded(station) else { return false }
            if let stationIDs {
                return stationIDs.contains(station.id)
            }
            return true
        }
        guard !targets.isEmpty else {
            downloadProgress = AudioDownloadProgress(
                completedCount: 0,
                totalCount: 0,
                isRunning: false
            )
            return
        }

        let initialExpectedBytes = targets.reduce(Int64(0)) { $0 + RadioDefaults.estimatedByteSize(for: $1) }
        do {
            try FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)
        } catch {
            downloadProgress = AudioDownloadProgress(
                completedCount: 0,
                totalCount: targets.count,
                downloadedBytes: 0,
                totalExpectedBytes: initialExpectedBytes,
                failedStationIDs: targets.map(\.id),
                isRunning: false,
                errorMessage: error.localizedDescription
            )
            return
        }

        let total = targets.count
        downloadProgress = AudioDownloadProgress(
            completedCount: 0,
            totalCount: total,
            currentStationName: targets.first.map { strings.stationName(for: $0) },
            currentStationFraction: 0,
            downloadedBytes: 0,
            totalExpectedBytes: initialExpectedBytes,
            isRunning: true
        )

        downloadTask = Task { [weak self] in
            guard let self else { return }
            var completed = 0
            var completedBytes: Int64 = 0
            var totalExpectedBytes = initialExpectedBytes
            var failedIDs: [String] = []

            for station in targets {
                if Task.isCancelled { return }
                let displayName = self.strings.stationName(for: station)
                let estimatedForStation = RadioDefaults.estimatedByteSize(for: station)
                let completedSnapshot = completed
                let completedBytesSnapshot = completedBytes
                let totalBytesSnapshot = totalExpectedBytes
                let failedSnapshot = failedIDs
                self.downloadProgress = AudioDownloadProgress(
                    completedCount: completedSnapshot,
                    totalCount: total,
                    currentStationName: displayName,
                    currentStationFraction: 0,
                    downloadedBytes: completedBytesSnapshot,
                    totalExpectedBytes: totalBytesSnapshot,
                    failedStationIDs: failedSnapshot,
                    isRunning: true
                )

                do {
                    let actualBytes = try await Self.downloadStationFile(
                        station: station,
                        from: baseURL,
                        to: targetDir,
                        session: session
                    ) { fraction, received, expected in
                        Task { @MainActor [weak self] in
                            guard let self, self.downloadTask != nil else { return }
                            let dynamicTotal = max(
                                Int64(1),
                                totalBytesSnapshot - estimatedForStation + (expected > 0 ? expected : estimatedForStation)
                            )
                            let liveDownloaded = min(dynamicTotal, completedBytesSnapshot + received)
                            self.downloadProgress = AudioDownloadProgress(
                                completedCount: completedSnapshot,
                                totalCount: total,
                                currentStationName: displayName,
                                currentStationFraction: fraction,
                                downloadedBytes: liveDownloaded,
                                totalExpectedBytes: dynamicTotal,
                                failedStationIDs: failedSnapshot,
                                isRunning: true
                            )
                        }
                    }
                    completed += 1
                    completedBytes += actualBytes
                    totalExpectedBytes = max(completedBytes, totalExpectedBytes - estimatedForStation + actualBytes)
                    self.reloadLibrary()
                } catch is CancellationError {
                    return
                } catch {
                    if Task.isCancelled { return }
                    failedIDs.append(station.id)
                }
            }

            guard !Task.isCancelled else { return }
            self.downloadTask = nil
            self.downloadProgress = AudioDownloadProgress(
                completedCount: completed,
                totalCount: total,
                currentStationName: nil,
                currentStationFraction: 1.0,
                downloadedBytes: completedBytes,
                totalExpectedBytes: max(completedBytes, totalExpectedBytes),
                failedStationIDs: failedIDs,
                isRunning: false,
                errorMessage: nil
            )
        }
    }

    public func cancelOfflineAudioDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        downloadProgress = nil
    }

    private nonisolated static func downloadStationFile(
        station: Station,
        from baseURL: URL,
        to destinationDirectory: URL,
        session: URLSession,
        onProgress: @Sendable (Double, Int64, Int64) -> Void
    ) async throws -> Int64 {
        let candidates = LoadedRadioLibrary.candidateLocalFilenames(for: station)
        let destination = destinationDirectory.appendingPathComponent(station.audioFile)
        let tempURL = destinationDirectory.appendingPathComponent("\(station.audioFile).tmp.\(UUID().uuidString)")
        let fm = FileManager.default
        defer {
            if fm.fileExists(atPath: tempURL.path) {
                try? fm.removeItem(at: tempURL)
            }
        }

        var lastError: Error = URLError(.fileDoesNotExist)
        for (index, filename) in candidates.enumerated() {
            try Task.checkCancellation()
            let remoteURL = baseURL.appendingPathComponent(filename)
            let request = URLRequest(url: remoteURL)
            let (bytes, response) = try await session.bytes(for: request)
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 404 && index < candidates.count - 1 {
                    continue
                }
                guard (200..<300).contains(http.statusCode) else {
                    lastError = URLError(.badServerResponse)
                    if index < candidates.count - 1 {
                        continue
                    }
                    throw lastError
                }
            }

            if fm.fileExists(atPath: tempURL.path) {
                try? fm.removeItem(at: tempURL)
            }
            fm.createFile(atPath: tempURL.path, contents: nil)
            let handle = try FileHandle(forWritingTo: tempURL)
            let expectedLength = response.expectedContentLength
            var received: Int64 = 0
            do {
                var lastReportedStep = -1
                var buffer = Data()
                let chunkSize = 65_536
                buffer.reserveCapacity(chunkSize)

                for try await byte in bytes {
                    try Task.checkCancellation()
                    buffer.append(byte)
                    if buffer.count >= chunkSize {
                        try handle.write(contentsOf: buffer)
                        received += Int64(buffer.count)
                        buffer.removeAll(keepingCapacity: true)
                        if expectedLength > 0 {
                            let fraction = min(1.0, Double(received) / Double(expectedLength))
                            let step = Int((fraction * 50.0).rounded(.down))
                            if step > lastReportedStep {
                                lastReportedStep = step
                                onProgress(fraction, received, expectedLength)
                            }
                        } else {
                            let step = Int(received / 524_288)
                            if step > lastReportedStep {
                                lastReportedStep = step
                                onProgress(0, received, expectedLength)
                            }
                        }
                    }
                }
                if !buffer.isEmpty {
                    try handle.write(contentsOf: buffer)
                    received += Int64(buffer.count)
                }
                try handle.close()
            } catch {
                try? handle.close()
                throw error
            }

            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }
            try fm.moveItem(at: tempURL, to: destination)
            onProgress(1.0, received, expectedLength)
            return received
        }

        throw lastError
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

        #if os(iOS)
        shouldResumeAfterInterruption = false
        guard audioSession.activate() else {
            player.pause()
            player.volume = 0
            isPlaying = false
            noiseSynthesizer.stopImmediately()
            updateNowPlaying(force: true)
            return
        }
        #endif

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
        #if os(iOS)
        shouldResumeAfterInterruption = false
        guard audioSession.activate() else { return }
        #endif
        if let station = activeStation {
            tune(to: station, fireBurst: true)
        } else if let fallback = visibleStations.first ?? stations.first {
            tune(to: fallback, fireBurst: true)
        }
    }

    public func pause() {
        #if os(iOS)
        shouldResumeAfterInterruption = false
        #endif
        pause(immediate: false, deactivateSession: true)
    }

    private func pause(immediate: Bool, deactivateSession: Bool = true) {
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
            #if os(iOS)
            if deactivateSession {
                audioSession.deactivate()
            }
            #endif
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
            #if os(iOS)
            if deactivateSession {
                self.audioSession.deactivate()
            }
            #endif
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
        #if os(iOS)
        // A dead remote stream must not keep holding the shared audio session.
        audioSession.deactivate()
        #endif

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

    /// Remaps an iOS app-container `Documents` path whose container UUID rotated on reinstall
    /// onto `currentDocumentsPath`, preserving any relative subfolder suffix.
    public static func remapRotatedSandboxDocumentsPath(
        _ savedPath: String,
        currentDocumentsPath: String
    ) -> String {
        guard savedPath.contains("/Containers/Data/Application/"),
              let documentsRange = savedPath.range(of: "/Documents") else {
            return savedPath
        }

        let afterDocs = String(savedPath[documentsRange.upperBound...])
        // Only treat exact "/Documents" or "/Documents/..." as the container Documents root.
        guard afterDocs.isEmpty || afterDocs.hasPrefix("/") else {
            return savedPath
        }

        let rel = afterDocs.drop { $0 == "/" }
        if rel.isEmpty {
            return currentDocumentsPath
        }
        return URL(fileURLWithPath: currentDocumentsPath, isDirectory: true)
            .appendingPathComponent(String(rel), isDirectory: true)
            .path
    }

    #if os(iOS)
    private func configureAudioSessionCallbacks() {
        audioSession.configure()

        audioSession.onInterruptionBegan = { [weak self] in
            guard let self else { return }
            // Only schedule a resume when the radio was actually on air.
            self.shouldResumeAfterInterruption = self.isPlaying
            // Keep the session inactive via system interruption rather than explicitly calling
            // `deactivate()` during the interruption.
            self.pause(immediate: true, deactivateSession: false)
        }

        audioSession.onInterruptionEnded = { [weak self] shouldResume in
            guard let self else { return }
            let wantsResume = self.shouldResumeAfterInterruption
            self.shouldResumeAfterInterruption = false
            if shouldResume && wantsResume {
                self.play()
            }
        }

        audioSession.onOutputDeviceUnavailable = { [weak self] in
            guard let self, self.isPlaying else { return }
            self.shouldResumeAfterInterruption = false
            self.pause(immediate: true, deactivateSession: true)
        }
    }

    private func persistLibraryBookmark(for url: URL) {
        // `.withSecurityScope` does not exist on iOS: pass an empty option set.
        guard let bookmark = try? url.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) else { return }
        defaults.set(bookmark, forKey: RadioDefaults.Keys.libraryBookmark)
    }

    private static func resolveInitialLibraryDirectory(
        defaults: UserDefaults,
        fallbackPath: String
    ) -> URL {
        let currentDocumentsPath = RadioDefaults.defaultLibraryPath
        let fallbackURL = URL(fileURLWithPath: currentDocumentsPath, isDirectory: true)

        if let bookmark = defaults.data(forKey: RadioDefaults.Keys.libraryBookmark) {
            var isStale = false
            // `.withSecurityScope` does not exist on iOS: pass an empty option set.
            if let resolved = try? URL(
                resolvingBookmarkData: bookmark,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ), FileManager.default.fileExists(atPath: resolved.path) {
                if isStale,
                   let refreshed = try? resolved.bookmarkData(
                       options: [],
                       includingResourceValuesForKeys: nil,
                       relativeTo: nil
                   ) {
                    defaults.set(refreshed, forKey: RadioDefaults.Keys.libraryBookmark)
                }
                return resolved
            }
        }

        let remappedPath = remapRotatedSandboxDocumentsPath(
            fallbackPath,
            currentDocumentsPath: currentDocumentsPath
        )
        if FileManager.default.fileExists(atPath: remappedPath) {
            return URL(fileURLWithPath: remappedPath, isDirectory: true)
        }
        return fallbackURL
    }
    #endif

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

#if os(iOS)
/// Holds the currently security-scoped library folder outside the `@Observable` surface so
/// `RadioPlayerController.deinit` can release it without touching actor-isolated state.
final class LibrarySecurityScope: @unchecked Sendable {
    private let lock = NSLock()
    private var activeURL: URL?

    func isHolding(_ url: URL) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return activeURL?.standardizedFileURL == url.standardizedFileURL
    }

    /// Starts access to `url`, releasing any previously held scope first.
    @discardableResult
    func begin(_ url: URL) -> Bool {
        if isHolding(url) {
            return true
        }
        let started = url.startAccessingSecurityScopedResource()
        adopt(url, acquiredInCaller: started)
        return started
    }

    /// Adopts an already-validated security scope without double-starting it, releasing any prior URL.
    func adopt(_ url: URL, acquiredInCaller: Bool) {
        lock.lock()
        let previous = activeURL
        if previous?.standardizedFileURL == url.standardizedFileURL {
            lock.unlock()
            if acquiredInCaller {
                url.stopAccessingSecurityScopedResource()
            }
            return
        }
        activeURL = acquiredInCaller ? url : nil
        lock.unlock()

        previous?.stopAccessingSecurityScopedResource()
    }

    func stop() {
        lock.lock()
        let url = activeURL
        activeURL = nil
        lock.unlock()
        url?.stopAccessingSecurityScopedResource()
    }
}
#endif
