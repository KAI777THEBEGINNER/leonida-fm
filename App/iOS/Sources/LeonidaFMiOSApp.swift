import GTAVIRadioCore
import SwiftUI

@main
struct LeonidaFMiOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var controller = RadioPlayerController()
    @State private var showLaunchSplash = true

    init() {
        HeroFontCatalog.shared.registerBundledFonts()
        HeroFontCatalog.shared.refreshSystemFonts()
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
