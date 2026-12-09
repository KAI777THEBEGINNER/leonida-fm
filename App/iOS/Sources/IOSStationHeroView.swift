import GTAVIRadioCore
import SwiftUI

struct IOSStationHeroView: View {
    @Bindable var controller: RadioPlayerController
    let contentWidth: CGFloat
    let horizontalPadding: CGFloat
    var onHeightChange: (CGFloat) -> Void = { _ in }
    var onOpenTracklist: () -> Void = {}

    private var heroStation: Station? {
        controller.activeStation ?? controller.visibleStations.first ?? controller.stations.first
    }

    private var titleFontSize: CGFloat {
        if contentWidth < 320 { return 42 }
        if contentWidth < 460 { return 50 }
        return 60
    }

    private var titleWidth: CGFloat {
        max(200, contentWidth)
    }

    var body: some View {
        Group {
            if let station = heroStation {
                stationHero(station)
            } else {
                emptyHero
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, horizontalPadding)
        .padding(.top, 28)
        .padding(.bottom, 20)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
            onHeightChange(newHeight)
        }
        .animation(.easeInOut(duration: 0.25), value: controller.activeStation?.id)
        .animation(.easeInOut(duration: 0.2), value: controller.heroFontStyle)
    }

    private func stationHero(_ station: Station) -> some View {
        let s = controller.strings
        let isTuned = controller.activeStation?.id == station.id
        let isActivePlaying = isTuned && controller.isPlaying
        let liveTrack = controller.liveTrack(for: station)
        let spec = HeroFontCatalog.shared.spec(for: controller.heroFontStyle)
        let isStarred = controller.isStarred(station)

        return VStack(spacing: 12) {
            // The hero title is always the English broadcast name, so the badge only appears
            // when it adds information (Simplified Chinese localized name).
            if !s.isEnglish {
                stationBadge(station, strings: s)
            }

            HeroTitleView(
                text: station.name,
                spec: spec,
                baseFontSize: titleFontSize,
                maxWidth: titleWidth,
                alignment: .center
            )

            if let hosts = station.hosts, !hosts.isEmpty {
                Text(hosts)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.4), radius: 6, y: 1)
            }

            if let liveTrack {
                TrackLineText(
                    track: liveTrack,
                    titleFont: .system(size: 16, weight: .semibold),
                    titleColor: .white.opacity(0.96),
                    artistFont: .system(size: 16, weight: .light),
                    artistColor: .white.opacity(0.72)
                )
                .multilineTextAlignment(.center)
                .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
            } else if let genre = station.genre, !genre.isEmpty {
                Text(genre)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
            }

            heroActions(
                station: station,
                isTuned: isTuned,
                isActivePlaying: isActivePlaying,
                isStarred: isStarred,
                strings: s
            )
            .padding(.top, 4)
        }
    }

    private var emptyHero: some View {
        let spec = HeroFontCatalog.shared.spec(for: controller.heroFontStyle)

        return VStack(spacing: 10) {
            HeroTitleView(
                text: "Leonida FM",
                spec: spec,
                baseFontSize: titleFontSize,
                maxWidth: titleWidth,
                alignment: .center
            )

            Text(controller.strings.iosFilesHint)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: .black.opacity(0.4), radius: 6, y: 1)
        }
    }

    @ViewBuilder
    private func stationBadge(_ station: Station, strings s: RadioStrings) -> some View {
        Text(s.stationName(for: station))
            .font(.caption.weight(.semibold))
            .tracking(0.8)
            .foregroundStyle(.white.opacity(0.92))
            .lineLimit(1)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .glassEffect(.regular, in: .capsule)
    }

    @ViewBuilder
    private func heroActions(
        station: Station,
        isTuned: Bool,
        isActivePlaying: Bool,
        isStarred: Bool,
        strings s: RadioStrings
    ) -> some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    IOSHaptics.lightImpact()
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
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .tint(.pink)

                if !station.tracks.isEmpty {
                    Button {
                        IOSHaptics.lightImpact()
                        onOpenTracklist()
                    } label: {
                        Label(s.tracklist, systemImage: "list.bullet")
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                }

                Button {
                    IOSHaptics.lightImpact()
                    controller.toggleStar(for: station)
                } label: {
                    Image(systemName: isStarred ? "star.fill" : "star")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(isStarred ? Color.yellow : Color.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .clipShape(Circle())
                .accessibilityLabel(isStarred ? s.removeFromLiked : s.addToLiked)
            }
        }
    }
}
