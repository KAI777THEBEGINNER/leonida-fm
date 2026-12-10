import GTAVIRadioCore
import SwiftUI

struct IOSTracklistSheet: View {
    @Bindable var controller: RadioPlayerController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let station = controller.activeStation {
                    header(for: station)
                    Divider().opacity(0.35)
                    trackList(for: station)
                } else {
                    ContentUnavailableView(
                        controller.strings.notPlayingTitle,
                        systemImage: "radio",
                        description: Text(controller.strings.notPlayingSubtitle)
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(controller.activeStation.map { controller.strings.stationName(for: $0) } ?? controller.strings.tracklist)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(controller.strings.done) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func header(for station: Station) -> some View {
        let s = controller.strings
        let isStarred = controller.isStarred(station)

        VStack(spacing: 14) {
            HStack(spacing: 12) {
                IOSStationLogoView(
                    url: controller.logoURL(for: station),
                    size: 52,
                    cornerRadius: 12,
                    monogram: IOSStationMonogram.text(for: station, language: controller.resolvedLanguage)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(s.stationName(for: station))
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(station.hosts ?? s.categoryTitle(station.category))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text(s.trackCount(station.tracks.count))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                Button {
                    IOSHaptics.lightImpact()
                    controller.toggleStar(for: station)
                } label: {
                    Image(systemName: isStarred ? "star.fill" : "star")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isStarred ? Color.yellow : Color.white)
                        .frame(width: 36, height: 36)
                        .contentShape(Circle())
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .clipShape(Circle())
                .accessibilityLabel(isStarred ? s.removeFromLiked : s.addToLiked)

                IOSAudioRoutePickerView(buttonSize: 34)
                    .frame(width: 34, height: 34)
                    .accessibilityLabel(s.audioOutputTitle)
            }

            transportRow(for: station, strings: s)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private func transportRow(for station: Station, strings s: RadioStrings) -> some View {
        let isTuned = controller.activeStation?.id == station.id
        let isPlaying = isTuned && controller.isPlaying

        HStack(spacing: 30) {
            Button {
                IOSHaptics.lightImpact()
                controller.tunePrevious()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(s.previousStation)

            Button {
                IOSHaptics.lightImpact()
                if isTuned {
                    controller.togglePlayPause()
                } else {
                    controller.tune(to: station)
                }
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 22, weight: .bold))
                    .frame(width: 56, height: 56)
                    .contentShape(Circle())
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .tint(.pink)
            .accessibilityLabel(isPlaying ? s.pauseShort : s.playShort)

            Button {
                IOSHaptics.lightImpact()
                controller.tuneNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(s.nextStation)
        }
    }

    @ViewBuilder
    private func trackList(for station: Station) -> some View {
        let s = controller.strings
        let liveTrack = controller.liveTrack(for: station)

        if station.tracks.isEmpty {
            ContentUnavailableView(s.noTracklistTitle, systemImage: "list.bullet")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(station.tracks.enumerated()), id: \.element.id) { index, track in
                            let isCurrent = track.id == liveTrack?.id
                            let edgeEffect = Self.listEdgeEffect(
                                index: index,
                                total: station.tracks.count,
                                isCurrent: isCurrent
                            )

                            HStack(alignment: .center, spacing: 10) {
                                Text(controller.formattedBroadcastTime(for: track, in: station))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(isCurrent ? Color.pink : .secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(
                                        width: controller.clockTimeFormat == .twelveHour ? 68 : 54,
                                        alignment: .trailing
                                    )

                                TrackLineText(
                                    track: track,
                                    titleFont: .callout.weight(isCurrent ? .semibold : .regular),
                                    titleColor: isCurrent ? .white : .white.opacity(0.9),
                                    artistFont: .caption.weight(.light),
                                    artistColor: .secondary
                                )
                                .frame(maxWidth: .infinity, alignment: .leading)

                                if isCurrent {
                                    Image(systemName: "waveform")
                                        .font(.system(size: 22, weight: .medium))
                                        .foregroundStyle(Color.pink)
                                        .frame(width: 26, alignment: .center)
                                        .symbolEffect(
                                            .variableColor.iterative,
                                            isActive: controller.isPlaying
                                        )
                                }
                            }
                            .frame(minHeight: 44)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 2)
                            .background {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isCurrent ? Color.pink.opacity(0.15) : Color.clear)
                            }
                            .opacity(edgeEffect.opacity)
                            .blur(radius: edgeEffect.blur)
                            .id(track.id)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                }
                .onAppear {
                    scrollToCurrent(proxy, liveTrack: liveTrack, animated: false)
                }
                .task(id: station.id) {
                    // Lazy rows may not exist yet when the sheet first lays out; retry once
                    // after the presentation settles so the live track lands centred.
                    try? await Task.sleep(nanoseconds: 220_000_000)
                    guard !Task.isCancelled else { return }
                    scrollToCurrent(proxy, liveTrack: liveTrack, animated: false)
                }
                .onChange(of: station.id) { _, _ in
                    scrollToCurrent(proxy, liveTrack: liveTrack, animated: false)
                }
                .onChange(of: liveTrack?.id) { _, _ in
                    scrollToCurrent(proxy, liveTrack: liveTrack, animated: true)
                }
            }
        }
    }

    private func scrollToCurrent(
        _ proxy: ScrollViewProxy,
        liveTrack: TrackEntry?,
        animated: Bool
    ) {
        guard let id = liveTrack?.id else { return }
        if animated {
            withAnimation(.easeInOut(duration: 0.22)) {
                proxy.scrollTo(id, anchor: .center)
            }
        } else {
            proxy.scrollTo(id, anchor: .center)
        }
    }

    private static func listEdgeEffect(
        index: Int,
        total: Int,
        isCurrent: Bool
    ) -> (opacity: Double, blur: CGFloat) {
        let fadeCount = min(3, max(0, (total - 2) / 2))
        let distanceFromEdge = min(index, total - 1 - index)
        guard !isCurrent, fadeCount > 0, distanceFromEdge < fadeCount else {
            return (1.0, 0.0)
        }
        let t = Double(distanceFromEdge) / Double(fadeCount)
        let opacity = 0.25 + 0.75 * t
        let blur = CGFloat(pow(1.0 - t, 1.5) * 2.8)
        return (opacity, blur)
    }
}
