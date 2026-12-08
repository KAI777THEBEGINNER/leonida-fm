import AppKit
import SwiftUI

private final class PassthroughVisualEffectView: NSVisualEffectView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

private struct VisualEffectBlurBackdrop: NSViewRepresentable {
    let progress: Double

    @MainActor
    private static let cachedMaskImage: NSImage = makeFeatherMaskImage()

    @MainActor
    private static func makeFeatherMaskImage() -> NSImage {
        let width = 16
        let height = 256
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let holdEnd: CGFloat = 0.22

        for y in 0..<height {
            let fy = (CGFloat(y) + 0.5) / CGFloat(height)
            let alpha: CGFloat
            if fy <= holdEnd {
                alpha = 1.0
            } else {
                let t = min(1.0, max(0.0, (fy - holdEnd) / (1.0 - holdEnd)))
                let cosine = 0.5 * (1.0 + cos(.pi * t))
                alpha = pow(cosine, 1.35)
            }
            let a = UInt8(min(255, max(0, Int((alpha * 255.0).rounded()))))
            for x in 0..<width {
                bytes[(y * width + x) * 4 + 3] = a
            }
        }

        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cgImage = CGImage(
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: width * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: true,
                  intent: .defaultIntent
              ) else {
            return NSImage(size: NSSize(width: width, height: height))
        }

        let image = NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
        image.resizingMode = .stretch
        image.capInsets = NSEdgeInsets()
        return image
    }

    func makeNSView(context: Context) -> PassthroughVisualEffectView {
        let view = PassthroughVisualEffectView()
        view.blendingMode = .withinWindow
        view.material = .hudWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        view.maskImage = Self.cachedMaskImage
        view.wantsLayer = true
        let clamped = min(1.0, max(0.0, progress))
        view.alphaValue = CGFloat(clamped)
        view.isHidden = clamped <= 0.001
        return view
    }

    func updateNSView(_ nsView: PassthroughVisualEffectView, context: Context) {
        let clamped = min(1.0, max(0.0, progress))
        nsView.alphaValue = CGFloat(clamped)
        nsView.isHidden = clamped <= 0.001
    }
}

struct TopToolbarBlurOverlay: View {
    let height: CGFloat
    let progress: Double

    var body: some View {
        let clamped = min(1.0, max(0.0, progress))

        ZStack {
            VisualEffectBlurBackdrop(progress: clamped)

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.24 * clamped), location: 0.0),
                    .init(color: .black.opacity(0.22 * clamped), location: 0.18),
                    .init(color: .black.opacity(0.17 * clamped), location: 0.34),
                    .init(color: .black.opacity(0.11 * clamped), location: 0.50),
                    .init(color: .black.opacity(0.06 * clamped), location: 0.66),
                    .init(color: .black.opacity(0.025 * clamped), location: 0.80),
                    .init(color: .black.opacity(0.006 * clamped), location: 0.92),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(maxWidth: .infinity)
        .frame(height: max(1, height))
        .allowsHitTesting(false)
        .ignoresSafeArea(edges: .top)
    }
}
