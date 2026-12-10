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
    static let pricedownMirrorURL = URL(string: "\(RadioDefaults.defaultRemoteAudioBaseURL)/Pricedown%20Bl.otf")!

    private static let preferredPricedownNames = [
        "PricedownBl-Regular",
        "Pricedown-Black",
        "PricedownBlack",
        "Pricedown-Regular",
        "Pricedown",
    ]

    private(set) var pricedownPostScriptName: String?
    private(set) var isDownloadingPricedown: Bool = false
    private(set) var pricedownDownloadError: String?
    #if DEBUG
    var previewEmptyPricedown: Bool = false
    #endif
    private var didRegisterBundledFonts = false
    private var didAttemptAutoDownloadPricedown = false
    private var registeredUserFontPaths: Set<String> = []
    private var registeredUserPostScriptNames: [String] = []

    var isPricedownInstalled: Bool {
        #if DEBUG
        if previewEmptyPricedown {
            return false
        }
        #endif
        return pricedownPostScriptName != nil
    }

    private init() {}

    func registerBundledFonts() {
        if !didRegisterBundledFonts {
            didRegisterBundledFonts = true

            for ext in ["ttf", "otf"] {
                let bundledInFontsFolder = Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: "Fonts") ?? []
                let urls = bundledInFontsFolder.isEmpty
                    ? (Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? [])
                    : bundledInFontsFolder

                for url in urls {
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                }
            }
        }
        registerUserFonts()
    }

    func registerUserFonts() {
        let fm = FileManager.default
        var searchRoots: [URL] = []
        if let fontsDir = Self.persistentFontsDirectoryURL() {
            searchRoots.append(fontsDir)
        }
        #if os(iOS)
        if let docsURL = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
            searchRoots.append(docsURL)
        }
        #endif

        for root in searchRoots {
            let children = (try? fm.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )) ?? []
            for url in children {
                let ext = url.pathExtension.lowercased()
                guard ext == "ttf" || ext == "otf" else { continue }
                registerUserFontFile(at: url)
            }
        }
    }

    private static func persistentFontsDirectoryURL(usingPreviewTemp: Bool = false) -> URL? {
        let fm = FileManager.default
        if usingPreviewTemp {
            return fm.temporaryDirectory.appendingPathComponent("LeonidaFM-EmptyPreview-Fonts", isDirectory: true)
        }
        #if os(iOS)
        return fm.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Fonts", isDirectory: true)
        #else
        return fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Leonida FM/Fonts", isDirectory: true)
        #endif
    }

    @discardableResult
    private func registerUserFontFile(at url: URL) -> Bool {
        let key = url.standardizedFileURL.path
        guard !registeredUserFontPaths.contains(key) else { return false }
        registeredUserFontPaths.insert(key)

        var error: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        let descriptors = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]) ?? []
        var foundAny = ok
        for descriptor in descriptors {
            if let psName = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String,
               !registeredUserPostScriptNames.contains(psName) {
                registeredUserPostScriptNames.append(psName)
                foundAny = true
            }
        }
        return foundAny
    }

    #if os(iOS)
    @discardableResult
    func importFontFile(from sourceURL: URL) -> Bool {
        let didStart = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didStart {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let fm = FileManager.default
        guard let docsURL = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return false }
        let fontsDir = docsURL.appendingPathComponent("Fonts", isDirectory: true)
        try? fm.createDirectory(at: fontsDir, withIntermediateDirectories: true)

        let destURL = fontsDir.appendingPathComponent(sourceURL.lastPathComponent, isDirectory: false)
        do {
            if fm.fileExists(atPath: destURL.path) {
                try fm.removeItem(at: destURL)
            }
            try fm.copyItem(at: sourceURL, to: destURL)
        } catch {
            return false
        }

        registeredUserFontPaths.remove(destURL.standardizedFileURL.path)
        let registered = registerUserFontFile(at: destURL)
        refreshSystemFonts()
        let installed = isPricedownInstalled || registered
        #if DEBUG
        if installed {
            previewEmptyPricedown = false
        }
        #endif
        return installed
    }
    #endif

    func ensurePricedownAvailableIfNeeded() {
        refreshSystemFonts()
        guard !isPricedownInstalled, !isDownloadingPricedown, !didAttemptAutoDownloadPricedown else {
            return
        }
        didAttemptAutoDownloadPricedown = true
        Task { [weak self] in
            await self?.downloadPricedownFont()
        }
    }

    func downloadPricedownFont(session: URLSession = .shared) async {
        guard !isDownloadingPricedown else { return }
        isDownloadingPricedown = true
        pricedownDownloadError = nil
        defer { isDownloadingPricedown = false }

        do {
            let (data, response) = try await session.data(from: Self.pricedownMirrorURL)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            guard !data.isEmpty else {
                throw URLError(.cannotDecodeRawData)
            }

            let fm = FileManager.default
            #if DEBUG
            let usePreviewDir = previewEmptyPricedown
            #else
            let usePreviewDir = false
            #endif

            guard let fontsDir = Self.persistentFontsDirectoryURL(usingPreviewTemp: usePreviewDir) else {
                throw URLError(.fileDoesNotExist)
            }

            try fm.createDirectory(at: fontsDir, withIntermediateDirectories: true)
            let destURL = fontsDir.appendingPathComponent("Pricedown Bl.otf", isDirectory: false)
            try data.write(to: destURL, options: .atomic)

            #if DEBUG
            previewEmptyPricedown = false
            #endif
            registeredUserFontPaths.remove(destURL.standardizedFileURL.path)
            _ = registerUserFontFile(at: destURL)
            refreshSystemFonts()
        } catch {
            pricedownDownloadError = error.localizedDescription
        }
    }

    func refreshSystemFonts() {
        registerUserFonts()
        var available = CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? []
        available.append(contentsOf: registeredUserPostScriptNames)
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
