import GTAVIRadioCore
import SwiftUI

struct RadioMuteButton: View {
    @Bindable var controller: RadioPlayerController
    var iconSize: CGFloat = 15
    var frameSize: CGFloat = 26

    var body: some View {
        let s = controller.strings
        Button {
            controller.toggleMute()
        } label: {
            Image(systemName: volumeSymbolName)
                .font(.system(size: iconSize, weight: .medium))
                .frame(width: frameSize, height: frameSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(controller.isMuted ? s.unmute : s.mute)
    }

    var volumeSymbolName: String {
        Self.symbolName(isMuted: controller.isMuted, volume: controller.volume)
    }

    static func symbolName(isMuted: Bool, volume: Float) -> String {
        if isMuted || volume <= 0.001 {
            return "speaker.slash.fill"
        }
        if volume < 0.45 {
            return "speaker.wave.1.fill"
        }
        return "speaker.wave.2.fill"
    }
}

struct RadioVolumeSlider: View {
    @Bindable var controller: RadioPlayerController
    let width: CGFloat

    var body: some View {
        Slider(
            value: Binding(
                get: { Double(controller.volume) },
                set: { controller.volume = Float($0) }
            ),
            in: 0...1
        )
        .controlSize(.small)
        .frame(width: width)
    }
}

struct FloatingNowPlayingBarView: View {
    @Bindable var controller: RadioPlayerController
    let layout: LayoutMetrics
    let showsAuxControls: Bool
    @State private var showTracklistPopover = false
    @State private var showVolumePopover = false

    private var outerHorizontalPadding: CGFloat {
        if layout.isVeryCompactWidth { return 12 }
        if showsAuxControls { return 14 }
        return 20
    }

    private var barSpacing: CGFloat {
        showsAuxControls ? 10 : 14
    }

    private var logoSize: CGFloat {
        showsAuxControls ? 36 : 42
    }

    var body: some View {
        let s = controller.strings
        let station = controller.activeStation
        let liveTrack = station.flatMap { controller.liveTrack(for: $0) }
        let hasStations = !controller.stations.isEmpty
        let stepIconSize: CGFloat = layout.isVeryCompactWidth ? 15 : 17
        let stepFrameSize: CGFloat = layout.isVeryCompactWidth ? 30 : (showsAuxControls ? 32 : 36)
        let playIconSize: CGFloat = layout.isVeryCompactWidth ? 19 : 22
        let playFrameSize: CGFloat = layout.isVeryCompactWidth ? 36 : (showsAuxControls ? 38 : 42)

        HStack(spacing: barSpacing) {
            if showsAuxControls {
                transportCluster(
                    hasStations: hasStations,
                    stepIconSize: stepIconSize,
                    stepFrameSize: stepFrameSize,
                    playIconSize: playIconSize,
                    playFrameSize: playFrameSize,
                    strings: s
                )
                nowPlayingInfo(station: station, liveTrack: liveTrack, strings: s)
                auxControls(station: station, strings: s)
            } else {
                nowPlayingInfo(station: station, liveTrack: liveTrack, strings: s)
                transportCluster(
                    hasStations: hasStations,
                    stepIconSize: stepIconSize,
                    stepFrameSize: stepFrameSize,
                    playIconSize: playIconSize,
                    playFrameSize: playFrameSize,
                    strings: s
                )
            }
        }
        .padding(.horizontal, layout.isVeryCompactWidth ? 12 : 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
        .frame(maxWidth: showsAuxControls ? .infinity : 600)
        .padding(.horizontal, outerHorizontalPadding)
        .padding(.bottom, layout.isVeryCompactWidth ? 12 : 14)
        .onChange(of: showsAuxControls) { _, shows in
            if !shows {
                showTracklistPopover = false
                showVolumePopover = false
            }
        }
    }

    @ViewBuilder
    private func transportCluster(
        hasStations: Bool,
        stepIconSize: CGFloat,
        stepFrameSize: CGFloat,
        playIconSize: CGFloat,
        playFrameSize: CGFloat,
        strings s: RadioStrings
    ) -> some View {
        HStack(spacing: layout.isVeryCompactWidth ? 2 : (showsAuxControls ? 4 : 8)) {
            Button {
                controller.tunePrevious()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: stepIconSize, weight: .semibold))
                    .frame(width: stepFrameSize, height: stepFrameSize)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(hasStations ? .primary : .tertiary)
            .disabled(!hasStations)
            .help(s.previousStationTooltip)

            Button {
                controller.togglePlayPause()
            } label: {
                Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: playIconSize, weight: .bold))
                    .frame(width: playFrameSize, height: playFrameSize)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(hasStations ? .primary : .tertiary)
            .disabled(!hasStations)
            .help(controller.isPlaying ? s.pauseSpaceTooltip : s.playSpaceTooltip)

            Button {
                controller.tuneNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: stepIconSize, weight: .semibold))
                    .frame(width: stepFrameSize, height: stepFrameSize)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(hasStations ? .primary : .tertiary)
            .disabled(!hasStations)
            .help(s.nextStationTooltip)
        }
    }

    @ViewBuilder
    private func nowPlayingInfo(
        station: Station?,
        liveTrack: TrackEntry?,
        strings s: RadioStrings
    ) -> some View {
        HStack(spacing: 10) {
            StationLogoView(
                url: station.flatMap { controller.logoURL(for: $0) },
                size: logoSize,
                cornerRadius: 9
            )

            VStack(alignment: .leading, spacing: 1) {
                if let liveTrack {
                    TrackLineText(
                        track: liveTrack,
                        titleFont: .callout.weight(.semibold),
                        titleColor: .primary,
                        artistFont: .callout.weight(.light),
                        artistColor: .secondary
                    )
                } else {
                    Text(station.map { s.stationName(for: $0) } ?? s.notPlayingTitle)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Text(station.map { s.stationName(for: $0) } ?? s.notPlayingSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func auxControls(station: Station?, strings s: RadioStrings) -> some View {
        HStack(spacing: layout.isVeryCompactWidth ? 4 : 8) {
            if station != nil {
                Button {
                    showTracklistPopover.toggle()
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(showTracklistPopover ? Color.pink : Color.primary)
                        .frame(width: 32, height: 32)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(s.viewTracklist)
                .popover(isPresented: $showTracklistPopover, arrowEdge: .top) {
                    TracklistSidebarView(controller: controller)
                        .frame(width: 320, height: 420)
                }
            }

            Button {
                showVolumePopover.toggle()
            } label: {
                Image(systemName: RadioMuteButton.symbolName(isMuted: controller.isMuted, volume: controller.volume))
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(controller.isMuted ? s.unmute : s.mute)
            .popover(isPresented: $showVolumePopover, arrowEdge: .top) {
                HStack(spacing: 10) {
                    RadioMuteButton(controller: controller, iconSize: 15, frameSize: 26)
                    RadioVolumeSlider(controller: controller, width: 120)
                }
                .padding(12)
            }
        }
    }
}
