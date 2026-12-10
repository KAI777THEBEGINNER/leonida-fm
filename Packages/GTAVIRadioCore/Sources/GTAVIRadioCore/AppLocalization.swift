import Foundation

public enum RadioLinks {
    public static let audioSetupGuideURL = URL(
        string: "https://github.com/KAI777THEBEGINNER/leonida-fm#audio-sources"
    )!
}

public struct RadioStrings: Equatable, Sendable {
    public let language: ResolvedLanguage

    public init(language: ResolvedLanguage) {
        self.language = language
    }

    public var isEnglish: Bool {
        language == .en
    }

    // MARK: - Language Picker

    public func languageOptionTitle(_ option: AppLanguage) -> String {
        switch option {
        case .system:
            return isEnglish ? "System" : "跟随系统"
        case .en:
            return "English"
        case .zhHans:
            return "简体中文"
        }
    }

    // MARK: - Tabs, Categories & Grain

    public func tabTitle(_ tab: StationTab) -> String {
        tab.displayName(in: language)
    }

    public func sectionTitle(for tab: StationTab) -> String {
        switch (language, tab) {
        case (.en, .all):
            return "All Stations"
        case (.en, .starred):
            return "Liked"
        case (.zhHans, .all):
            return "全部电台"
        case (.zhHans, .starred):
            return "收藏电台"
        }
    }

    public func categoryTitle(_ category: StationCategory) -> String {
        switch (language, category) {
        case (.en, .music):
            return "Music Radio"
        case (.en, .talk):
            return "Talk Radio"
        case (.zhHans, .music):
            return "音乐电台"
        case (.zhHans, .talk):
            return "谈话电台"
        }
    }

    public func grainLevelTitle(_ level: AnalogGrainLevel) -> String {
        level.displayName(in: language)
    }

    public func heroFontStyleTitle(_ style: HeroFontStyle) -> String {
        style.displayName(in: language)
    }

    public func sortOrderTitle(_ order: StationSortOrder) -> String {
        order.displayName(in: language)
    }

    // MARK: - Station Names

    private static let zhHansStationNames: [String: String] = [
        "flash-fm": "闪电 FM",
        "cocoteo-fm": "Cocoteo 电台",
        "dirty-south-classics": "脏南经典",
        "back-country-radio": "乡野电台",
        "afrobank-fm": "非洲乐库 FM",
        "the-chamber-106-6": "密室 106.6",
        "vice-city-fm": "罪恶城 FM",
        "v-rock": "V 摇滚",
        "emotion-98-3": "情感 98.3",
        "vcrr": "VCRR 电台",
        "honey-fm": "蜜糖 FM",
        "stockyard-fm": "货场 FM",
        "worldwide-fm": "全球电台",
        "circoloco-records-radio": "CircoLoco 唱片电台",
        "kaleidoscope-fm": "万花筒 FM",
        "radio-la-ola": "浪潮电台",
        "radio-on-u": "On-U 电台",
        "gloriana-blues-radio": "格洛丽亚娜蓝调电台",
        "leonida-jazz-radio": "雷奥奈达爵士电台",
        "symphony-fm": "交响乐 FM",
        "the-vault-radio": "金库电台",
        "the-sniper-of-la-perle": "拉佩尔狙击手",
        "wktt": "WKTT 真相电台",
        "the-wipe": "抹除电台",
    ]

    public static func localizedStationName(
        id: String,
        fallbackName: String,
        in language: ResolvedLanguage
    ) -> String {
        switch language {
        case .en:
            return fallbackName
        case .zhHans:
            return zhHansStationNames[id] ?? fallbackName
        }
    }

    public func stationName(for station: Station) -> String {
        Self.localizedStationName(id: station.id, fallbackName: station.name, in: language)
    }

    // MARK: - Toolbar & Navigation

    public var toolbarPickerLabel: String {
        isEnglish ? "Stations" : "频道"
    }

    public var sortButtonTooltip: String {
        isEnglish ? "Sort Stations" : "电台排序"
    }

    // MARK: - Hero & Playback

    public var playCTA: String {
        isEnglish ? "Play" : "立即播放"
    }

    public var pauseCTA: String {
        isEnglish ? "Pause" : "暂停收听"
    }

    public var playShort: String {
        isEnglish ? "Play" : "播放"
    }

    public var pauseShort: String {
        isEnglish ? "Pause" : "暂停"
    }

    public var addToLiked: String {
        isEnglish ? "Add to Liked" : "加入收藏"
    }

    public var removeFromLiked: String {
        isEnglish ? "Remove from Liked" : "取消收藏"
    }

    public var tracklist: String {
        isEnglish ? "Tracklist" : "节目单"
    }

    public var viewTracklist: String {
        isEnglish ? "Tracklist" : "查看节目单"
    }

    public func trackCount(_ count: Int) -> String {
        if isEnglish {
            return count == 1 ? "1 track" : "\(count) tracks"
        }
        return "\(count) 项"
    }

    public var previousStation: String {
        isEnglish ? "Previous Station" : "上一台"
    }

    public var nextStation: String {
        isEnglish ? "Next Station" : "下一台"
    }

    public var previousStationTooltip: String {
        isEnglish ? "Previous Station (⌘[)" : "上一台 (⌘[)"
    }

    public var nextStationTooltip: String {
        isEnglish ? "Next Station (⌘])" : "下一台 (⌘])"
    }

    public var playSpaceTooltip: String {
        isEnglish ? "Play (Space)" : "播放 (Space)"
    }

    public var pauseSpaceTooltip: String {
        isEnglish ? "Pause (Space)" : "暂停 (Space)"
    }

    public var mute: String {
        isEnglish ? "Mute" : "静音"
    }

    public var unmute: String {
        isEnglish ? "Unmute" : "取消静音"
    }

    public var volumeTooltip: String {
        isEnglish ? "Volume" : "音量"
    }

    public var noTracklistTitle: String {
        isEnglish ? "No Tracklist" : "暂无节目单"
    }

    public var notPlayingTitle: String {
        isEnglish ? "Not Playing" : "未收听电台"
    }

    public var notPlayingSubtitle: String {
        isEnglish ? "Select a station to start listening" : "点击上方或网格中的电台开始收听"
    }

    // MARK: - Errors & Empty States

    public func missingAudioLabel(fileName: String) -> String {
        isEnglish ? "Missing audio file: \(fileName)" : "缺少音频文件：\(fileName)"
    }

    public func missingAudioNotice(stationName: String, fileName: String) -> String {
        isEnglish
            ? "Audio file not found for \"\(stationName)\": \(fileName). Choose a local library folder or set a Remote Audio URL in Settings (⌘,)."
            : "未找到「\(stationName)」音频文件：\(fileName)。请在设置（⌘,）中选取本地曲库目录，或配置远程音频地址。"
    }

    public func remoteStreamFailedNotice(stationName: String, detail: String?) -> String {
        let base = isEnglish
            ? "Couldn't stream \"\(stationName)\" from the Remote Audio URL."
            : "无法从远程音频地址串流「\(stationName)」。"
        guard let detail, !detail.isEmpty else { return base }
        return "\(base) \(detail)"
    }

    public var libraryNotLoadedTitle: String {
        isEnglish ? "Library Not Loaded" : "未加载电台目录"
    }

    public var chooseLibraryFolderCTA: String {
        isEnglish ? "Choose Radio Library Folder…" : "选择电台目录…"
    }

    public var emptyLikedTitle: String {
        isEnglish ? "No Liked Stations" : "暂无收藏电台"
    }

    public var emptyLikedDescription: String {
        #if os(iOS)
        return isEnglish
            ? "Tap the star on any station card or in the player sheet to add it to Liked."
            : "点击电台卡片右上角星标或播放器里的星标按钮即可收藏频道。"
        #else
        return isEnglish
            ? "Hover a station cover and click the star, or press ⌘D to add the current station."
            : "悬停电台封面点击右上角星标，或使用 ⌘D 收藏当前频道。"
        #endif
    }

    public var emptyGenericTitle: String {
        isEnglish ? "No Matching Stations" : "没有符合条件的电台"
    }

    public var emptyGenericDescription: String {
        isEnglish
            ? "Check your library folder in Settings."
            : "请在设置中检查电台目录。"
    }

    public var showAllStations: String {
        isEnglish ? "Show All Stations" : "查看全部电台"
    }

    // MARK: - Menu Bar & Settings

    public var radioMenuTitle: String {
        isEnglish ? "Radio" : "电台"
    }

    public var settingsGeneralSection: String {
        isEnglish ? "General" : "通用"
    }

    public var settingsLanguageLabel: String {
        isEnglish ? "Language" : "语言"
    }

    public var settingsTimeFormatLabel: String {
        isEnglish ? "Time Format" : "时间制式"
    }

    public func clockTimeFormatTitle(_ format: ClockTimeFormat) -> String {
        switch format {
        case .twentyFourHour:
            return isEnglish ? "24-Hour" : "24 小时制"
        case .twelveHour:
            return isEnglish ? "12-Hour" : "12 小时制"
        }
    }

    public var settingsAppearanceSection: String {
        isEnglish ? "Appearance" : "外观"
    }

    public var settingsHeroFontLabel: String {
        isEnglish ? "Title Style" : "标题风格"
    }

    public var settingsPricedownInstalled: String {
        isEnglish ? "Pricedown detected on this Mac" : "已检测到本机 Pricedown 字体"
    }

    public var settingsPricedownMissing: String {
        isEnglish
            ? "Not bundled due to Pricedown's desktop-only license. Install it in Font Book, then click Re-check."
            : "因桌面授权限制未随包内置，下载免费桌面版安装到字体册后点「重新检测」即可生效。"
    }

    public var settingsPricedownDownloadButton: String {
        isEnglish ? "Download Pricedown…" : "下载 Pricedown…"
    }

    public var settingsPricedownRecheckButton: String {
        isEnglish ? "Re-check" : "重新检测"
    }

    public var settingsAudioSection: String {
        isEnglish ? "Audio" : "音频"
    }

    public var settingsTuningStatic: String {
        isEnglish ? "Tuning Static" : "切台调频白噪"
    }

    public var settingsAnalogGrain: String {
        isEnglish ? "Analog Grain" : "模拟噪点"
    }

    public var settingsLibrarySection: String {
        isEnglish ? "Library" : "电台目录"
    }

    public var settingsLibraryFolderLabel: String {
        isEnglish ? "Folder" : "当前目录"
    }

    public var settingsChooseFolderButton: String {
        isEnglish ? "Choose Folder…" : "更换目录…"
    }

    // MARK: - iOS Library & Playback

    public var iosFilesHint: String {
        isEnglish
            ? "Drop your radio folder into Files → On My iPhone → Leonida FM, or pick any folder below."
            : "可将电台目录拖放至「文件 → 我的 iPhone → Leonida FM」，或在下方直接选取任意目录。"
    }

    public var audioOutputTitle: String {
        isEnglish ? "Audio Output" : "音频输出"
    }

    public var reloadLibrary: String {
        isEnglish ? "Reload Library" : "重新扫描目录"
    }

    public var done: String {
        isEnglish ? "Done" : "完成"
    }

    public func libraryStatusLoaded(count: Int) -> String {
        isEnglish ? "\(count) stations ready" : "已就绪 \(count) 个电台"
    }

    public var iosPricedownUnavailableNote: String {
        isEnglish
            ? "Pricedown is not bundled due to licensing. Import a Pricedown .ttf/.otf file below or place it in Files → On My iPhone → Leonida FM → Fonts."
            : "因授权限制 Pricedown 未随包内置；可在下方直接导入 .ttf / .otf 字体文件，或放入「文件 → 我的 iPhone → Leonida FM → Fonts」。"
    }

    public var iosImportFontButton: String {
        isEnglish ? "Import Font File…" : "导入字体文件…"
    }

    public var iosPricedownDetected: String {
        isEnglish ? "Pricedown active on this device" : "已启用 Pricedown 经典字体"
    }

    public var iosDownloadPricedownButton: String {
        isEnglish ? "Download Pricedown Font" : "下载 Pricedown 字体"
    }

    public var iosDownloadingFontStatus: String {
        isEnglish ? "Downloading font…" : "正在下载字体…"
    }

    public var iosImportAudioFilesButton: String {
        isEnglish ? "Import .m4a Files from Files…" : "从「文件」导入 .m4a 音频…"
    }

    public func iosDownloadOfflineButton(missingCount: Int) -> String {
        isEnglish
            ? "Download to Device (\(missingCount) Stations)"
            : "下载保存到本机（\(missingCount) 个电台）"
    }

    public var iosDownloadCancelButton: String {
        isEnglish ? "Cancel Download" : "取消下载"
    }

    public func iosDownloadProgressLabel(completed: Int, total: Int, stationName: String) -> String {
        let index = min(completed + 1, max(1, total))
        return isEnglish
            ? "Downloading \(index)/\(total): \(stationName)"
            : "正在下载 \(index)/\(total)：\(stationName)"
    }

    public func iosDownloadCompleteSummary(downloaded: Int, failed: Int) -> String {
        if failed == 0 {
            return isEnglish
                ? "Downloaded \(downloaded) stations"
                : "已下载 \(downloaded) 个电台到本地"
        }
        return isEnglish
            ? "Downloaded \(downloaded) stations (\(failed) failed)"
            : "已下载 \(downloaded) 个电台（\(failed) 个失败）"
    }

    public func iosImportedFilesNotice(count: Int) -> String {
        isEnglish ? "Imported \(count) audio file(s)" : "已导入 \(count) 个音频文件"
    }

    public var iosAudioSourcePhoneTip: String {
        isEnglish
            ? "No computer needed: paste any byte-range HTTP(S) mirror URL above to stream or download offline, or import .m4a files from the Files app."
            : "无需电脑：在上方填入支持 Range 的 HTTP(S) 音频源地址即可在线串流或一键拉取到本机离线播放；也可直接从系统「文件」导入已下载的 .m4a。"
    }

    // MARK: - Remote Audio Source & Onboarding

    public var noAudioConfiguredBanner: String {
        isEnglish ? "No station audio yet (metadata only)" : "暂未配置电台音频（当前仅含封面与歌单）"
    }

    public var openSettingsCTA: String {
        isEnglish ? "Set Up Audio…" : "配置音频源…"
    }

    public var setupGuideCTA: String {
        isEnglish ? "Setup Guide" : "配置指南"
    }

    public var openFolderButton: String {
        isEnglish ? "Open Folder" : "打开目录"
    }

    public func fileChecklistButton(ready: Int, total: Int) -> String {
        isEnglish ? "File List (\(ready)/\(total))" : "文件清单（\(ready)/\(total)）"
    }

    public var copyFilenamesButton: String {
        isEnglish ? "Copy 24 Filenames" : "复制 24 个文件名"
    }

    public var copiedConfirmation: String {
        isEnglish ? "Copied" : "已复制"
    }

    public var audioNotBundledNote: String {
        isEnglish
            ? "Audio .m4a files are not bundled due to copyright. Place the 24 .m4a files (e.g. Flash FM.m4a or flash-fm.m4a) in the local folder, or enter a byte-range HTTP(S) URL."
            : "因版权限制未内置 .m4a 音频。请将 24 个 .m4a（支持 Flash FM.m4a 或 flash-fm.m4a 命名）放入本地目录，或在上方填写支持 Range 断点续传的远程 HTTP(S) 地址。"
    }

    public var libraryStatusMetadataOnly: String {
        isEnglish ? "Bundled metadata only (0 local audio files)" : "仅内置元数据（暂无本地 .m4a 音频）"
    }

    public func libraryStatusRemoteStreaming(count: Int) -> String {
        isEnglish ? "Streaming \(count) stations via Remote URL" : "正在通过远程地址串流（\(count) 个电台）"
    }

    public func libraryStatusLocalPartial(ready: Int, total: Int) -> String {
        isEnglish ? "\(ready)/\(total) local audio files ready" : "已就绪 \(ready)/\(total) 个本地音频"
    }

    public var settingsAudioSourceLabel: String {
        isEnglish ? "Audio Source" : "音频来源"
    }

    public var settingsRemoteAudioLabel: String {
        isEnglish ? "Remote Audio URL" : "远程音频地址"
    }

    public var settingsRemoteAudioPlaceholder: String {
        "https://cdn.example.com/radio"
    }

    public var settingsRemoteAudioHint: String {
        isEnglish
            ? "Optional HTTP(S) folder serving the 24 .m4a files with byte-range support (e.g. LAN `npx serve` / Caddy, or Cloudflare R2). Local files always win."
            : "可选：填入支持 Range 断点续传的 HTTP(S) 目录地址（如局域网 npx serve / Caddy 或 Cloudflare R2 公开桶）。本地 .m4a 始终优先。"
    }

    public var settingsRemoteAudioInvalidHint: String {
        isEnglish ? "Only http:// and https:// URLs are supported." : "仅支持以 http:// 或 https:// 开头的地址。"
    }

    public var settingsApplyButton: String {
        isEnglish ? "Apply" : "应用"
    }

    public var settingsClearButton: String {
        isEnglish ? "Clear" : "清除"
    }

    public func settingsSourceStatusLocal(ready: Int, total: Int) -> String {
        isEnglish
            ? "Local files · \(ready)/\(total) ready"
            : "本地文件 · 就绪 \(ready)/\(total)"
    }

    public var settingsSourceStatusRemote: String {
        isEnglish ? "Streaming from Remote Audio URL" : "从远程音频地址串流"
    }

    public var settingsSourceStatusMetadataOnly: String {
        isEnglish ? "Metadata only · no audio yet" : "仅元数据 · 暂无音频"
    }

    public func settingsSourceStatusLocalAndRemote(localReady: Int, total: Int) -> String {
        isEnglish
            ? "Local \(localReady)/\(total) · Remote mirror"
            : "本地 \(localReady)/\(total) · 远程镜像"
    }

    public var settingsCustomRemoteDisclosureTitle: String {
        isEnglish ? "Custom Remote Download URL" : "自定义远程拉取地址"
    }

    public var iosDefaultRemoteDisclaimer: String {
        isEnglish
            ? "Uses a community-hosted mirror (unofficial). Tap to download."
            : "默认使用社区托管镜像（非官方源），点击即可下载。"
    }

    public var iosRemoteDownloadRowTitle: String {
        isEnglish ? "Download to Device" : "下载保存到本机"
    }

    public var iosDownloadedStatus: String {
        isEnglish ? "Downloaded" : "已下载"
    }

    public var iosSelectStationsSheetTitle: String {
        isEnglish ? "Select Stations" : "选择要下载的电台"
    }

    public var iosSelectAllButton: String {
        isEnglish ? "Select All" : "全选"
    }

    public var iosDeselectAllButton: String {
        isEnglish ? "Clear" : "全不选"
    }

    public var iosCancelButton: String {
        isEnglish ? "Cancel" : "取消"
    }

    public func iosStartDownloadButton(count: Int, sizeText: String) -> String {
        isEnglish
            ? "Download \(count) Stations (\(sizeText))"
            : "开始下载（\(count) 个 · \(sizeText)）"
    }

    public func iosDownloadProgressBytesLabel(downloadedText: String, totalText: String, percent: Int) -> String {
        "\(downloadedText) / \(totalText) · \(percent)%"
    }

    public func iosSelectedSummary(count: Int, sizeText: String) -> String {
        isEnglish
            ? "\(count) selected · \(sizeText)"
            : "已选 \(count) 个 · \(sizeText)"
    }

    public var iosEmptyLibraryTitle: String {
        isEnglish ? "No Downloaded Stations" : "暂无本地电台"
    }

    public var iosNoLocalAudioBanner: String {
        isEnglish
            ? "Open Settings (top-right gear) to download stations."
            : "请点击右上角齿轮设置前往下载"
    }

    public var iosOpenDownloadSettingsCTA: String {
        isEnglish ? "Download Stations" : "下载电台"
    }

    public var iosEmptyAudioHintPrefix: String {
        isEnglish ? "Tap " : "请点击右上角 "
    }

    public var iosEmptyAudioHintSuffix: String {
        isEnglish ? " in the top-right to download stations." : " 前往下载"
    }

    // MARK: - NSOpenPanel

    public var folderPickerPrompt: String {
        isEnglish ? "Choose" : "选择"
    }

    public var folderPickerMessage: String {
        isEnglish
            ? "Choose the folder containing metadata/manifest.json and .m4a station audio files."
            : "请选择包含 metadata/manifest.json 与 .m4a 音频文件的电台目录"
    }
}
