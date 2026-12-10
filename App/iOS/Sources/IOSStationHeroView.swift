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

    private var fixedTitleSlotHeight: CGFloat {
        (titleFontSize * 2.65).rounded()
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
        .padding(.top, 18)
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

        return VStack(spacing: 12) {
            HeroTitleView(
                text: station.name,
                spec: spec,
                baseFontSize: titleFontSize,
                maxWidth: titleWidth,
                alignment: .center
            )
            .frame(height: fixedTitleSlotHeight, alignment: .bottom)

            Group {
                if let hosts = station.hosts, !hosts.isEmpty {
                    Text(hosts)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .shadow(color: .black.opacity(0.4), radius: 6, y: 1)
                } else {
                    Color.clear
                }
            }
            .frame(height: 18)

            Group {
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
                } else {
                    Color.clear
                }
            }
            .frame(height: 22)

            heroActions(
                station: station,
                isTuned: isTuned,
                isActivePlaying: isActivePlaying,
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
    private func heroActions(
        station: Station,
        isTuned: Bool,
        isActivePlaying: Bool,
        strings s: RadioStrings
    ) -> some View {
        let hasTracks = !station.tracks.isEmpty

        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Image(systemName: "airplayaudio")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .allowsHitTesting(false)

                    IOSAudioRoutePickerView(buttonSize: 54, isGlyphHidden: true)
                        .frame(width: 54, height: 54)
                }
                .frame(width: 54, height: 54)
                .glassEffect(.regular.interactive(), in: .circle)
                .clipShape(Circle())
                .accessibilityLabel(s.audioOutputTitle)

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
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(width: 148, height: 54)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(.pink).interactive(), in: .capsule)
                .clipShape(Capsule())

                Button {
                    IOSHaptics.lightImpact()
                    onOpenTracklist()
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 54, height: 54)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .clipShape(Circle())
                .disabled(!hasTracks)
                .opacity(hasTracks ? 1.0 : 0.45)
                .accessibilityLabel(s.tracklist)
            }
        }
    }
}
