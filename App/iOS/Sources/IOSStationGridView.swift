import GTAVIRadioCore
import SwiftUI

struct IOSStationGridView: View {
    @Bindable var controller: RadioPlayerController
    let contentWidth: CGFloat
    let horizontalPadding: CGFloat
    var onChooseFolder: () -> Void
    var onOpenTracklist: () -> Void
    var onOpenSettings: () -> Void = {}
    var onMetricsChange: (_ leadIn: CGFloat, _ tileHeight: CGFloat) -> Void = { _, _ in }

    @State private var noticeHeight: CGFloat = 0
    @State private var firstTileHeight: CGFloat = 180

    private var allAudioMissing: Bool {
        !controller.stations.isEmpty
            && controller.missingLocalAudioCount == controller.stations.count
            && controller.resolvedRemoteAudioBaseURL == nil
    }

    private var hasNoticeBanner: Bool {
        !controller.stations.isEmpty && controller.playbackNotice != nil
    }

    private var currentLeadIn: CGFloat {
        hasNoticeBanner ? (noticeHeight + 14) : 0
    }

    private var columnCount: Int {
        if contentWidth < 560 { return 2 }
        if contentWidth < 840 { return 3 }
        return 4
    }

    private var gridSpacing: CGFloat { 14 }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: columnCount)
    }

    var body: some View {
        let s = controller.strings

        VStack(alignment: .leading, spacing: 14) {
            if hasNoticeBanner {
                VStack(alignment: .leading, spacing: 8) {
                    if let notice = controller.playbackNotice {
                        Label(notice, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.yellow)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 10) {
                        Button(s.openSettingsCTA) {
                            IOSHaptics.lightImpact()
                            onOpenSettings()
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .tint(.pink)
                        .controlSize(.small)

                        Link(s.setupGuideCTA, destination: RadioLinks.audioSetupGuideURL)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                    noticeHeight = newHeight
                    onMetricsChange(newHeight + 14, firstTileHeight)
                }
            }

            if controller.libraryError != nil || controller.stations.isEmpty {
                setupCard(strings: s)
            } else if allAudioMissing {
                emptyAudioView(strings: s)
            } else if controller.visibleStations.isEmpty {
                emptyFilterCard(strings: s)
            } else {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(Array(controller.visibleStations.enumerated()), id: \.element.id) { index, station in
                        IOSStationTileView(
                            station: station,
                            logoURL: controller.logoURL(for: station),
                            monogram: IOSStationMonogram.text(for: station, language: controller.resolvedLanguage),
                            liveTrack: controller.liveTrack(for: station),
                            isActive: controller.activeStation?.id == station.id,
                            isPlaying: controller.activeStation?.id == station.id && controller.isPlaying,
                            isStarred: controller.isStarred(station),
                            isMissingAudio: controller.missingAudioIDs.contains(station.id),
                            strings: s,
                            onPlayOrPause: {
                                IOSHaptics.lightImpact()
                                if controller.activeStation?.id == station.id {
                                    controller.togglePlayPause()
                                } else {
                                    controller.tune(to: station)
                                }
                            },
                            onToggleStar: {
                                IOSHaptics.lightImpact()
                                controller.toggleStar(for: station)
                            },
                            onOpenTracklist: {
                                if controller.activeStation?.id != station.id {
                                    controller.tune(to: station)
                                }
                                onOpenTracklist()
                            },
                            onHeightChange: index == 0 ? { newHeight in
                                firstTileHeight = newHeight
                                onMetricsChange(currentLeadIn, newHeight)
                            } : nil
                        )
                    }
                }
            }
        }
        .padding(.horizontal, horizontalPadding)
        .onAppear {
            onMetricsChange(currentLeadIn, firstTileHeight)
        }
        .onChange(of: hasNoticeBanner) { _, shown in
            if !shown {
                noticeHeight = 0
                onMetricsChange(0, firstTileHeight)
            }
        }
    }

    @ViewBuilder
    private func setupCard(strings s: RadioStrings) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "folder.badge.questionmark")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                Text(s.libraryNotLoadedTitle)
                    .font(.headline)
                    .foregroundStyle(.white)
            }

            if let message = controller.libraryError {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(s.iosFilesHint)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.66))
                .fixedSize(horizontal: false, vertical: true)

            GlassEffectContainer(spacing: 10) {
                VStack(spacing: 10) {
                    Button {
                        IOSHaptics.lightImpact()
                        onChooseFolder()
                    } label: {
                        Label(s.chooseLibraryFolderCTA, systemImage: "folder")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .tint(.pink)

                    Button {
                        IOSHaptics.lightImpact()
                        controller.reloadLibrary()
                    } label: {
                        Label(s.reloadLibrary, systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private func emptyAudioView(strings s: RadioStrings) -> some View {
        ContentUnavailableView {
            Label(s.iosEmptyLibraryTitle, systemImage: "radio")
        } description: {
            Text("\(s.iosEmptyAudioHintPrefix)\(Image(systemName: "gearshape"))\(s.iosEmptyAudioHintSuffix)")
        } actions: {
            Button {
                IOSHaptics.lightImpact()
                onOpenSettings()
            } label: {
                Label(s.iosOpenDownloadSettingsCTA, systemImage: "gearshape.fill")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .padding(.horizontal, 24)
                    .frame(minWidth: 164)
                    .frame(height: 54)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(.pink).interactive(), in: .capsule)
            .clipShape(Capsule())
        }
        .padding(.top, 96)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func emptyFilterCard(strings s: RadioStrings) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(s.emptyLikedTitle)
                .font(.headline)
                .foregroundStyle(.white)

            Text(s.emptyLikedDescription)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

            Button(s.showAllStations) {
                IOSHaptics.lightImpact()
                controller.selectedTab = .all
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct IOSStationTileView: View {
    let station: Station
    let logoURL: URL?
    let monogram: String
    let liveTrack: TrackEntry?
    let isActive: Bool
    let isPlaying: Bool
    let isStarred: Bool
    let isMissingAudio: Bool
    let strings: RadioStrings
    let onPlayOrPause: () -> Void
    let onToggleStar: () -> Void
    let onOpenTracklist: () -> Void
    var onHeightChange: ((CGFloat) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onPlayOrPause) {
                IOSStationLogoView(url: logoURL, cornerRadius: 14, monogram: monogram)
                    .opacity(isMissingAudio ? 0.55 : 1.0)
                    .overlay(alignment: .bottomLeading) {
                        logoOverlay
                            .padding(8)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(isActive ? Color.pink.opacity(0.92) : Color.clear, lineWidth: 2)
                            .allowsHitTesting(false)
                    }
                    .shadow(color: .black.opacity(isActive ? 0.36 : 0.22), radius: 8, y: 4)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                        onHeightChange?(newHeight)
                    }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 6) {
                    Button(action: onPlayOrPause) {
                        HStack(spacing: 5) {
                            Text(strings.stationName(for: station))
                                .font(.subheadline.weight(isActive ? .semibold : .medium))
                                .foregroundStyle(isActive ? Color.pink : .white)
                                .lineLimit(1)

                            if isActive && isPlaying {
                                Image(systemName: "waveform")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.pink)
                                    .symbolEffect(.variableColor.iterative, isActive: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    starButton
                }

                Button(action: onPlayOrPause) {
                    Group {
                        if let liveTrack {
                            TrackLineText(
                                track: liveTrack,
                                titleFont: .caption.weight(.medium),
                                titleColor: .white.opacity(0.78),
                                artistFont: .caption.weight(.light),
                                artistColor: .white.opacity(0.55)
                            )
                        } else {
                            Text(fallbackSubtitle)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.6))
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .contextMenu {
            Button {
                onToggleStar()
            } label: {
                Label(isStarred ? strings.removeFromLiked : strings.addToLiked, systemImage: isStarred ? "star.slash" : "star")
            }

            Button {
                onOpenTracklist()
            } label: {
                Label(strings.viewTracklist, systemImage: "list.bullet")
            }
            .disabled(station.tracks.isEmpty)
        }
    }

    @ViewBuilder
    private var logoOverlay: some View {
        if isMissingAudio {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.yellow)
                .padding(5)
                .background(Color.black.opacity(0.68), in: Circle())
        }
    }

    private var starButton: some View {
        Button(action: onToggleStar) {
            Image(systemName: isStarred ? "star.fill" : "star")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isStarred ? Color.yellow : Color.white.opacity(0.45))
                .frame(width: 28, height: 24, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isStarred ? strings.removeFromLiked : strings.addToLiked)
    }

    private var fallbackSubtitle: String {
        if let hosts = station.hosts, !hosts.isEmpty {
            return hosts
        }
        return strings.categoryTitle(station.category)
    }
}
