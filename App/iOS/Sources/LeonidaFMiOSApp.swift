import GTAVIRadioCore
import SwiftUI

@main
struct LeonidaFMiOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var controller = Self.makeController()
    @State private var showLaunchSplash = true

    @MainActor
    private static func makeController() -> RadioPlayerController {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-empty-library") {
            let suiteName = "local.leonidafm.ios.preview-empty"
            let previewDefaults = UserDefaults(suiteName: suiteName) ?? .standard
            previewDefaults.removePersistentDomain(forName: suiteName)

            let fm = FileManager.default
            let emptyFolder = fm.temporaryDirectory
                .appendingPathComponent("LeonidaFM-EmptyPreview", isDirectory: true)
            try? fm.removeItem(at: emptyFolder)
            try? fm.createDirectory(at: emptyFolder, withIntermediateDirectories: true)
            previewDefaults.set(emptyFolder.path, forKey: RadioDefaults.Keys.libraryPath)
            return RadioPlayerController(defaults: previewDefaults)
        }
        #endif
        return RadioPlayerController()
    }

    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--preview-empty-fonts") || args.contains("--preview-empty-library") {
            HeroFontCatalog.shared.previewEmptyPricedown = true
        }
        #endif
        HeroFontCatalog.shared.registerBundledFonts()
        HeroFontCatalog.shared.refreshSystemFonts()
        HeroFontCatalog.shared.ensurePricedownAvailableIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            IOSMainRadioView(controller: controller)
                .overlay {
                    if showLaunchSplash {
                        LaunchSplashView {
                            showLaunchSplash = false
                        }
                    }
                }
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Re-register after a restore / foreground hop so the bundled Mr Dafoe face and any
            // freshly installed Pricedown face are picked up by CoreText.
            HeroFontCatalog.shared.registerBundledFonts()
            HeroFontCatalog.shared.refreshSystemFonts()
        }
    }
}
