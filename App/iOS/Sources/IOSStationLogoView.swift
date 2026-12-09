import GTAVIRadioCore
import SwiftUI
import UIKit

/// Small `UIImage` cache so the station grid can scroll without re-decoding PNG logos.
@MainActor
final class IOSStationLogoImageCache {
    static let shared = IOSStationLogoImageCache()

    private let cache = NSCache<NSURL, UIImage>()
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    private init() {
        cache.countLimit = 64
    }

    func cachedImage(for url: URL?) -> UIImage? {
        guard let url else { return nil }
        return cache.object(forKey: url as NSURL)
    }

    func image(for url: URL?) async -> UIImage? {
        guard let url else { return nil }
        if let cached = cachedImage(for: url) {
            return cached
        }
        if let existing = inFlight[url] {
            return await existing.value
        }

        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return UIImage(data: data)
        }
        inFlight[url] = task

        let decoded = await task.value
        inFlight[url] = nil
        if let decoded {
            cache.setObject(decoded, forKey: url as NSURL)
        }
        return decoded
    }
}

struct IOSStationLogoView: View {
    let url: URL?
    var size: CGFloat? = nil
    var cornerRadius: CGFloat = 16
    var monogram: String = ""

    @State private var image: UIImage?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.13, blue: 0.20),
                    Color(red: 0.05, green: 0.05, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .padding(size.map { $0 * 0.10 } ?? 12)
            } else if !monogram.isEmpty {
                Text(monogram)
                    .font(.system(size: (size ?? 120) * 0.34, weight: .heavy, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, Color(red: 0.98, green: 0.55, blue: 0.80)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(4)
            } else {
                Image(systemName: "radio")
                    .font(.system(size: (size ?? 120) * 0.34, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.65))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        }
        .task(id: url) {
            image = IOSStationLogoImageCache.shared.cachedImage(for: url)
            if image == nil {
                image = await IOSStationLogoImageCache.shared.image(for: url)
            }
        }
    }
}

enum IOSStationMonogram {
    static func text(for station: Station, language: ResolvedLanguage) -> String {
        let name = RadioStrings.localizedStationName(id: station.id, fallbackName: station.name, in: language)
        let words = name
            .split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "·" })
            .prefix(2)
        let initials = words.compactMap(\.first).map(String.init).joined()
        return initials.isEmpty ? String(name.prefix(1)) : initials.uppercased()
    }
}
