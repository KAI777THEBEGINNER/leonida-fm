import GTAVIRadioCore
import SwiftUI

struct TracklistSidebarView: View {
    @Bindable var controller: RadioPlayerController

    var body: some View {
        let s = controller.strings
        let station = controller.activeStation
        let liveTrack = station.flatMap { controller.liveTrack(for: $0) }

        VStack(alignment: .leading, spacing: 0) {
            if let station {
                HStack(spacing: 10) {
                    StationLogoView(
                        url: controller.logoURL(for: station),
                        size: 36,
                        cornerRadius: 8
                    )

                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.stationName(for: station))
                            .font(.headline)
                            .lineLimit(1)

                        Text(s.trackCount(station.tracks.count))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Divider()
            }

            if let station, !station.tracks.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(station.tracks) { track in
                                let isCurrent = track.id == liveTrack?.id
                                HStack(alignment: .center, spacing: 10) {
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(track.formattedStartTime)
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(isCurrent ? Color.pink : .secondary)
                                            .frame(width: 50, alignment: .trailing)

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(track.title)
                                                .font(.callout)
                                                .fontWeight(isCurrent ? .semibold : .regular)
                                                .foregroundStyle(isCurrent ? Color.primary : Color.primary.opacity(0.9))

                                            if let artist = track.artist, !artist.isEmpty {
                                                Text(artist)
                                                    .font(.caption.weight(.light))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }

                                    if isCurrent {
                                        Image(systemName: "waveform")
                                            .font(.system(size: 22, weight: .medium))
                                            .foregroundStyle(Color.pink)
                                            .frame(width: 26, alignment: .center)
                                            .symbolEffect(
                                                .variableColor.iterative.dimInactiveLayers,
                                                isActive: controller.isPlaying
                                            )
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(isCurrent ? Color.pink.opacity(0.15) : Color.clear)
                                )
                                .id(track.id)
                            }
                        }
                        .padding(8)
                    }
                    .onAppear {
                        if let id = liveTrack?.id {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                    .onChange(of: station.id) { _, _ in
                        if let id = liveTrack?.id {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                    .onChange(of: liveTrack?.id) { _, newID in
                        if let newID {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                proxy.scrollTo(newID, anchor: .center)
                            }
                        }
                    }
                }
            } else {
                ContentUnavailableView(s.noTracklistTitle, systemImage: "list.bullet")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
