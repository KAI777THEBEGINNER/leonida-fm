import CoreText
import Foundation
import GTAVIRadioCore
import Observation
import SwiftUI

struct HeroFontSpec: Equatable, Sendable {
    let postScriptName: String?
    let usesFallbackCondensedBlack: Bool
    let sizeScale: CGFloat
    let lineSpacing: CGFloat
    let minimumScaleFactor: CGFloat
    let usesGTAOutline: Bool

    func effectiveSize(baseSize: CGFloat) -> CGFloat {
        (baseSize * sizeScale).rounded()
    }

    func font(baseSize: CGFloat) -> Font {
        let size = effectiveSize(baseSize: baseSize)
        if let postScriptName {
            return .custom(postScriptName, size: size)
        }
        if usesFallbackCondensedBlack {
            return .system(size: (size * 0.90).rounded(), weight: .black).width(.condensed)
        }
        return .system(size: size, weight: .bold)
    }
}

@MainActor
@Observable
final class HeroFontCatalog {
    static let shared = HeroFontCatalog()

    static let pricedownDownloadURL = URL(string: "https://www.dafont.com/pricedown.font")!

    private static let preferredPricedownNames = [
        "PricedownBl-Regular",
        "Pricedown-Black",
        "PricedownBlack",
        "Pricedown-Regular",
        "Pricedown",
    ]

    private(set) var pricedownPostScriptName: String?
    private var didRegisterBundledFonts = false

    var isPricedownInstalled: Bool {
        pricedownPostScriptName != nil
    }

    private init() {}

    func registerBundledFonts() {
        guard !didRegisterBundledFonts else { return }
        didRegisterBundledFonts = true

        let bundledInFontsFolder = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? []
        let urls = bundledInFontsFolder.isEmpty
            ? (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
            : bundledInFontsFolder

        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    func refreshSystemFonts() {
        let available = CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? []
        let detected = Self.resolvePricedownPostScriptName(from: available)
        if pricedownPostScriptName != detected {
            pricedownPostScriptName = detected
        }
    }

    func spec(for style: HeroFontStyle) -> HeroFontSpec {
        switch style {
        case .mrDafoe:
            return HeroFontSpec(
                postScriptName: "MrDafoe-Regular",
                usesFallbackCondensedBlack: false,
                sizeScale: 1.16,
                lineSpacing: -6,
                minimumScaleFactor: 0.65,
                usesGTAOutline: false
            )
        case .pricedown:
            return HeroFontSpec(
                postScriptName: pricedownPostScriptName,
                usesFallbackCondensedBlack: true,
                sizeScale: 1.04,
                lineSpacing: -4,
                minimumScaleFactor: 0.68,
                usesGTAOutline: true
            )
        }
    }

    private static func resolvePricedownPostScriptName(from available: [String]) -> String? {
        let availableSet = Set(available)
        for preferred in preferredPricedownNames where availableSet.contains(preferred) {
            return preferred
        }

        let matches = available.filter { $0.localizedCaseInsensitiveContains("pricedown") }
        if let blackMatch = matches.first(where: {
            $0.localizedCaseInsensitiveContains("bl") || $0.localizedCaseInsensitiveContains("black")
        }) {
            return blackMatch
        }
        return matches.first
    }
}
