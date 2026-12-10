import CoreGraphics
import CoreImage
import ImageIO
import SwiftUI

enum LoadscreenFramingMode: Equatable, Sendable {
    case aspectFill
    case adaptiveMirroredFill
}

struct LoadscreenCarouselView: View {
    let urls: [URL]
    var isPlaying: Bool = false
    var blurAnchorY: CGFloat = 376
    var firstRowTileHeight: CGFloat = 164
    var framingMode: LoadscreenFramingMode = .aspectFill

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playlist: [URL] = []
    @State private var currentIndex = 0
    @State private var slotA = SlideSlot()
    @State private var slotB = SlideSlot()
    @State private var showingA = true
    @State private var zCounter: Double = 1
    @State private var isPlaybackActive = false
    @State private var monochromeAmount: Double = 1.0

    private let slideHoldSeconds: Double = 9.0
    private let fadeDurationSeconds: Double = 1.6

    private nonisolated static let ciContext = CIContext(options: [.cacheIntermediates: false])

    private var zoomDurationSeconds: Double {
        slideHoldSeconds + fadeDurationSeconds * 2.0 + 1.5
    }

    private var targetZoomScale: CGFloat {
        framingMode == .adaptiveMirroredFill ? 1.035 : 1.06
    }

    private struct SlideMedia: Sendable {
        let art: CGImage
        let artMono: CGImage?
        let glow: CGImage?
        let glowMono: CGImage?
        let soft: CGImage?
        let softMono: CGImage?
        let haze: CGImage?
        let hazeMono: CGImage?
    }

    private struct SlideSlot {
        var token = UUID()
        var media: SlideMedia?
        var opacity: Double = 0
        var scale: CGFloat = 1.0
        var zIndex: Double = 0
        var zoomStartedAt: Date?
        var zoomProgress: Double = 0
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

                ZStack {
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

                // Darken monochrome backdrop while radio playback is paused
                Color.black.opacity(0.30 * monochromeAmount)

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
            monochromeAmount = isPlaying ? 0.0 : 1.0
        }
        .onChange(of: isPlaying) { oldValue, newValue in
            guard oldValue != newValue else { return }
            isPlaybackActive = newValue
            if newValue {
                resumeActiveSlotZoom()
            } else {
                freezeActiveSlotZoom()
            }
            withAnimation(.easeInOut(duration: 0.55)) {
                monochromeAmount = newValue ? 0.0 : 1.0
            }
        }
        .task(id: urls) {
            await runCarousel()
        }
    }

    @ViewBuilder
    private func slideLayers(in size: CGSize) -> some View {
        ZStack {
            if let mediaA = slotA.media {
                slideImage(mediaA, slot: slotA, size: size)
            }
            if let mediaB = slotB.media {
                slideImage(mediaB, slot: slotB, size: size)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    @ViewBuilder
    private func dualToneResizable(_ color: CGImage, mono: CGImage?) -> some View {
        Image(decorative: color, scale: 1.0)
            .resizable()
            .overlay {
                if let mono {
                    Image(decorative: mono, scale: 1.0)
                        .resizable()
                        .opacity(monochromeAmount)
                }
            }
    }

    @ViewBuilder
    private func slideImage(_ media: SlideMedia, slot: SlideSlot, size: CGSize) -> some View {
        if framingMode == .adaptiveMirroredFill {
            adaptiveMirroredSlide(media, slot: slot, size: size)
        } else {
            Image(decorative: media.art, scale: 1.0)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .overlay {
                    if let mono = media.artMono {
                        Image(decorative: mono, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .opacity(monochromeAmount)
                    }
                }
                .frame(width: size.width, height: size.height)
                .scaleEffect(reduceMotion ? 1.0 : slot.scale)
                .clipped()
                .opacity(slot.opacity)
                .zIndex(slot.zIndex)
                .id(slot.token)
        }
    }

    @ViewBuilder
    private func adaptiveMirroredSlide(_ media: SlideMedia, slot: SlideSlot, size: CGSize) -> some View {
        let artW = CGFloat(max(media.art.width, 1))
        let artH = CGFloat(max(media.art.height, 1))
        let fitScale = min(size.width / artW, size.height / artH)
        let fittedW = max(1, (artW * fitScale).rounded())
        let fittedH = max(1, (artH * fitScale).rounded())
        let needsVerticalFill = fittedH < size.height - 1
        let needsHorizontalFill = fittedW < size.width - 1

        if !needsVerticalFill && !needsHorizontalFill {
            dualToneResizable(media.art, mono: media.artMono)
                .frame(width: fittedW, height: fittedH)
                .scaleEffect(reduceMotion ? 1.0 : slot.scale)
                .frame(width: size.width, height: size.height)
                .clipped()
                .opacity(slot.opacity)
                .zIndex(slot.zIndex)
                .id(slot.token)
        } else {
            let centerX = size.width * 0.5
            let centerY: CGFloat = {
                if needsVerticalFill {
                    let maxTop = max(0, size.height - fittedH)
                    // Keep the unblurred sharp artwork anchored in the upper Hero band so the top bar
                    // and station Hero frame faces/artwork cleanly while the bottom flows into the grid.
                    let artTop = min(maxTop * 0.5, size.height * 0.105)
                    return artTop + fittedH * 0.5
                }
                return size.height * 0.5
            }()
            let startPoint: UnitPoint = needsVerticalFill ? .top : .leading
            let endPoint: UnitPoint = needsVerticalFill ? .bottom : .trailing

            ZStack {
                dualToneResizable(media.glow ?? media.art, mono: media.glowMono ?? media.artMono)
                    .frame(width: size.width * 1.12, height: size.height * 1.12)
                    .position(x: size.width * 0.5, y: size.height * 0.5)

                ZStack {
                    mirroredStrip(
                        media.haze ?? media.art,
                        mono: media.hazeMono ?? media.artMono,
                        fittedW: fittedW,
                        fittedH: fittedH,
                        vertical: needsVerticalFill
                    )
                    .mask {
                        LinearGradient(
                            stops: Self.symmetricFadeStops(
                                fadeInStart: 0.02,
                                fadeInEnd: 0.16,
                                fadeOutStart: 0.84,
                                fadeOutEnd: 0.98
                            ),
                            startPoint: startPoint,
                            endPoint: endPoint
                        )
                    }

                    mirroredStrip(
                        media.soft ?? media.art,
                        mono: media.softMono ?? media.artMono,
                        fittedW: fittedW,
                        fittedH: fittedH,
                        vertical: needsVerticalFill
                    )
                    .mask {
                        LinearGradient(
                            stops: Self.symmetricFadeStops(
                                fadeInStart: needsVerticalFill ? 0.24 : 0.28,
                                fadeInEnd: 0.345,
                                fadeOutStart: 0.655,
                                fadeOutEnd: needsVerticalFill ? 0.76 : 0.72
                            ),
                            startPoint: startPoint,
                            endPoint: endPoint
                        )
                    }

                    dualToneResizable(media.art, mono: media.artMono)
                        .frame(width: fittedW, height: fittedH)
                        .mask {
                            LinearGradient(
                                stops: Self.symmetricFadeStops(
                                    fadeInStart: 0.0,
                                    fadeInEnd: needsVerticalFill ? 0.18 : 0.12,
                                    fadeOutStart: needsVerticalFill ? 0.82 : 0.88,
                                    fadeOutEnd: 1.0
                                ),
                                startPoint: startPoint,
                                endPoint: endPoint
                            )
                        }
                }
                .scaleEffect(reduceMotion ? 1.0 : slot.scale)
                .position(x: centerX, y: centerY)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .opacity(slot.opacity)
            .zIndex(slot.zIndex)
            .id(slot.token)
        }
    }

    @ViewBuilder
    private func mirroredStrip(
        _ cgImage: CGImage,
        mono: CGImage?,
        fittedW: CGFloat,
        fittedH: CGFloat,
        vertical: Bool
    ) -> some View {
        if vertical {
            VStack(spacing: 0) {
                dualToneResizable(cgImage, mono: mono)
                    .frame(width: fittedW, height: fittedH)
                    .scaleEffect(x: 1, y: -1)

                dualToneResizable(cgImage, mono: mono)
                    .frame(width: fittedW, height: fittedH)

                dualToneResizable(cgImage, mono: mono)
                    .frame(width: fittedW, height: fittedH)
                    .scaleEffect(x: 1, y: -1)
            }
            .frame(width: fittedW, height: fittedH * 3)
        } else {
            HStack(spacing: 0) {
                dualToneResizable(cgImage, mono: mono)
                    .frame(width: fittedW, height: fittedH)
                    .scaleEffect(x: -1, y: 1)

                dualToneResizable(cgImage, mono: mono)
                    .frame(width: fittedW, height: fittedH)

                dualToneResizable(cgImage, mono: mono)
                    .frame(width: fittedW, height: fittedH)
                    .scaleEffect(x: -1, y: 1)
            }
            .frame(width: fittedW * 3, height: fittedH)
        }
    }

    private static func symmetricFadeStops(
        fadeInStart: Double,
        fadeInEnd: Double,
        fadeOutStart: Double,
        fadeOutEnd: Double
    ) -> [Gradient.Stop] {
        func smootherstep(_ t: Double) -> Double {
            let x = min(1.0, max(0.0, t))
            return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)
        }

        var stops: [Gradient.Stop] = []
        if fadeInStart > 0.0001 {
            stops.append(.init(color: .clear, location: 0.0))
        }

        let rampSamples = 8
        let inSpan = max(fadeInEnd - fadeInStart, 0.0001)
        for i in 0...rampSamples {
            let progress = Double(i) / Double(rampSamples)
            let loc = fadeInStart + inSpan * progress
            stops.append(.init(color: .black.opacity(smootherstep(progress)), location: loc))
        }

        let outSpan = max(fadeOutEnd - fadeOutStart, 0.0001)
        for i in 0...rampSamples {
            let progress = Double(i) / Double(rampSamples)
            let loc = fadeOutStart + outSpan * progress
            stops.append(.init(color: .black.opacity(1.0 - smootherstep(progress)), location: loc))
        }

        if fadeOutEnd < 0.9999 {
            stops.append(.init(color: .clear, location: 1.0))
        }
        return stops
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

    private func freezeActiveSlotZoom() {
        let now = Date()
        let activeIsA = showingA
        let zoomTarget = targetZoomScale
        let zoomDuration = max(zoomDurationSeconds, 0.1)
        var targetScale: CGFloat?

        updateSlot(isA: activeIsA) { slot in
            guard let startedAt = slot.zoomStartedAt else { return }
            let elapsed = max(0, now.timeIntervalSince(startedAt))
            slot.zoomProgress = min(1.0, slot.zoomProgress + elapsed / zoomDuration)
            slot.zoomStartedAt = nil
            targetScale = 1.0 + (zoomTarget - 1.0) * CGFloat(slot.zoomProgress)
        }

        if let targetScale {
            withAnimation(.easeOut(duration: 0.45)) {
                updateSlot(isA: activeIsA) { slot in
                    slot.scale = targetScale
                }
            }
        }
    }

    private func resumeActiveSlotZoom() {
        guard !reduceMotion else { return }
        let activeIsA = showingA
        let zoomTarget = targetZoomScale
        let zoomDuration = zoomDurationSeconds
        var remainingDuration: Double?

        updateSlot(isA: activeIsA) { slot in
            guard slot.media != nil, slot.zoomProgress < 0.999 else { return }
            slot.zoomStartedAt = Date()
            remainingDuration = max(0.2, zoomDuration * (1.0 - slot.zoomProgress))
        }

        if let remainingDuration {
            withAnimation(.linear(duration: remainingDuration)) {
                updateSlot(isA: activeIsA) { slot in
                    slot.scale = zoomTarget
                }
            }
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
        let includeMirrored = framingMode == .adaptiveMirroredFill
        let zoomTarget = targetZoomScale

        if let first = await Self.decodeSlideMedia(at: shuffled[0], includeMirroredLayers: includeMirrored) {
            guard !Task.isCancelled else { return }
            withoutAnimation {
                slotA = SlideSlot(token: UUID(), media: first, opacity: 1.0, scale: 1.0, zIndex: 1)
                slotB = SlideSlot()
                showingA = true
                zCounter = 1
            }

            await waitUntilPlaybackActive()
            guard !Task.isCancelled else { return }

            try? await Task.sleep(nanoseconds: 50_000_000)
            guard !Task.isCancelled else { return }

            if !reduceMotion && isPlaybackActive {
                slotA.zoomStartedAt = Date()
                slotA.zoomProgress = 0
                withAnimation(.linear(duration: zoomDurationSeconds)) {
                    slotA.scale = zoomTarget
                }
            }
        }

        guard shuffled.count > 1 else { return }

        while !Task.isCancelled {
            await waitActiveSeconds(slideHoldSeconds)
            await waitUntilPlaybackActive()
            guard !Task.isCancelled else { break }

            let nextIndex = (currentIndex + 1) % playlist.count
            guard let nextMedia = await Self.decodeSlideMedia(at: playlist[nextIndex], includeMirroredLayers: includeMirrored) else {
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
                    slot = SlideSlot(token: UUID(), media: nextMedia, opacity: 0.0, scale: 1.0, zIndex: nextZ)
                }
            }

            try? await Task.sleep(nanoseconds: 50_000_000)
            guard !Task.isCancelled else { break }

            if !isPlaybackActive {
                withoutAnimation {
                    updateSlot(isA: incomingIsA) { slot in
                        slot = SlideSlot()
                    }
                }
                await waitUntilPlaybackActive()
                continue
            }

            currentIndex = nextIndex
            showingA.toggle()

            withAnimation(.easeInOut(duration: fadeDurationSeconds)) {
                updateSlot(isA: incomingIsA) { slot in
                    slot.opacity = 1.0
                }
            }
            if !reduceMotion {
                updateSlot(isA: incomingIsA) { slot in
                    slot.zoomStartedAt = Date()
                    slot.zoomProgress = 0
                }
                withAnimation(.linear(duration: zoomDurationSeconds)) {
                    updateSlot(isA: incomingIsA) { slot in
                        slot.scale = zoomTarget
                    }
                }
            }

            try? await Task.sleep(nanoseconds: UInt64((fadeDurationSeconds + 0.15) * 1_000_000_000))
            guard !Task.isCancelled else { break }

            withoutAnimation {
                updateSlot(isA: outgoingIsA) { slot in
                    slot.media = nil
                    slot.opacity = 0
                }
            }
        }
    }

    private nonisolated static func decodeSlideMedia(
        at url: URL,
        includeMirroredLayers: Bool
    ) async -> SlideMedia? {
        await Task.detached(priority: .utility) {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceShouldCache: true,
                kCGImageSourceShouldCacheImmediately: true
            ]
            guard let art = CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary) else {
                return nil
            }
            let artMono = makeMonochromeVariant(from: art)
            guard includeMirroredLayers else {
                return SlideMedia(
                    art: art,
                    artMono: artMono,
                    glow: nil,
                    glowMono: nil,
                    soft: nil,
                    softMono: nil,
                    haze: nil,
                    hazeMono: nil
                )
            }
            let glow = makeMirroredBlurVariant(
                from: art,
                targetWidth: 128,
                sigma: 3.5,
                saturation: 1.10,
                brightnessGain: 0.80
            )
            let soft = makeMirroredBlurVariant(
                from: art,
                targetWidth: 480,
                sigma: 4.5,
                saturation: 1.00,
                brightnessGain: 0.96
            )
            let haze = makeMirroredBlurVariant(
                from: art,
                targetWidth: 320,
                sigma: 9.0,
                saturation: 1.08,
                brightnessGain: 0.86
            )
            return SlideMedia(
                art: art,
                artMono: artMono,
                glow: glow,
                glowMono: glow.flatMap(makeMonochromeVariant(from:)),
                soft: soft,
                softMono: soft.flatMap(makeMonochromeVariant(from:)),
                haze: haze,
                hazeMono: haze.flatMap(makeMonochromeVariant(from:))
            )
        }.value
    }

    private nonisolated static func makeMonochromeVariant(from image: CGImage) -> CGImage? {
        let base = CIImage(cgImage: image)
        let output = base.applyingFilter(
            "CIColorControls",
            parameters: [
                kCIInputSaturationKey: 0.0,
                kCIInputContrastKey: 1.06
            ]
        )
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        return ciContext.createCGImage(output, from: base.extent, format: .RGBA8, colorSpace: colorSpace)
    }

    /// Pre-bakes a seamless blurred tile by tiling the downscaled artwork in a 3x3 mirrored grid
    /// prior to CoreImage Gaussian blurring so reflected edges stay artifact-free.
    private nonisolated static func makeMirroredBlurVariant(
        from art: CGImage,
        targetWidth: Int,
        sigma: Double,
        saturation: Double,
        brightnessGain: CGFloat
    ) -> CGImage? {
        let width = max(2, targetWidth)
        let height = max(2, Int((Double(art.height) * Double(width) / Double(max(art.width, 1))).rounded()))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            return nil
        }
        context.interpolationQuality = .high
        context.draw(art, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard let scaledCG = context.makeImage() else {
            return nil
        }

        let w = CGFloat(width)
        let h = CGFloat(height)
        let base = CIImage(cgImage: scaledCG)
        var mosaic: CIImage?

        for row in -1...1 {
            for col in -1...1 {
                let sx: CGFloat = col == 0 ? 1 : -1
                let sy: CGFloat = row == 0 ? 1 : -1
                let tx: CGFloat = col == 1 ? 2 * w : 0
                let ty: CGFloat = row == 1 ? 2 * h : 0
                let tile = base.transformed(by: CGAffineTransform(a: sx, b: 0, c: 0, d: sy, tx: tx, ty: ty))
                mosaic = mosaic.map { tile.composited(over: $0) } ?? tile
            }
        }

        guard let tiled = mosaic else { return nil }
        var output = tiled.applyingGaussianBlur(sigma: sigma)

        if abs(saturation - 1.0) > 0.001 {
            output = output.applyingFilter(
                "CIColorControls",
                parameters: [kCIInputSaturationKey: saturation]
            )
        }

        if abs(brightnessGain - 1.0) > 0.001 {
            output = output.applyingFilter(
                "CIColorMatrix",
                parameters: [
                    "inputRVector": CIVector(x: brightnessGain, y: 0, z: 0, w: 0),
                    "inputGVector": CIVector(x: 0, y: brightnessGain, z: 0, w: 0),
                    "inputBVector": CIVector(x: 0, y: 0, z: brightnessGain, w: 0),
                    "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                    "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0)
                ]
            )
        }

        let cropRect = CGRect(x: 0, y: 0, width: w, height: h)
        return ciContext.createCGImage(output, from: cropRect)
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
