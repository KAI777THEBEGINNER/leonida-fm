import GTAVIRadioCore
import SwiftUI

struct IOSTracklistSheet: View {
    @Bindable var controller: RadioPlayerController

    var body: some View {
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func header(for station: Station) -> some View {
        let s = controller.strings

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

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        IOSHaptics.lightImpact()
                        controller.tunePrevious()
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .clipShape(Circle())
                    .accessibilityLabel(s.previousStation)

                    Button {
                        IOSHaptics.lightImpact()
                        controller.tuneNext()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .clipShape(Circle())
                    .accessibilityLabel(s.nextStation)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private func trackList(for station: Station) -> some View {
        let s = controller.strings
        let liveTrack = controller.liveTrack(for: station)

        if station.tracks.isEmpty {
            ContentUnavailableView(s.noTracklistTitle, systemImage: "list.bullet")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let padCount = min(3, station.tracks.count)
            let schedule = LiveClockEngine.stitchedSchedule(for: station.tracks, padCount: padCount)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(schedule.enumerated()), id: \.element.id) { index, item in
                            let track = item.track
                            let isCurrent = item.cycleOffset == 0 && track.id == liveTrack?.id
                            let edgeEffect = Self.listEdgeEffect(
                                index: index,
                                total: schedule.count,
                                padCount: padCount
                            )

                            HStack(alignment: .center, spacing: 10) {
                                Text(
                                    controller.formattedBroadcastTime(
                                        for: track,
                                        in: station,
                                        cycleOffset: item.cycleOffset
                                    )
                                )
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
                            .id(item.id)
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
        guard let liveTrack else { return }
        let targetID = "0:\(liveTrack.id)"
        if animated {
            withAnimation(.easeInOut(duration: 0.22)) {
                proxy.scrollTo(targetID, anchor: .center)
            }
        } else {
            proxy.scrollTo(targetID, anchor: .center)
        }
    }

    private static func listEdgeEffect(
        index: Int,
        total: Int,
        padCount: Int
    ) -> (opacity: Double, blur: CGFloat) {
        let distanceFromEdge = min(index, total - 1 - index)
        guard padCount > 0, distanceFromEdge < padCount else {
            return (1.0, 0.0)
        }
        let t = Double(distanceFromEdge) / Double(padCount)
        let opacity = 0.25 + 0.75 * t
        let blur = CGFloat(pow(1.0 - t, 1.5) * 2.8)
        return (opacity, blur)
    }
}
