import GTAVIRadioCore
import SwiftUI

struct IOSNowPlayingBarView: View {
    @Bindable var controller: RadioPlayerController
    var onOpenTracklist: () -> Void

    var body: some View {
        let s = controller.strings
        let station = controller.activeStation
        let liveTrack = station.flatMap { controller.liveTrack(for: $0) }
        let hasStations = !controller.stations.isEmpty

        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 8) {
                Button {
                    IOSHaptics.lightImpact()
                    onOpenTracklist()
                } label: {
                    nowPlayingInfo(station: station, liveTrack: liveTrack, strings: s)
                }
                .buttonStyle(.plain)
                .disabled(station == nil)

                Button {
                    IOSHaptics.lightImpact()
                    controller.togglePlayPause()
                } label: {
                    Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(hasStations ? Color.white : Color.white.opacity(0.35))
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(!hasStations)
                .accessibilityLabel(controller.isPlaying ? s.pauseShort : s.playShort)

                Button {
                    IOSHaptics.lightImpact()
                    controller.tuneNext()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(hasStations ? Color.white : Color.white.opacity(0.35))
                        .frame(width: 38, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(!hasStations)
                .accessibilityLabel(s.nextStation)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func nowPlayingInfo(
        station: Station?,
        liveTrack: TrackEntry?,
        strings s: RadioStrings
    ) -> some View {
        HStack(spacing: 10) {
            IOSStationLogoView(
                url: station.flatMap { controller.logoURL(for: $0) },
                size: 36,
                cornerRadius: 9,
                monogram: station.map {
                    IOSStationMonogram.text(for: $0, language: controller.resolvedLanguage)
                } ?? ""
            )

            VStack(alignment: .leading, spacing: 1) {
                if let liveTrack {
                    TrackLineText(
                        track: liveTrack,
                        titleFont: .subheadline.weight(.semibold),
                        titleColor: .white,
                        artistFont: .subheadline.weight(.light),
                        artistColor: .white.opacity(0.68)
                    )
                } else {
                    Text(station.map { s.stationName(for: $0) } ?? s.notPlayingTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Text(station.map { s.stationName(for: $0) } ?? s.notPlayingSubtitle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}
