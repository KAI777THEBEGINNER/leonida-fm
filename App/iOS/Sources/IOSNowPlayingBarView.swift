import GTAVIRadioCore
import SwiftUI

struct IOSNowPlayingBarView: View {
    private enum SwipeEdge {
        case leading
        case trailing
    }

    @Bindable var controller: RadioPlayerController
    var onOpenTracklist: () -> Void

    @State private var dragOffset: CGFloat = 0
    @State private var activeSwipeEdge: SwipeEdge?
    @State private var fadeClearTask: Task<Void, Never>?
    @State private var didTriggerSwipeHaptic = false
    @State private var didSwipeHorizontally = false
    @State private var lastSwipeEndDate: Date = .distantPast

    var body: some View {
        let s = controller.strings
        let station = controller.activeStation
        let liveTrack = station.flatMap { controller.liveTrack(for: $0) }
        let hasStations = !controller.stations.isEmpty

        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 8) {
                nowPlayingInfo(station: station, liveTrack: liveTrack, strings: s)
                    .offset(x: dragOffset * 0.38)
                    .mask {
                        HStack(spacing: 0) {
                            ZStack {
                                Color.black
                                    .opacity(activeSwipeEdge == .leading ? 0 : 1)
                                LinearGradient(
                                    colors: [.clear, .black],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            }
                            .frame(width: 18)

                            Color.black

                            ZStack {
                                Color.black
                                    .opacity(activeSwipeEdge == .trailing ? 0 : 1)
                                LinearGradient(
                                    colors: [.black, .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            }
                            .frame(width: 18)
                        }
                    }
                    .onTapGesture {
                        guard station != nil,
                              !didSwipeHorizontally,
                              Date().timeIntervalSince(lastSwipeEndDate) > 0.25 else {
                            return
                        }
                        IOSHaptics.lightImpact()
                        onOpenTracklist()
                    }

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
            .offset(x: dragOffset * 0.14)
            .simultaneousGesture(stationSwipeGesture(enabled: hasStations))
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .onDisappear {
            fadeClearTask?.cancel()
            fadeClearTask = nil
        }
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

    private func stationSwipeGesture(enabled: Bool) -> some Gesture {
        DragGesture(minimumDistance: 14, coordinateSpace: .local)
            .onChanged { value in
                guard enabled else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy) else { return }
                didSwipeHorizontally = true
                fadeClearTask?.cancel()
                fadeClearTask = nil
                activeSwipeEdge = dx < 0 ? .leading : .trailing
                let clamped = max(-56, min(56, dx))
                dragOffset = clamped
                if abs(dx) >= 44, !didTriggerSwipeHaptic {
                    didTriggerSwipeHaptic = true
                    IOSHaptics.lightImpact()
                } else if abs(dx) < 36, didTriggerSwipeHaptic {
                    didTriggerSwipeHaptic = false
                }
            }
            .onEnded { value in
                guard enabled else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                let predictedDX = value.predictedEndTranslation.width
                if didSwipeHorizontally {
                    lastSwipeEndDate = Date()
                    didSwipeHorizontally = false
                }
                if abs(dx) > abs(dy) {
                    if dx <= -44 || predictedDX <= -90 {
                        if !didTriggerSwipeHaptic { IOSHaptics.lightImpact() }
                        controller.tunePrevious()
                    } else if dx >= 44 || predictedDX >= 90 {
                        if !didTriggerSwipeHaptic { IOSHaptics.lightImpact() }
                        controller.tuneNext()
                    }
                }
                didTriggerSwipeHaptic = false
                withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                    dragOffset = 0
                }
                fadeClearTask?.cancel()
                fadeClearTask = Task {
                    try? await Task.sleep(nanoseconds: 340_000_000)
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.14)) {
                        activeSwipeEdge = nil
                    }
                }
            }
    }
}
