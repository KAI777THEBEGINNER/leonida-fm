import AppKit
import SwiftUI

@MainActor
final class StationLogoImageCache {
    static let shared = StationLogoImageCache()
    private var images: [URL: NSImage] = [:]

    func image(for url: URL?) -> NSImage? {
        guard let url else { return nil }
        if let cached = images[url] {
            return cached
        }
        guard let loaded = NSImage(contentsOf: url) else {
            return nil
        }
        images[url] = loaded
        return loaded
    }
}

struct StationLogoView: View {
    let url: URL?
    var size: CGFloat? = nil
    let cornerRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.12, blue: 0.16),
                    Color(red: 0.06, green: 0.06, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if let image = StationLogoImageCache.shared.image(for: url) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .padding(size.map { $0 * 0.10 } ?? 14)
            } else {
                Image(systemName: "radio")
                    .font(.system(size: (size ?? 120) * 0.36, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.65))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        }
    }
}
