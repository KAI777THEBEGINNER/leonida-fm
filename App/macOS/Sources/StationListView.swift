import GTAVIRadioCore
import SwiftUI

struct StationListView: View {
    @Bindable var controller: RadioPlayerController
    let layout: LayoutMetrics
    let onChooseFolder: () -> Void
    var onFirstRowMetricsChange: (_ gridLeadIn: CGFloat, _ tileHeight: CGFloat) -> Void = { _, _ in }

    @State private var headerHeight: CGFloat = 28
    @State private var firstTileSize: CGFloat = 164

    private var minTileWidth: CGFloat {
        if layout.isVeryCompactWidth { return 126 }
        if layout.isCompactWidth { return 140 }
        return 156
    }

    private var gridSpacing: CGFloat {
        layout.isCompactWidth ? 14 : 18
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: minTileWidth, maximum: 204), spacing: gridSpacing)]
    }

    var body: some View {
        let s = controller.strings

        VStack(alignment: .leading, spacing: 16) {
            if let errorMessage = controller.libraryError {
                stateCard {
                    ContentUnavailableView {
                        Label(s.libraryNotLoadedTitle, systemImage: "folder.badge.questionmark")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button(s.chooseLibraryFolderCTA, action: onChooseFolder)
                            .buttonStyle(.glassProminent)
                            .tint(.pink)
                    }
                }
            } else if controller.visibleStations.isEmpty {
                stateCard {
                    ContentUnavailableView {
                        Label(
                            controller.selectedTab == .starred ? s.emptyLikedTitle : s.emptyGenericTitle,
                            systemImage: controller.selectedTab == .starred ? "star" : "radio"
                        )
                    } description: {
                        Text(
                            controller.selectedTab == .starred
                                ? s.emptyLikedDescription
                                : s.emptyGenericDescription
                        )
                    } actions: {
                        if controller.selectedTab != .all {
                            Button(s.showAllStations) {
                                controller.selectedTab = .all
                            }
                            .buttonStyle(.glass)
                        }
                    }
                }
            } else {
                Text(s.sectionTitle(for: controller.selectedTab))
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                        if abs(headerHeight - newHeight) > 0.5 {
                            headerHeight = newHeight
                            onFirstRowMetricsChange(4 + newHeight + 16, firstTileSize)
                        }
                    }

                LazyVGrid(columns: gridColumns, spacing: layout.isCompactWidth ? 18 : 22) {
                    ForEach(Array(controller.visibleStations.enumerated()), id: \.element.id) { index, station in
                        StationTileView(
                            station: station,
                            logoURL: controller.logoURL(for: station),
                            liveTrack: controller.liveTrack(for: station),
                            isActive: controller.activeStation?.id == station.id,
                            isPlaying: controller.activeStation?.id == station.id && controller.isPlaying,
                            isStarred: controller.isStarred(station),
                            isMissingAudio: controller.missingAudioIDs.contains(station.id),
                            isCompact: layout.isCompactWidth,
                            strings: s,
                            onPlayOrPause: {
                                if controller.activeStation?.id == station.id {
                                    controller.togglePlayPause()
                                } else {
                                    controller.tune(to: station)
                                }
                            },
                            onToggleStar: {
                                controller.toggleStar(for: station)
                            },
                            onArtworkSizeChange: index == 0 ? { newSize in
                                if abs(firstTileSize - newSize) > 0.5 {
                                    firstTileSize = newSize
                                    onFirstRowMetricsChange(4 + headerHeight + 16, newSize)
                                }
                            } : nil
                        )
                    }
                }
            }
        }
        .padding(.horizontal, layout.horizontalPadding)
        .padding(.top, 4)
    }

    @ViewBuilder
    private func stateCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, minHeight: 260)
            .padding(24)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct StationTileView: View {
    let station: Station
    let logoURL: URL?
    let liveTrack: TrackEntry?
    let isActive: Bool
    let isPlaying: Bool
    let isStarred: Bool
    let isMissingAudio: Bool
    let isCompact: Bool
    let strings: RadioStrings
    let onPlayOrPause: () -> Void
    let onToggleStar: () -> Void
    var onArtworkSizeChange: ((CGFloat) -> Void)? = nil

    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Button(action: onPlayOrPause) {
                    StationLogoView(url: logoURL, cornerRadius: 14)
                        .opacity(isMissingAudio ? 0.55 : 1.0)
                }
                .buttonStyle(.plain)

                VStack {
                    HStack {
                        if isMissingAudio {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.yellow)
                                .padding(6)
                                .glassEffect(.regular, in: .circle)
                                .help(strings.missingAudioLabel(fileName: station.audioFile))
                        }

                        Spacer()

                        if isHovered || isStarred {
                            Button(action: onToggleStar) {
                                Image(systemName: isStarred ? "star.fill" : "star")
                                    .foregroundStyle(isStarred ? Color.yellow : Color.white)
                            }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .controlSize(.small)
                            .help(isStarred ? strings.removeFromLiked : strings.addToLiked)
                            .transition(.opacity)
                        }
                    }

                    Spacer()

                    HStack {
                        if isHovered || isActive {
                            Group {
                                if isActive {
                                    Button(action: onPlayOrPause) {
                                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                    }
                                    .buttonStyle(.glassProminent)
                                    .tint(.pink)
                                } else {
                                    Button(action: onPlayOrPause) {
                                        Image(systemName: "play.fill")
                                    }
                                    .buttonStyle(.glass)
                                }
                            }
                            .buttonBorderShape(.circle)
                            .controlSize(.regular)
                            .transition(.opacity)
                        }

                        Spacer()
                    }
                }
                .padding(isCompact ? 8 : 10)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isActive ? Color.pink.opacity(0.92) : Color.clear, lineWidth: 2)
                    .allowsHitTesting(false)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                onArtworkSizeChange?(newHeight)
            }
            .shadow(color: .black.opacity(isHovered || isActive ? 0.42 : 0.25), radius: isHovered ? 14 : 8, y: 6)
            .scaleEffect(isHovered ? 1.015 : 1.0)

            VStack(alignment: .leading, spacing: 2) {
                Text(strings.stationName(for: station))
                    .font(.callout.weight(isActive ? .semibold : .medium))
                    .foregroundStyle(isActive ? Color.pink : .white)
                    .lineLimit(1)

                if let liveTrack {
                    TrackLineText(
                        track: liveTrack,
                        titleFont: .caption.weight(.medium),
                        titleColor: .white.opacity(0.76),
                        artistFont: .caption.weight(.light),
                        artistColor: .white.opacity(0.54)
                    )
                } else {
                    Text(fallbackSubtitleText)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                }
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
    }

    private var fallbackSubtitleText: String {
        if let hosts = station.hosts, !hosts.isEmpty {
            return hosts
        }
        return strings.categoryTitle(station.category)
    }
}
