import CoreGraphics
import ImageIO
import SwiftUI

struct LoadscreenCarouselView: View {
    let urls: [URL]
    var isPlaying: Bool = false
    var blurAnchorY: CGFloat = 376
    var firstRowTileHeight: CGFloat = 164

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playlist: [URL] = []
    @State private var currentIndex = 0
    @State private var slotA = SlideSlot()
    @State private var slotB = SlideSlot()
    @State private var showingA = true
    @State private var zCounter: Double = 1
    @State private var isPlaybackActive = false

    private let slideHoldSeconds: Double = 9.0
    private let fadeDurationSeconds: Double = 1.6

    private var zoomDurationSeconds: Double {
        slideHoldSeconds + fadeDurationSeconds * 2.0 + 1.5
    }

    private struct SlideSlot {
        var token = UUID()
        var image: CGImage?
        var opacity: Double = 0
        var scale: CGFloat = 1.0
        var zIndex: Double = 0
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let height = max(size.height, 1)
            let rowH = max(firstRowTileHeight, 120)
            let midStart = blurAnchorY + rowH * 0.16
            let deepStart = blurAnchorY + rowH * 0.44
            let scrimStart = blurAnchorY + rowH * 0.08

            ZStack {
                Color(white: 0.08)

                Group {
                    // 1. Sharp artwork base (visible in Hero and upper first album row)
                    slideLayers(in: size)

                    // 2. Mid-stage gentle progressive Gaussian blur
                    slideLayers(in: size)
                        .blur(radius: 10, opaque: true)
                        .mask {
                            LinearGradient(
                                stops: Self.progressiveMaskStops(
                                    yStart: midStart,
                                    yEnd: midStart + 210,
                                    height: height
                                ),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }

                    // 3. Deep Gaussian blur starting near upper 44% of first album row
                    slideLayers(in: size)
                        .blur(radius: 34, opaque: true)
                        .mask {
                            LinearGradient(
                                stops: Self.progressiveMaskStops(
                                    yStart: deepStart,
                                    yEnd: deepStart + 250,
                                    height: height
                                ),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                }
                .saturation(isPlaying ? 1.0 : 0.0)
                .contrast(isPlaying ? 1.0 : 1.06)
                .animation(.easeInOut(duration: 0.55), value: isPlaying)

                // Darken monochrome backdrop while radio playback is paused
                Color.black.opacity(isPlaying ? 0.0 : 0.30)
                    .animation(.easeInOut(duration: 0.55), value: isPlaying)

                // 4. Progressive translucent black gradient scrim
                LinearGradient(
                    stops: Self.progressiveMaskStops(
                        yStart: scrimStart,
                        yEnd: scrimStart + 260,
                        height: height,
                        minOpacity: 0.0,
                        maxOpacity: 0.34
                    ),
                    startPoint: .top,
                    endPoint: .bottom
                )

                // 5. Gentle cosine-eased top vignette for titlebar / glass toolbar legibility
                VStack(spacing: 0) {
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.08), location: 0.0),
                            .init(color: .black.opacity(0.068), location: 0.22),
                            .init(color: .black.opacity(0.044), location: 0.45),
                            .init(color: .black.opacity(0.02), location: 0.68),
                            .init(color: .black.opacity(0.005), location: 0.86),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 88)
                    Spacer(minLength: 0)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .onAppear {
            isPlaybackActive = isPlaying
        }
        .onChange(of: isPlaying) { _, active in
            isPlaybackActive = active
        }
        .task(id: urls) {
            await runCarousel()
        }
    }

    @ViewBuilder
    private func slideLayers(in size: CGSize) -> some View {
        ZStack {
            if let imgA = slotA.image {
                slideImage(imgA, slot: slotA, size: size)
            }
            if let imgB = slotB.image {
                slideImage(imgB, slot: slotB, size: size)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    @ViewBuilder
    private func slideImage(_ cgImage: CGImage, slot: SlideSlot, size: CGSize) -> some View {
        Image(decorative: cgImage, scale: 1.0)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: size.width, height: size.height)
            .scaleEffect(reduceMotion ? 1.0 : slot.scale)
            .clipped()
            .opacity(slot.opacity)
            .zIndex(slot.zIndex)
            .id(slot.token)
    }

    private static func progressiveMaskStops(
        yStart: CGFloat,
        yEnd: CGFloat,
        height: CGFloat,
        minOpacity: Double = 0,
        maxOpacity: Double = 1
    ) -> [Gradient.Stop] {
        let h = max(height, 1)
        let span = max(yEnd - yStart, 1)

        func alpha(at y: CGFloat) -> Double {
            let t = min(1.0, max(0.0, Double((y - yStart) / span)))
            let smooth = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
            return minOpacity + (maxOpacity - minOpacity) * smooth
        }

        var stops: [Gradient.Stop] = [
            .init(color: .black.opacity(alpha(at: 0)), location: 0)
        ]

        let clampedStart = min(h, max(0, yStart))
        let clampedEnd = min(h, max(0, yEnd))
        let sampleCount = 20

        if clampedEnd > clampedStart {
            for i in 0...sampleCount {
                let y = clampedStart + (clampedEnd - clampedStart) * CGFloat(i) / CGFloat(sampleCount)
                let loc = Double(y / h)
                if loc > 0.0001 && loc < 0.9999 {
                    stops.append(.init(color: .black.opacity(alpha(at: y)), location: loc))
                }
            }
        }

        stops.append(.init(color: .black.opacity(alpha(at: h)), location: 1))
        return stops
    }

    private func withoutAnimation(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, body)
    }

    private func updateSlot(isA: Bool, _ mutate: (inout SlideSlot) -> Void) {
        if isA {
            mutate(&slotA)
        } else {
            mutate(&slotB)
        }
    }

    private func waitUntilPlaybackActive() async {
        while !Task.isCancelled && !isPlaybackActive {
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
    }

    private func waitActiveSeconds(_ total: Double) async {
        var elapsed = 0.0
        let tick = 0.25
        while !Task.isCancelled && elapsed < total {
            try? await Task.sleep(nanoseconds: UInt64(tick * 1_000_000_000))
            if isPlaybackActive {
                elapsed += tick
            }
        }
    }

    private func runCarousel() async {
        guard !urls.isEmpty else {
            withoutAnimation {
                slotA = SlideSlot()
                slotB = SlideSlot()
            }
            return
        }

        let shuffled = urls.shuffled()
        playlist = shuffled
        currentIndex = 0

        if let first = await Self.decodeCGImage(at: shuffled[0]) {
            guard !Task.isCancelled else { return }
            withoutAnimation {
                slotA = SlideSlot(token: UUID(), image: first, opacity: 1.0, scale: 1.0, zIndex: 1)
                slotB = SlideSlot()
                showingA = true
                zCounter = 1
            }

            await waitUntilPlaybackActive()
            guard !Task.isCancelled else { return }

            try? await Task.sleep(nanoseconds: 50_000_000)
            guard !Task.isCancelled else { return }

            if !reduceMotion && isPlaybackActive {
                withAnimation(.linear(duration: zoomDurationSeconds)) {
                    slotA.scale = 1.06
                }
            }
        }

        guard shuffled.count > 1 else { return }

        while !Task.isCancelled {
            await waitActiveSeconds(slideHoldSeconds)
            await waitUntilPlaybackActive()
            guard !Task.isCancelled else { break }

            let nextIndex = (currentIndex + 1) % playlist.count
            guard let nextImage = await Self.decodeCGImage(at: playlist[nextIndex]) else {
                currentIndex = nextIndex
                continue
            }
            await waitUntilPlaybackActive()
            guard !Task.isCancelled else { break }

            let incomingIsA = !showingA
            let outgoingIsA = showingA
            zCounter += 1
            let nextZ = zCounter

            withoutAnimation {
                updateSlot(isA: incomingIsA) { slot in
                    slot = SlideSlot(token: UUID(), image: nextImage, opacity: 0.0, scale: 1.0, zIndex: nextZ)
                }
            }

            try? await Task.sleep(nanoseconds: 50_000_000)
            guard !Task.isCancelled else { break }

            withAnimation(.easeInOut(duration: fadeDurationSeconds)) {
                updateSlot(isA: incomingIsA) { slot in
                    slot.opacity = 1.0
                }
            }
            if !reduceMotion {
                withAnimation(.linear(duration: zoomDurationSeconds)) {
                    updateSlot(isA: incomingIsA) { slot in
                        slot.scale = 1.06
                    }
                }
            }

            try? await Task.sleep(nanoseconds: UInt64((fadeDurationSeconds + 0.15) * 1_000_000_000))
            guard !Task.isCancelled else { break }

            withoutAnimation {
                updateSlot(isA: outgoingIsA) { slot in
                    slot.image = nil
                    slot.opacity = 0
                }
            }

            currentIndex = nextIndex
            showingA.toggle()
        }
    }

    private nonisolated static func decodeCGImage(at url: URL) async -> CGImage? {
        await Task.detached(priority: .utility) {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceShouldCache: true,
                kCGImageSourceShouldCacheImmediately: true
            ]
            return CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary)
        }.value
    }
}

struct BackdropFilmVeilView: View {
    private static let grainTile: CGImage = makeFilmGrainTile()

    var body: some View {
        ZStack {
            Color.black.opacity(0.5625)

            Image(decorative: Self.grainTile, scale: 2.0)
                .resizable(resizingMode: .tile)
                .blendMode(.overlay)
                .opacity(0.125)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private static func makeFilmGrainTile(size: Int = 256) -> CGImage {
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        var state: UInt64 = 0x5EED_CAFE_BABE_1986

        func nextByte() -> UInt8 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return UInt8((state >> 56) & 0xFF)
        }

        for i in 0..<(size * size) {
            let n = nextByte()
            let idx = i * 4
            bytes[idx] = n
            bytes[idx + 1] = n
            bytes[idx + 2] = n
            bytes[idx + 3] = 255
        }

        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cgImage = CGImage(
                  width: size,
                  height: size,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: size * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: false,
                  intent: .defaultIntent
              ) else {
            return CGContext(
                data: nil,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!.makeImage()!
        }
        return cgImage
    }
}
