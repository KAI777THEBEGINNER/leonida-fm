import GTAVIRadioCore
import SwiftUI

struct StationHeroView: View {
    @Bindable var controller: RadioPlayerController
    let layout: LayoutMetrics
    var onMetricsChange: (_ totalHeight: CGFloat, _ contentLeadIn: CGFloat) -> Void = { _, _ in }

    @State private var totalHeight: CGFloat = 284
    @State private var innerContentHeight: CGFloat = 148
    @State private var showTracklistPopover = false

    private var heroStation: Station? {
        controller.activeStation ?? controller.visibleStations.first ?? controller.stations.first
    }

    private var titleFontSize: CGFloat {
        if layout.isVeryCompactWidth { return 46 }
        if layout.isCompactWidth { return 54 }
        if layout.isWideWidth { return 78 }
        return 66
    }

    private var subtitleFontSize: CGFloat {
        if layout.isCompactWidth { return 17 }
        if layout.isWideWidth { return 22 }
        return 20
    }

    private var hostsFontSize: CGFloat {
        if layout.isCompactWidth { return 13 }
        if layout.isWideWidth { return 16 }
        return 15
    }

    private var heroMinHeight: CGFloat {
        if layout.isShortHeight { return 184 }
        if layout.isCompactWidth { return 216 }
        return 256
    }

    private var bottomPadding: CGFloat {
        layout.isCompactWidth ? 12 : 16
    }

    var body: some View {
        let s = controller.strings

        if let station = heroStation {
            let isTuned = controller.activeStation?.id == station.id
            let isActivePlaying = isTuned && controller.isPlaying
            let liveTrack = controller.liveTrack(for: station)
            let isMissing = controller.missingAudioIDs.contains(station.id)
            let alignment: HorizontalAlignment = layout.isCompactWidth ? .center : .leading

            VStack(alignment: alignment, spacing: 14) {
                VStack(alignment: alignment, spacing: layout.isCompactWidth ? 10 : 8) {
                    heroTitleBlock(
                        station: station,
                        liveTrack: liveTrack,
                        alignment: alignment
                    )

                    heroActionButtons(
                        station: station,
                        isTuned: isTuned,
                        isActivePlaying: isActivePlaying,
                        strings: s
                    )
                    .padding(.top, layout.isCompactWidth ? 2 : 4)
                }
                .frame(maxWidth: .infinity, alignment: layout.isCompactWidth ? .center : .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                    innerContentHeight = newHeight
                    onMetricsChange(totalHeight, max(0, totalHeight - bottomPadding - newHeight))
                }

                heroNoticeView(station: station, isMissing: isMissing, strings: s)
            }
            .frame(maxWidth: .infinity, minHeight: heroMinHeight, alignment: layout.isCompactWidth ? .bottom : .bottomLeading)
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.top, layout.isShortHeight ? 12 : 20)
            .padding(.bottom, bottomPadding)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                totalHeight = newHeight
                onMetricsChange(newHeight, max(0, newHeight - bottomPadding - innerContentHeight))
            }
            .animation(.easeInOut(duration: 0.25), value: controller.activeStation?.id)
            .animation(.easeInOut(duration: 0.2), value: controller.heroFontStyle)
        } else {
            Color.clear
                .frame(height: 0)
                .onAppear {
                    onMetricsChange(0, 0)
                }
        }
    }

    @ViewBuilder
    private func heroTitleBlock(
        station: Station,
        liveTrack: TrackEntry?,
        alignment: HorizontalAlignment
    ) -> some View {
        let spec = HeroFontCatalog.shared.spec(for: controller.heroFontStyle)
        let resolvedTitleWidth = max(
            200,
            min(layout.width, layout.maxContentWidth) - layout.horizontalPadding * 2
        )

        VStack(alignment: alignment, spacing: 6) {
            HeroTitleView(
                text: station.name,
                spec: spec,
                baseFontSize: titleFontSize,
                maxWidth: resolvedTitleWidth,
                alignment: alignment
            )

            if let hosts = station.hosts, !hosts.isEmpty {
                Text(hosts)
                    .font(.system(size: hostsFontSize, weight: .medium))
                    .foregroundStyle(.white.opacity(0.76))
                    .multilineTextAlignment(alignment == .center ? .center : .leading)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 1)
            }

            if let liveTrack {
                TrackLineText(
                    track: liveTrack,
                    titleFont: .system(size: subtitleFontSize, weight: .semibold),
                    titleColor: .white.opacity(0.95),
                    artistFont: .system(size: subtitleFontSize, weight: .light),
                    artistColor: .white.opacity(0.74)
                )
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
            } else if let genre = station.genre, !genre.isEmpty {
                Text(genre)
                    .font(.system(size: subtitleFontSize, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))
                    .multilineTextAlignment(alignment == .center ? .center : .leading)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
            }
        }
    }

    @ViewBuilder
    private func heroActionButtons(
        station: Station,
        isTuned: Bool,
        isActivePlaying: Bool,
        strings s: RadioStrings
    ) -> some View {
        let buttonFont: Font = .subheadline.weight(.semibold)
        let buttonHeight: CGFloat = layout.isCompactWidth ? 26 : 28
        let horizontalPad: CGFloat = layout.isCompactWidth ? 6 : 10
        let playButtonWidth: CGFloat = layout.isCompactWidth ? 96 : 108

        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    if isTuned {
                        controller.togglePlayPause()
                    } else {
                        controller.tune(to: station)
                    }
                } label: {
                    Label(
                        isActivePlaying ? s.pauseCTA : s.playCTA,
                        systemImage: isActivePlaying ? "pause.fill" : "play.fill"
                    )
                    .font(buttonFont)
                    .lineLimit(1)
                    .frame(width: playButtonWidth, height: buttonHeight)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .tint(.pink)
                .controlSize(.regular)

                if !station.tracks.isEmpty {
                    Button {
                        showTracklistPopover.toggle()
                    } label: {
                        Label(s.tracklist, systemImage: "list.bullet")
                            .font(buttonFont)
                            .foregroundStyle(showTracklistPopover ? Color.pink : Color.white)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, horizontalPad)
                            .frame(minHeight: buttonHeight)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.regular)
                    .popover(isPresented: $showTracklistPopover, arrowEdge: .bottom) {
                        TracklistSidebarView(controller: controller)
                            .frame(width: 320, height: 420)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func heroNoticeView(
        station: Station,
        isMissing: Bool,
        strings s: RadioStrings
    ) -> some View {
        let allAudioMissing = !controller.stations.isEmpty
            && controller.missingAudioIDs.count == controller.stations.count
            && controller.resolvedRemoteAudioBaseURL == nil

        VStack(alignment: layout.isCompactWidth ? .center : .leading, spacing: 8) {
            if isMissing || allAudioMissing {
                let message = allAudioMissing
                    ? s.noAudioConfiguredBanner
                    : s.missingAudioLabel(fileName: station.audioFile)

                HStack(spacing: 10) {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.yellow)
                        .lineLimit(2)

                    SettingsLink {
                        Text(s.openSettingsCTA)
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.link)

                    Link(destination: RadioLinks.audioSetupGuideURL) {
                        Text(s.setupGuideCTA)
                            .font(.caption)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .glassEffect(.regular, in: .capsule)
            }

            if let notice = controller.playbackNotice {
                Label(notice, systemImage: "info.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
            }
        }
    }
}
